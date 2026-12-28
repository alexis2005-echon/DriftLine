extends GutTest
## GDM-25: automatic weather that stays until the route is finished, and what it does to grip and view.

const SPEC := "city:downtown_loop"
var _cfg: Dictionary


func before_all() -> void:
	_cfg = Weather.load_config()


func _roll(p: Profile, spec: String, s: int) -> String:
	var r := RandomNumberGenerator.new()
	r.seed = s
	return Weather.for_route(p, spec, _cfg, r)


func test_the_weather_stays_through_restarts_and_a_closed_game_until_the_route_is_finished() -> void:
	var p := Profile.new_game(1)
	var first := _roll(p, SPEC, 1)
	for s in 40:
		assert_eq(_roll(p, SPEC, s), first, "a restart")
	var loaded := Profile.from_dict(JSON.parse_string(JSON.stringify(p.to_dict())))
	for s in 40:
		assert_eq(_roll(loaded, SPEC, s + 100), first, "after closing the game")
	Weather.used(loaded, SPEC)
	assert_false(loaded.weather.has(SPEC), "finished: the next visit rolls again")


func test_bad_weather_is_the_exception() -> void:
	var n := {"clear": 0, "rain": 0, "fog": 0, "storm": 0}
	for s in 4000:
		var p := Profile.new()
		p.clock_hour = 12.0
		n[_roll(p, SPEC, s)] += 1
	assert_gt(n.clear / 4000.0, 0.6)
	assert_between(n.rain / 4000.0, 0.09, 0.15)
	assert_between(n.fog / 4000.0, 0.03, 0.09)
	assert_between(n.storm / 4000.0, 0.03, 0.09)   # a summer (ENV-16)


func test_grip_and_view() -> void:
	assert_eq(Weather.grip(_cfg, "clear", 1.0), 1.0)
	assert_eq(Weather.grip(_cfg, "fog", 1.0), 1.0)
	assert_almost_eq(Weather.grip(_cfg, "rain", 1.0), 0.5, 0.001)
	assert_almost_eq(Weather.grip(_cfg, "storm", 1.0), 0.5, 0.001)
	assert_gte(Weather.grip(_cfg, "rain", 0.75) * 0.75, float(_cfg.grip_floor) - 0.001, "dirt keeps a floor")
	assert_almost_eq(float(_cfg.kinds.rain.view), 0.5, 0.001)
	assert_almost_eq(float(_cfg.kinds.fog.view), 0.25, 0.001)
	assert_lte(float(_cfg.kinds.storm.view), 0.25, "the hard one")


func test_an_unknown_weather_in_a_save_is_dropped() -> void:
	var p := Profile.from_dict(Profile.new_game(1).to_dict().merged({"weather": {SPEC: "snow", "city:bridge_run": "rain"}}, true))
	assert_eq(p.weather, {"city:bridge_run": "rain"})
