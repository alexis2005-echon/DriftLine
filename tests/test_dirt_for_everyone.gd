extends GutTest
## Three new maps, part 1: dirt events are open to every car, and the tyres decide instead.

const SAVE := "user://test_dirt_for_everyone.json"
const SPRINT := "dirt_rally:quarry_loop"

var _path := ""
var _profile: Profile


func before_each() -> void:
	_path = GameState.save_path
	_profile = GameState.profile
	GameState.save_path = SAVE
	GameState.profile = Profile.new_game(1)


func after_each() -> void:
	GameState.save_path = _path
	GameState.profile = _profile
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(SAVE)


func test_dirt_routes_take_every_tier_and_have_their_medals() -> void:
	assert_false(FileAccess.file_exists("res://data/access.json"), "the dirt rule is gone")
	for r: Dictionary in MapPack.definition("dirt_rally").routes:
		assert_eq(r.tiers, ["F", "S"], str(r.id))
		for tier: String in Config.tiers.order:
			var board := Boards.id_of("dirt_rally:%s" % r.id, tier)
			assert_false(Boards.medals(board).is_empty(), board)
			assert_true(FileAccess.file_exists(GhostCodec.path_of(board, "res://data/ghosts/")), "%s ghost" % board)


func test_mara_keeps_her_car() -> void:
	assert_eq(Config.car(Cutscenes.king_car(2)).display_name, "Falke")
	assert_eq(PrRules.boss("D", Config.roster, -1, Campaign.king_pick("D")).display_name, "Falke")
	var mine := Cutscenes.king_car(2)
	assert_ne(PrRules.boss("D", Config.roster, mine, Campaign.king_pick("D")).id, mine, "never the player's own car")


func test_the_line_names_the_real_grip() -> void:
	var p := GameState.profile
	assert_true(Tyres.loose("dirt") and Tyres.loose("gravel"))
	assert_false(Tyres.loose("asphalt") or Tyres.loose("worn"))
	assert_eq(Tyres.loose_line(p, p.active_car, "asphalt"), "")
	assert_eq(Tyres.loose_line(p, p.active_car, "dirt"), "Street tyres grip 75% here. Off-road tyres grip 95%.")
	assert_eq(Tyres.offroad_spare(p, p.active_car), -1)
	Tyres.add(p, p.active_car, "offroad", "budget")
	Tyres.swap(p, p.active_car, 0)
	assert_eq(Tyres.loose_line(p, p.active_car, "dirt"), "Street tyres grip 75% here. Your Off-road set grips 95%.")
	var spare := Tyres.offroad_spare(p, p.active_car)
	assert_gt(spare, 0)
	Tyres.swap(p, p.active_car, spare)
	assert_eq(Tyres.offroad_spare(p, p.active_car), -1, "already on")


func test_rivals_and_ranked_runs_take_the_tyre_for_the_road() -> void:
	assert_eq([Tyres.rival_type("dirt"), Tyres.rival_type("gravel"), Tyres.rival_type("tarmac")], ["offroad", "offroad", "street"])
	var p := GameState.profile
	assert_eq(Tyres.ranked_type(p, p.active_car, "dirt", false), "sport")
	Tyres.add(p, p.active_car, "offroad", "budget")
	assert_eq(Tyres.ranked_type(p, p.active_car, "dirt", false), "offroad")
	assert_eq(Tyres.ranked_type(p, p.active_car, "tarmac", false), "sport")
	assert_eq(Tyres.ranked_type(p, p.active_car, "dirt", true), "sport", "the weekly car is lent to everybody")
	assert_eq(Ruleset.spec_car(Config.car(p.active_car), Config.parts, "offroad").tyre_type, "offroad")


func test_the_time_trial_screen_offers_the_off_road_set() -> void:
	var p := GameState.profile
	Tyres.add(p, p.active_car, "offroad", "budget")
	Tyres.swap(p, p.active_car, 0)
	TimeTrialScreen.tier = GameState.active_car().tier
	TimeTrialScreen.route = SPRINT
	var s := TimeTrialScreen.new()
	add_child_autofree(s)
	await get_tree().process_frame
	var line := s.find_child("LooseLine", true, false) as Label
	assert_not_null(line)
	var fit := s.find_child("FitOffroad", true, false) as Button
	assert_not_null(fit)
	fit.pressed.emit()
	await get_tree().process_frame
	assert_eq(str(Tyres.on(p, p.active_car).type), "offroad")
	assert_null(s.find_child("FitOffroad", true, false))


func test_the_event_screen_shows_the_line_on_dirt_only() -> void:
	var s := EventSelect.new()
	s.start_map = "dirt_rally"
	s.start_route = "quarry_loop"
	add_child_autofree(s)
	await get_tree().process_frame
	assert_not_null(s.find_child("LooseLine", true, false))
	assert_null(s.find_child("FitOffroad", true, false), "no set owned")
	var city := EventSelect.new()
	city.start_map = "city"
	city.start_route = "downtown_loop"
	add_child_autofree(city)
	await get_tree().process_frame
	assert_null(city.find_child("LooseLine", true, false))
