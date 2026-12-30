extends GutTest
## GDM-22 / GDM-16 the story: data against maps and rules, unlocking, stars and pay, licences, the King's prizes, the words.

var cfg: Dictionary
var _path: String
var _was: Profile


func before_each() -> void:
	cfg = Campaign.config()
	_path = GameState.save_path
	_was = GameState.profile
	GameState.save_path = "user://test_campaign.json"
	GameState.profile = Profile.new_game(1)


func after_each() -> void:
	for s in ["", ".bak"]:
		if FileAccess.file_exists("user://test_campaign.json" + s):
			DirAccess.remove_absolute("user://test_campaign.json" + s)
	GameState.save_path = _path
	GameState.profile = _was


func _events() -> Array:
	var out: Array = []
	for ch: Dictionary in cfg.chapters:
		out.append_array(ch.events)
	return out


func _win(id: String, more: Dictionary = {}) -> Dictionary:
	return RaceResult.make({"event_id": id, "place": 1, "field": 4, "clean": true, "drift_points": 999999, "max_combo": 5, "medal": "gold", "busted": 2, "suspects": 2,
		"time_left_s": 90.0, "spill_pct": 0.0, "fares": 3, "points": 99999, "route": Campaign.event(id).route, "tier": Campaign.chapter(id).tier}.merged(more, true))


func test_66_events_fit_the_maps_the_cars_and_the_rules() -> void:
	var evs := _events()
	assert_eq(evs.size(), 66)
	assert_eq(Campaign.max_stars(), 198)
	for e: Dictionary in evs:
		var tier := str(Campaign.chapter(e.id).tier)
		var def := MapPack.definition(str(e.route).get_slice(":", 0))
		var r := MapPack.route_def(def, str(e.route).get_slice(":", 1))
		assert_eq((e.goals as Array).size(), 3, e.id)
		for g: Dictionary in e.goals:
			assert_ne(Objectives.text(g), "", "%s %s" % [e.id, g.type])
		if e.type == "pursuit" and str(e.route).ends_with(":pursuit"):
			assert_true(def.has("pursuit"), "%s has a road network" % e.id)
		elif e.type == "pursuit":   # a race pursuit: four racers on a race route of 2.5 to 4.9 km
			assert_eq(int(e.suspects), 4, e.id)
			var way := PathSamples.new()
			way.from_points(PackedVector2Array(TrackGen.track_data(e.route).control_points.map(func(q: Array) -> Vector2: return Vector2(q[0], q[1]))), bool(r.closed))
			assert_between(way.length * int(e.get("laps", 1)), 2500.0, 4900.0, e.id)
		else:
			assert_false(r.is_empty(), "%s route exists" % e.id)
			var order: Array = Config.tiers.order
			assert_between(order.find(tier), order.find(r.tiers[0]), order.find(r.tiers[1]), "%s tier %s" % [e.id, tier])
		if e.type in ["race", "duel"]:
			assert_eq(e.has("laps"), bool(r.closed), "%s laps on circuits only" % e.id)
			assert_lt(int(e.rivals), 6 if r.closed else 4, "%s fits the grid" % e.id)
		if e.type == "touge":
			assert_false(bool(r.closed), "%s is an open road" % e.id)
			assert_eq(int(e.rivals), 1)
		if e.type == "time":
			assert_false(Boards.stock_medals(e.route, tier).is_empty(), "%s has medal times" % e.id)
		if e.has("vehicle"):
			assert_not_null(Config.special_by_key(e.vehicle))
			continue
		var l := Campaign.loaner(e)
		assert_true(l.total_rating() >= int(e.pr), "%s loaner %s" % [e.id, l.display_name])


func test_the_kings_ask_for_what_the_rule_says() -> void:
	for ch: Dictionary in cfg.chapters:
		var k: Dictionary = ch.events[-1]
		assert_true(k.king)
		assert_eq(int(k.pr), PrRules.king_need(ch.tier, Config.roster, -1, int(Config.quests.king_pr_gap), Campaign.king_pick(ch.tier)), "%s: run the ratings and campaign.json together" % k.id)
	assert_eq(PrRules.boss("D", Config.roster, -1, Campaign.king_pick("D")).display_name, "Falke", "Mara keeps her car")


