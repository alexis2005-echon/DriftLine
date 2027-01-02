extends GutTest
## Engine sound: all profiles complete, per-car mapping & tunes, electric match, RPM in range.


func test_all_profiles_have_required_files_and_rival_loop() -> void:
	var profiles: Dictionary = Config.engine_sounds.get("profiles", {})
	assert_gt(profiles.size(), 20, "all engine profiles loaded")
	for prof: String in profiles:
		var levels: Array = profiles[prof].get("levels", EngineAudio.LEVELS)
		for level: String in levels:
			for layer: String in EngineAudio.LAYERS:
				var path := "res://assets/audio/engines/%s/%s/%s.ogg" % [prof, level, layer]
				assert_true(ResourceLoader.exists(path), path)
		var rival_path := "res://assets/audio/engines/rival/rival_%s_loop.ogg" % prof
		assert_true(ResourceLoader.exists(rival_path), rival_path)


func test_every_car_has_valid_profile_distinct_tune_and_electric_match() -> void:
	var profiles: Dictionary = Config.engine_sounds.get("profiles", {})
	var cars_cfg: Dictionary = Config.engine_sounds.get("cars", {})
	var seen_tunes := {}
	for c in Config.roster + Config.specials:
		var key := str(c.id)
		assert_true(cars_cfg.has(key), "missing car id %d (%s)" % [c.id, c.display_name])
		var prof := AudioMap.engine_profile(c.id)
		assert_true(profiles.has(prof), "unknown profile %s for %s" % [prof, c.display_name])
		var tune := AudioMap.engine_tune(c.id)
		assert_true(tune >= 0.94 and tune <= 1.06, "tune %.4f out of range for %s" % [tune, c.display_name])
		var bucket: Dictionary = seen_tunes.get_or_add(prof, {})
		assert_false(bucket.has(tune), "duplicate tune %.4f in profile %s (%s)" % [tune, prof, c.display_name])
		bucket[tune] = c.id
		assert_eq(EngineAudio.is_profile_electric(prof), c.is_electric(), "electric mismatch for %s" % c.display_name)
	assert_eq(AudioMap.engine_level({}, false), 0)
	assert_eq(AudioMap.engine_level({"engine": "wizard", "brakes": "pro"}, false), 4)
	assert_eq(AudioMap.engine_level({"engine": "pro"}, true), 0, "specials stay stock")


func test_rpm_follows_the_gearbox_revs_and_stays_in_range() -> void:
	var profiles: Dictionary = Config.engine_sounds.get("profiles", {})
	for prof: String in profiles:
		var lr: Array = EngineAudio.layer_rpm_for(prof)
		assert_eq(AudioMap.engine_rpm(0.0, prof), float(lr[0]), prof)
		assert_eq(AudioMap.engine_rpm(1.5, prof), float(lr[3]), prof)


func test_engine_node_starts_pauses_and_stops() -> void:
	var e: EngineAudio = add_child_autofree(EngineAudio.new())
	e.set_engine("i6_na", 2, 1.02)
	assert_false(e.running)
	e.start()
	assert_true(e.running and e.is_processing())
	e.set_paused(true)
	assert_false(e.is_processing())
	e.set_paused(false)
	e.stop()
	assert_false(e.running)
