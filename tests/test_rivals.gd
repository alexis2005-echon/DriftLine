extends GutTest
## GDM-27 the ten rivals and what makes their types different, GDM-25 the weather bonus.


func _ai(type: String) -> AIDriver:
	var types: Array = Config.ai.personality.archetypes.keys()
	var s := 0
	while AIDriver.deck(types, s)[0] != type:
		s += 1
	var ai := AIDriver.new()
	ai.configure(Config.ai, "F", 3, 40.0)
	ai.race_on(14.0)
	ai.set_personality(s, 0)
	return ai


func test_ten_drivers_two_of_each_type_with_a_portrait() -> void:
	var count := {}
	for d: Dictionary in Rivals.config().drivers:
		count[d.type] = int(count.get(d.type, 0)) + 1
		assert_not_null(Rivals.portrait(d.id), d.name)
		assert_not_null(UiTheme.icon(Rivals.type_of(d.type).icon), d.type)
	for t: String in Config.ai.personality.archetypes:
		assert_eq(int(count.get(t, 0)), 2, t)


func test_five_rivals_are_five_types_and_drive_like_it() -> void:
	var types: Array = Config.ai.personality.archetypes.keys()
	for s in 20:
		var cast := Rivals.lineup(types, 5, s)
		var seen := {}
		for i in 5:
			seen[cast[i].type] = true
			assert_eq(cast[i].type, AIDriver.deck(types, s)[i], "the name fits the driving")
		assert_eq(seen.size(), 5)
	assert_eq(Rivals.race_seed("a", "F", 3), Rivals.race_seed("a", "F", 3), "a restart meets the same rivals")
	assert_ne(Rivals.race_seed("a", "F", 3), Rivals.race_seed("a", "F", 4), "the next race does not")


func test_only_the_blocker_defends_in_tier_f() -> void:
	assert_true(_ai("aggressive").craft.may_defend)
	assert_eq(_ai("aggressive").craft.defend_range_m, 18.0)
	for t: String in ["clean", "drifter", "late_braker", "steady"]:
		assert_false(_ai(t).craft.may_defend, t)


func test_a_nervous_rival_cracks_once_when_followed_closely() -> void:
	var ai := _ai("steady")
	var cracks := 0
	for i in 600:   # 10 s far behind
		cracks += int(ai.tick_pressure(20.0, 1.0 / 60.0))
	assert_eq(cracks, 0, "13 m or more: nothing")
	for i in 60 * 10:   # 10 s right behind: 3 s, one mistake, then 8 s calm
		cracks += int(ai.tick_pressure(8.0, 1.0 / 60.0))
	assert_eq(cracks, 1)
	assert_false(_ai("clean").tick_pressure(8.0, 10.0), "a cool head feels nothing")


func test_bad_weather_pays_the_top_three_only() -> void:
	var wx := Weather.load_config()
	assert_eq(Weather.bonus(wx, "rain", 3), 0.25)
	assert_eq(Weather.bonus(wx, "rain", 4), 0.0)
	assert_eq(Weather.bonus(wx, "clear", 1), 0.0)
	var ev := {"mode": "circuit", "track": "t", "tier": "F", "place": 3, "points": 2000.0}
	var dry := Economy.race_award(Profile.new_game(1), ev, Config.economy)
	var wet := Economy.race_award(Profile.new_game(1), ev.merged({"weather_bonus": Weather.bonus(wx, "storm", 3)}), Config.economy)
	assert_eq(int(wet.weather_dd), roundi((dry.place_dd + dry.drift_dd) * 0.6))
	assert_eq(int(wet.dd), int(dry.dd) + int(wet.weather_dd))
	assert_eq(int(wet.xp), int(dry.xp), "XP stays")
