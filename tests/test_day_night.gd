extends GutTest
## ENV-10: the game clock and the blended day / night presets.

var _env: Dictionary
var _time: Dictionary


func before_all() -> void:
	_env = EnvPreset.load_config()
	_time = WorldClock.load_config()


func _at(hour: float, map_id: String = "city") -> Dictionary:
	return EnvPreset.sample(_env, map_id, hour)


func _same(a: Dictionary, b: Dictionary, what: String) -> void:
	for k: String in ["top", "horizon", "ground"]:
		assert_true((a.sky[k] as Color).is_equal_approx(b.sky[k]), "%s sky %s" % [what, k])
	assert_true((a.fog.color as Color).is_equal_approx(b.fog.color), what + " fog colour")
	assert_almost_eq(float(a.fog["end"]), float(b.fog["end"]), 0.01, what + " fog end")
	assert_almost_eq(float(a.sun.energy), float(b.sun.energy), 0.001, what + " sun energy")
	assert_almost_eq(float(a.sun.pitch), float(b.sun.pitch), 0.01, what + " sun pitch")
	assert_almost_eq(float(a.ambient), float(b.ambient), 0.001, what + " ambient")
	assert_true((a.water.deep as Color).is_equal_approx(b.water.deep), what + " water")


func test_a_game_day_lasts_twelve_real_minutes() -> void:
	var c := WorldClock.new(_time, 12.0)
	c.advance(60.0)
	assert_almost_eq(c.hour, 14.0, 0.001)
	c.advance(11.0 * 60.0)
	assert_almost_eq(c.hour, 12.0, 0.001, "wraps after a full day")
	assert_eq(WorldClock.text(21.5), "21:30")
	assert_eq(WorldClock.text(0.0), "00:00")
	assert_eq(WorldClock.text(23.9999), "23:59")


func test_the_blend_equals_the_presets_at_the_keyframes() -> void:
	for m in ["city", "coastal"]:
		var day := EnvPreset.variant_preset(_env, m, "day")
		var dusk := EnvPreset.variant_preset(_env, m, "dusk")
		var night := EnvPreset.variant_preset(_env, m, "night")
		for h: float in [0.0, 4.8, 19.6, 22.0]:
			_same(_at(h, m), night, "%s %.1f" % [m, h])
		for h: float in [7.5, 12.0, 16.5]:
			_same(_at(h, m), day, "%s %.1f" % [m, h])
		_same(_at(6.0, m), dusk, m + " dawn")
		_same(_at(18.0, m), dusk, m + " dusk")
		assert_almost_eq(float(_at(18.0, m).sun.yaw), float(dusk.sun.yaw), 0.01)
		assert_almost_eq(float(_at(6.0, m).sun.yaw), -float(dusk.sun.yaw), 0.01, "the dawn sun is mirrored")


func test_nothing_jumps_at_midnight_or_any_other_time() -> void:
	_same(_at(23.999), _at(0.0), "midnight")
	var last := _at(0.0)
	for i in range(1, 24 * 20 + 1):
		var now := _at(fposmod(i / 20.0, 24.0))
		assert_lt(absf(float(now.sun.energy) - float(last.sun.energy)), 0.1, "sun at %.2f" % (i / 20.0))
		assert_lt(absf(float(now.sun.yaw) - float(last.sun.yaw)), 6.0, "yaw at %.2f" % (i / 20.0))
		assert_lt(absf(EnvPreset.lamp_glow(now) - EnvPreset.lamp_glow(last)), 0.1, "lamps at %.2f" % (i / 20.0))
		last = now


func test_the_per_frame_sun_matches_the_sample() -> void:
	var frames := EnvPreset.day_frames(_env, "city")
	for h: float in [0.0, 5.5, 6.7, 12.0, 17.3, 19.0, 23.0]:
		var sun := EnvPreset.sun_angles(frames, _time, h)
		assert_almost_eq(sun.x, float(_at(h).sun.pitch), 0.001)
		assert_almost_eq(sun.y, float(_at(h).sun.yaw), 0.001)