func test_events_open_one_by_one_and_nobody_gets_stuck() -> void:
	var p := Profile.new_game(1)
	assert_eq([Campaign.next_event(p), Campaign.locked(p, "1-2"), Campaign.locked(p, "2-1")], ["1-1", "Clear 1-1 first", "Beat Dex Domingo first"])
	for i in 3:
		Campaign.finish(p, Campaign.event("1-1"), _win("1-1", {"place": 4, "drift_points": 0}), Config.economy, Config.tiers)
	assert_eq(Campaign.locked(p, "1-2"), "", "three failed tries open the next one")
	for n in range(1, 6):
		p.campaign.stars["1-%d" % n] = 1
	assert_eq(Campaign.locked(p, "1-K"), "Complete 5 more races")
	p.campaign.stars["1-6"] = 1
	p.campaign.stars["1-7"] = 1
	assert_eq(Campaign.next_event(p), "1-8", "three events still to clear")
	assert_eq(Campaign.locked(p, "1-K"), "Complete 3 more races")
	p.campaign.stars["1-8"] = 1
	p.campaign.stars["1-9"] = 1
	assert_eq(Campaign.locked(p, "1-K"), "Complete 1 more race")
	p.campaign.stars["1-10"] = 1
	assert_eq([Campaign.locked(p, "1-K"), Campaign.next_event(p)], ["", "1-K"], "Dex opens once every race in chapter 1 is cleared")


func test_king_requires_every_race_in_chapter_and_keeps_beaten_kings() -> void:
	var p := Profile.new_game(1)
	assert_eq(Campaign.king_remaining(p, "1-K"), 10)
	assert_eq(Campaign.locked(p, "1-K"), "Complete 10 more races")
	for n in range(1, 10):
		p.campaign.stars["1-%d" % n] = 1
	assert_eq(Campaign.king_remaining(p, "1-K"), 1)
	assert_eq(Campaign.locked(p, "1-K"), "Complete 1 more race")
	p.campaign.stars["1-10"] = 1
	assert_eq(Campaign.king_remaining(p, "1-K"), 0)
	assert_eq(Campaign.locked(p, "1-K"), "")
	# Existing save with a beaten King stays beaten even if a chapter event is unfinished
	var old := Profile.new_game(1)
	old.campaign.stars["1-K"] = 1
	assert_true(Campaign.cleared(old, "1-K"))
	assert_eq(Campaign.locked(old, "1-K"), "")


## The events added later stand before the King but never pull a player who has beaten him back to them.
func test_a_new_event_does_not_pull_a_player_back_past_a_beaten_king() -> void:
	var p := Profile.new_game(1)
	for e: Dictionary in cfg.chapters[0].events:
		if not e.get("extra", false):
			p.campaign.stars[e.id] = 7
	assert_eq(Campaign.next_event(p), "2-1", "chapter 1 was finished before 1-8 existed")
	assert_eq(Campaign.locked(p, "1-8"), "", "and 1-8 is there to drive")
	p.campaign.stars.erase("1-K")
	assert_eq(Campaign.next_event(p), "1-8", "with Dex still to beat it comes first")
	for ch: Dictionary in cfg.chapters:
		for e: Dictionary in ch.events:
			if not e.get("extra", false):
				p.campaign.stars[e.id] = 7
	assert_eq(Campaign.next_event(p), "1-8", "everything else done: the new ones are next")


func test_each_star_pays_once() -> void:
	var p := Profile.new_game(1)
	var e := Campaign.event("1-1")
	var a := Campaign.finish(p, e, _win("1-1", {"place": 3, "drift_points": 0}), Config.economy, Config.tiers)
	assert_eq([a.fresh, a.dd, a.xp], [1, 85, 60])
	var b := Campaign.finish(p, e, _win("1-1", {"place": 2}), Config.economy, Config.tiers)
	assert_eq([b.fresh, b.after, b.dd], [4, 5, 85], "star 3 on a later try, star 1 not again")
	assert_eq(Campaign.finish(p, e, _win("1-1", {"place": 3}), Config.economy, Config.tiers).dd, 0)


func test_beating_dex_opens_tier_d_and_gives_the_pink_slip_once() -> void:
	var p := GameState.profile
	p.level = 3
	assert_eq(Economy.can_buy(p, Config.car(7), "dd", Config.economy).reason, "level")
	var st: Dictionary = GameState.record_result(_win("1-K")).story
	assert_true(st.king)
	assert_eq(st.licence, "D")
	assert_true(EventSelect._allowed_tiers().has("D"))
	assert_ne(Economy.can_buy(p, Config.car(7), "dd", Config.economy).reason, "level", "Tier D cars are for sale")
	assert_eq(Quests.clears(p, "q_king_F"), 1, "his quest is done too")
	assert_true(p.liveries.has("king_F"))
	assert_eq(p.pink_slip.options.size(), 3)
	assert_true(Campaign.chapter_open(p, 2))
	PinkSlips.take(p, 0)
	GameState.complete_quest(Quests.by_id(Config.quests, "q_king_F"), true, "", 0)
	assert_true(p.pink_slip.is_empty(), "no second slip from the quest")
	assert_eq(HubInfo.next_tier(p.level, Config.tiers, p.licences).tier, "C")


