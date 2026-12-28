extends GutTest
## Engine sound: all folders complete, level and folder choice, RPM in range.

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
	assert_eq(AudioMap.engine_level({"engine": "wizard", "brakes": "pro"}, false), 4)
	assert_eq(AudioMap.engine_level({"engine": "pro"}, true), 0, "specials stay stock")


func test_rpm_follows_the_gearbox_revs_and_stays_in_range() -> void:
	for folder: String in EngineAudio.LAYER_RPM:
		var lr: Array = EngineAudio.LAYER_RPM[folder]
		assert_eq(AudioMap.engine_rpm(0.0, folder), float(lr[0]), folder)
		assert_eq(AudioMap.engine_rpm(1.5, folder), float(lr[3]), folder)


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
