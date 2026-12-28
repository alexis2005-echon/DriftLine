extends GutTest
## ONB-01: one-line tips, each shown once, the first time its mechanic matters. Texts must match the data they quote.

const IDS := ["brake", "tyres", "damage", "gutter", "blind", "pr_gate", "parts", "repair"]


func after_all() -> void:
	Tips.dirty = false


func test_every_tip_is_one_short_line() -> void:
	for id: String in IDS:
		var text := str(Tips.config().get(id, ""))
		assert_false(text.is_empty(), id)
		assert_lte(text.length(), 100, id + ": one line, not a wall of text")
		assert_false(text.contains("\n"), id)


func test_tips_quote_the_numbers_the_game_uses() -> void:
	var health: Dictionary = CarHealth.config()
	for step: Array in health.steps:
		var damage := str(Tips.config().get("damage", ""))
		assert_true(damage.contains("%d%% at %d" % [roundi(float(step[1]) * 100.0), int(step[0])]), "damage step %s" % [step])
	assert_true(str(Tips.config().get("repair", "")).contains(str(int(health.free_patch))), "free patch level")
	assert_true(str(Tips.config().get("tyres", "")).contains("%d%%" % roundi(float(Tyres.config().wear.free) * 100.0)), "wear level")


func test_a_tip_is_given_once_and_stays_seen_after_a_save() -> void:
	var p := Profile.new_game(1)
	Tips.dirty = false
	assert_eq(Tips.take(p, "brake"), str(Tips.config().brake))
	assert_true(Tips.dirty, "the profile now has something to save")
	assert_eq(Tips.take(p, "brake"), "")
	var loaded := Profile.from_dict(JSON.parse_string(JSON.stringify(p.to_dict())))
	assert_eq(Tips.take(loaded, "brake"), "")
	assert_eq(Tips.take(loaded, "no_such_tip"), "")


func test_race_tips_come_one_at_a_time_when_they_matter() -> void:
	var p := Profile.new_game(1)
	var calm := {"t": 1.0, "health": 100.0, "gutter": false, "blind": false, "tyres": true}
	assert_eq(Tips.race_due(p, calm), "", "nothing right at the start")
	var rolling := calm.merged({"t": 20.0, "blind": true}, true)
	var order: Array[String] = []
	for i in 6:
		var id := Tips.race_due(p, rolling)
		if id != "":
			order.append(id)
			Tips.take(p, id)
	assert_eq(order, ["blind", "brake", "tyres"] as Array[String])
	assert_eq(Tips.race_due(p, rolling.merged({"health": 50.0}, true)), "damage", "at the first damage step")
	assert_eq(Tips.race_due(p, rolling.merged({"gutter": true}, true)), "gutter")
	var free := Profile.new_game(2)
	assert_eq(Tips.race_due(free, calm.merged({"t": 20.0, "tyres": false}, true)), "brake")
	Tips.take(free, "brake")
	assert_eq(Tips.race_due(free, calm.merged({"t": 20.0, "tyres": false}, true)), "", "no tyre tip when tyres do not wear")


## The wiring: a race shows the due tip on the HUD, a menu shows one line and it is saved when the screen is left.
func test_race_and_garage_show_their_tips() -> void:
	var path := GameState.save_path
	var profile := GameState.profile
	GameState.save_path = "user://test_tips_save.json"
	GameState.profile = Profile.new_game(3)
	var d := RaceDirector.new()
	add_child(d)
	await d.setup("testdrive", 1)
	d.race_time = 5.0
	d._tick_tips(1.0)
	assert_eq(d.hud.alert_line(), str(Tips.config().brake))
	d.race_time = 6.0
	d._tick_tips(1.0)
	assert_eq(d.hud.alert_line(), str(Tips.config().brake), "a tip is not talked over")
	d.free()
	LoadPacer.stop()

	var main: Node = load("res://scripts/main.gd").new()
	add_child(main)
	main._show_garage()
	var toasts: Array = main._garage.find_children("*", "", true, false).filter(func(n: Node) -> bool: return n is TipToast)
	assert_eq(toasts.size(), 1, "one menu tip at a time")
	main._clear()
	assert_false(Tips.dirty, "leaving the screen saved it")
	assert_true(FileAccess.get_file_as_string(GameState.save_path).contains("tip:parts"))
	main.free()
	GameDialog.on_go_race = Callable()
	DirAccess.remove_absolute(GameState.save_path)
	GameState.save_path = path
	GameState.profile = profile
