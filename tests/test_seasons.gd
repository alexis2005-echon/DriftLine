extends GutTest
## ENV-16 seasons, GDM-34 views and what a save keeps of them.

const ROUTES := ["suburban:hilltop_loop", "city:downtown_loop", "maple_switchbacks:leaf_fall", "midnight_bayline:midnight_run"]


func test_seasons_turn_with_racing_time() -> void:
	assert_eq(Season.at_day(0.0), "summer")
	var seen := []
	for i in 5:
		seen.append(Season.at_day(3.0 * i + 1.0))
	assert_eq(seen, ["summer", "autumn", "winter", "spring", "summer"])


func test_an_event_keeps_its_season_until_it_is_finished() -> void:
	var p := Profile.new_game(1)
	assert_eq(Season.for_event(p, ROUTES[0]), "summer")
	p.season_day = 7.0
	assert_eq(Season.for_event(p, ROUTES[0]), "summer")
	p = Profile.from_dict(p.to_dict())
	assert_eq(Season.for_event(p, ROUTES[0]), "summer", "also after closing the game")
	assert_eq(p.season_day, 7.0)
	Season.used(p, ROUTES[0])
	assert_eq(Season.for_event(p, ROUTES[0]), "winter")
	assert_eq(Season.for_event(p, "5-K"), "autumn", "Ines's duel is always in autumn")


func test_rain_falls_as_snow_only_where_the_ground_is_white() -> void:
	assert_eq(Season.weather_kind("rain", "winter", "suburban"), "snow")
	assert_eq(Season.weather_kind("storm", "winter", "suburban"), "blizzard")
	assert_eq(Season.weather_kind("rain", "winter", "coastal"), "rain")
	assert_eq(Season.weather_kind("rain", "spring", "suburban"), "rain")


func test_patches_keep_off_the_start_the_finish_and_the_braking_zones() -> void:
	for spec: String in ROUTES:
		var data := TrackGen.track_data(spec)
		var path := PathSamples.new()
		path.build(data.control_points, 2.0, data.closed)
		for id: String in ["spring", "autumn", "winter"]:
			for kind: String in Season.of(id, spec.get_slice(":", 0)).road.get("patches", []):
				var rules: Dictionary = Season.config().patch
				var brakes := PackedFloat32Array([300.0])
				var list := RoadPatches.place(path, float(data.road_width) * 0.5, Season.config().kinds[kind], rules, brakes)
				assert_gt(list.size(), 0, "%s %s" % [spec, kind])
				for q in list:
					assert_false(RoadPatches.in_braking(q.s, brakes, rules))
					assert_gt(float(q.s), 59.0, "%s %s" % [spec, id])
					assert_lt(float(q.s), path.length - 59.0, "%s %s" % [spec, id])


func test_every_view_has_its_numbers() -> void:
	for v in CameraRig.VIEWS:
		assert_true(CameraRig.NAMES.has(v))
		assert_true(v == "chase" or Config.physics.camera.views.has(v), v)