func test_the_car_choice_offers_the_loaner_last_and_respects_dirt() -> void:
	var p := Profile.new_game(1)
	assert_eq(Campaign.choices(p, Campaign.event("1-1")).map(func(c: Dictionary) -> bool: return c.loaner), [false, true])
	assert_eq(Campaign.choices(p, Campaign.event("1-K")).size(), 1, "the starter is too weak for Dex: loaner only")
	var magnate: CarStats = Config.roster.filter(func(c: CarStats) -> bool: return c.display_name == "Magnate")[0]
	p.owned.append(magnate.id)
	assert_eq(Campaign.choices(p, Campaign.event("2-1")).size(), 2, "dirt events are open to every car")
	assert_eq(Campaign.choices(p, Campaign.event("2-3")).size(), 2, "but drives the mountain")


func test_the_king_gives_a_little_after_three_losses() -> void:
	var p := Profile.new_game(1)
	var got: Array = []
	for i in 7:
		got.append(snappedf(Campaign.help(p, "1-K"), 0.001))
		p.campaign.fails["1-K"] = i + 1
	assert_eq(got, [0.0, 0.0, 0.0, 0.02, 0.04, 0.06, 0.06])


func test_all_stars_of_a_chapter_pay_gold_and_a_colour() -> void:
	var p := Profile.new_game(1)
	for e: Dictionary in cfg.chapters[0].events:
		p.campaign.stars[e.id] = 7
	p.campaign.stars["1-3"] = 3
	var r := Campaign.finish(p, Campaign.event("1-3"), _win("1-3"), Config.economy, Config.tiers)
	assert_eq(r.gold, 30)
	assert_true(p.liveries.has("story_F") and Liveries.options(p, 1, JsonData.load_file("res://data/paint.json")).any(func(o: Dictionary) -> bool: return o.id == "story_F" and o.open))


func test_every_line_is_short_and_has_a_speaker() -> void:
	var s := Story.config()
	for id: String in s.scenes:
		assert_between((s.scenes[id] as Array).size(), 1, 5, id)
		for l: Array in s.scenes[id]:
			assert_true(s.speakers.has(l[0]) and str(l[1]).length() <= 90 and str(l[1]) != "", "%s: %s" % [id, l[1]])
	for e: Dictionary in _events():
		assert_false(Story.scene(e.id + "_before").is_empty(), "%s has a line before it" % e.id)
		assert_between((s.radio[e.id] as Array).size(), 1, 2)
		for l: Array in s.radio[e.id]:
			assert_true(s.speakers.has(l[1]) and l[0] in ["start", "final"] and str(l[2]).length() <= 70)


func test_a_scene_plays_once_and_after_scenes_need_the_win() -> void:
	var p := Profile.new_game(1)
	assert_eq(Story.before(p, "1-1"), ["ch1_open", "1-1_before"] as Array[String])
	Story.mark(p, "ch1_open")
	assert_eq(Story.before(p, "1-1"), ["1-1_before"] as Array[String])
	assert_eq(Story.after(p, "1-K").size(), 0)
	p.campaign.stars["1-K"] = 1
	assert_eq(Story.after(p, "1-K"), ["1-K_after", "ch1_close"] as Array[String])


## GameReview A5: what Ada says matches how many cars there are to stop.
func test_the_story_counts_the_suspects_right() -> void:
	var story: Dictionary = JsonData.load_file("res://data/story.json")
	for ch: Dictionary in cfg.chapters:
		for e: Dictionary in ch.events:
			if int(e.get("suspects", 1)) < 3:
				continue
			var lines: Array = story.scenes.get(e.id + "_before", []).map(func(l: Array) -> String: return str(l[1]))
			lines.append_array(story.radio.get(e.id, []).map(func(l: Array) -> String: return str(l[2])))
			var said := " ".join(PackedStringArray(lines)).to_lower()
			assert_false("two " in said or "both " in said, "%s: %s" % [e.id, said])
			assert_string_contains(said, "four")