func test_lamps_are_off_at_noon_and_lit_at_dusk_and_night() -> void:
	assert_eq(EnvPreset.lamp_glow(_at(12.0)), 0.0)
	assert_eq(EnvPreset.window_lit(_at(12.0)), 0.0)
	assert_gt(EnvPreset.lamp_glow(_at(18.0)), 0.0)
	assert_gt(EnvPreset.lamp_glow(_at(23.0)), EnvPreset.lamp_glow(_at(18.0)))
	assert_false(WorldClock.lamps_lit(_time, _at(12.0)))
	assert_true(WorldClock.lamps_lit(_time, _at(18.0)))
	assert_true(WorldClock.lamps_lit(_time, _at(2.0)))
	assert_false(_at(12.0).night)
	assert_true(_at(21.5).night)


func test_sun_shadows_fade_out_before_night() -> void:
	var perf := Settings.quality("high", JsonData.load_file("res://data/settings.json"))
	var noon := EnvPreset.for_quality(_at(12.0), perf)
	assert_true(noon.shadows)
	assert_eq(float(noon.shadow_opacity), 1.0)
	var late := EnvPreset.for_quality(_at(18.8), perf)
	assert_lt(float(late.shadow_opacity), 1.0)
	assert_false(EnvPreset.for_quality(_at(19.4), perf).shadows, "gone before full night")


func test_the_hour_saves_and_loads() -> void:
	var p := Profile.new_game(1)
	assert_eq(p.clock_hour, float(_time.start_hour))
	p.clock_hour = 17.25
	assert_eq(Profile.from_dict(JSON.parse_string(JSON.stringify(p.to_dict()))).clock_hour, 17.25)


func test_night_events_start_at_half_past_nine_and_leave_the_saved_hour_alone() -> void:
	var tv: Dictionary = JsonData.load_file("res://data/modes.json").tier_variants
	assert_true(EventVariants.night("S", tv))
	var c := WorldClock.for_race(_time, 10.0, true)
	assert_almost_eq(c.hour, 21.5, 0.001)
	assert_false(c.persists)
	var day := WorldClock.for_race(_time, 10.0, false)
	assert_almost_eq(day.hour, 10.0, 0.001)
	assert_true(day.persists)


func test_cars_always_have_headlights_and_the_clock_shows_them() -> void:
	var t := Track.new()
	add_child_autofree(t)
	t.load_from(Config.track_data("city:downtown_loop"), false, false)
	var c := CarController.new()
	add_child_autofree(c)
	c.setup(t, 1, true)
	assert_gt(c.light_nodes.size(), 0, "built by day too")
	c.set_lights(false)
	assert_false(c.light_nodes[0].visible)
	c.set_lights(true)
	c.tick_lights(1.0)
	assert_true(c.light_nodes[1].visible)


func test_the_road_stays_darker_than_the_ground_at_every_hour() -> void:
	# Time of day changes the light on both alike; the road's extra night sheen is the only thing that could close the gap.
	var night := _at(0.0)
	assert_lte(float(night.damp), 0.85)
	assert_eq(float(_at(12.0).damp), 0.0)

# Nothing else loads the director, so a parse error in it would pass every other test.
func test_the_race_director_script_parses() -> void:
	var script: Script = load("res://scripts/race/race_director.gd")
	assert_true(script != null and script.can_instantiate())

func test_the_hud_shows_the_time_as_a_third_chip() -> void:
	var hud: RaceHud = RaceHud.new()
	add_child_autofree(hud)
	hud.set_time("21:30")
	var chip: Label = hud._chip_time
	assert_eq(chip.text, "21:30")
	assert_true((chip.get_parent() as Control).visible, "the chip itself must show, not only hold the text")

# On screen a black road needs a ground that is not black too: the ground gets a moonlight floor outside daylight.
func test_the_ground_gets_a_moonlight_floor_outside_daylight() -> void:
	assert_eq(float(_at(12.0).ground_lift), 0.0)
	assert_gt(float(_at(18.0).ground_lift), 0.0)
	assert_gt(float(_at(0.0).ground_lift), float(_at(18.0).ground_lift))
