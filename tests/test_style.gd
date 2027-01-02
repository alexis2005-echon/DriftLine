extends GutTest
## PCU-06: style points per kit level, XP multiplier cap, race XP; kits are cosmetic.

var st: Dictionary


func before_all() -> void:
	st = JsonData.load_file("res://data/style.json")


func test_points_per_level_and_the_cap() -> void:
	assert_eq(Style.score({}, st), 0.0)
	assert_eq(Style.xp_multiplier(0.0, st), 1.0, "stock car = x1.00")
	for e: Array in [["minimal", 40.0, 1.16], ["sport", 80.0, 1.32], ["widebody", 125.0, 1.5]]:
		assert_eq(Style.score({"level": e[0]}, st), e[1])
		assert_almost_eq(Style.xp_multiplier(e[1], st), e[2], 0.0001)
	assert_eq(Style.xp_multiplier(100000.0, st), 1.5)


func test_race_xp_uses_the_multiplier() -> void:
	var eco := JsonData.load_file("res://data/economy.json")
	var ev := {"mode": "circuit", "track": "t", "tier": "F", "place": 4, "points": 0.0}
	var a := Economy.race_award(Profile.new_game(1), ev, eco)
	ev["style_mult"] = 1.32
	assert_eq(Economy.race_award(Profile.new_game(1), ev, eco).xp, roundi(a.xp * 1.32))


func test_a_kit_changes_no_car_stats() -> void:
	var path := GameState.save_path
	var profile := GameState.profile
	GameState.save_path = "user://test_style.json"
	GameState.profile = Profile.new_game(1)
	var before := GameState.effective_car(1).physics_values(JsonData.load_physics())
	GameState.profile.owned_kits.append("1_widebody")
	GameState.profile.opened.append(Unlocks.opened_key("kit", "widebody", "1_widebody"))   # the level and story gate is open
	assert_true(GameState.equip_kit(1, "1_widebody"))
	assert_eq(GameState.style_score(1), 125.0)
	assert_eq(GameState.effective_car(1).physics_values(JsonData.load_physics()), before)
	GameState.save_path = path
	GameState.profile = profile
	DirAccess.remove_absolute("user://test_style.json")

