extends GutTest
## Engine sound: all folders complete, level and folder choice, RPM in range.

var _engine: Dictionary = JsonData.load_file("res://data/feedback.json").audio.engine


func test_all_category_level_folders_have_four_layers() -> void:
	for category: String in EngineAudio.LAYER_RPM:
		for level: String in EngineAudio.LEVELS:
			for layer: String in EngineAudio.LAYERS:
				var path := "res://assets/audio/engines/%s/%s/%s.ogg" % [category, level, layer]
				assert_true(ResourceLoader.exists(path), path)


func test_folder_and_level_choice() -> void:
	for c in Config.roster + Config.specials:
		assert_true(EngineAudio.LAYER_RPM.has(AudioMap.engine_folder(c.category, c.key)), c.display_name)
	assert_eq(AudioMap.engine_level({}, false), 0)
	assert_eq(AudioMap.engine_level({"engine": "wizard", "tires": "pro"}, false), 4)
	assert_eq(AudioMap.engine_level({"engine": "pro"}, true), 0, "specials stay stock")


func test_rpm_stays_in_range_and_gears_have_hysteresis() -> void:
	for folder: String in EngineAudio.LAYER_RPM:
		var lr: Array = EngineAudio.LAYER_RPM[folder]
		var gear := 0
		for i in 241:
			var frac := (i if i <= 120 else 240 - i) / 100.0
			var r := AudioMap.engine_rpm(frac, gear, folder, _engine)
			gear = r.gear
			assert_between(float(r.rpm), float(lr[0]), float(lr[3]), "%s at %.2f" % [folder, frac])
	assert_eq(AudioMap.engine_rpm(0.21, 0, "import", _engine).gear, 0, "just over the shift point: hold")
	assert_eq(AudioMap.engine_rpm(0.19, 1, "import", _engine).gear, 1, "just under it: hold")
	assert_eq(AudioMap.engine_rpm(1.0, 0, "electric", _engine).gear, 0)


func test_engine_node_starts_pauses_and_stops() -> void:
	var e: EngineAudio = add_child_autofree(EngineAudio.new())
	e.set_engine("touring", 2)
	assert_false(e.running)
	e.start()
	assert_true(e.running and e.is_processing())
	e.set_paused(true)
	assert_false(e.is_processing())
	e.set_paused(false)
	e.stop()
	assert_false(e.running)
