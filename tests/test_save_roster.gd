extends GutTest
## SYS-01 save system, CAR-01 mapping, CAR-04 reference-field rule. Pure logic + temp files in user://.

const DEV_FIELD := "design_reference_dev_only"   # the real-car notes; no shipped file may hold the field

const PATH := "user://test_save.json"


func _cleanup() -> void:
	for suffix in ["", ".tmp", ".bak", ".unreadable"]:
		if FileAccess.file_exists(PATH + suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH + suffix))


func before_each() -> void:
	_cleanup()


func after_all() -> void:
	_cleanup()


func _sample() -> Profile:
	var p := Profile.new_game(1)
	p.wallet.grant(1234, 7, "test")
	p.level = 6
	p.xp = 42
	p.owned.append(5)
	p.active_car = 5
	p.first_wins["circuit_loop"] = true
	p.login_streak = 3
	p.last_login_day = 20000
	p.settings["steer_strength"] = 1.3
	return p


func test_save_load_round_trip() -> void:
	var p := _sample()
	assert_true(SaveSystem.save(p, PATH))
	var r := SaveSystem.load_profile(PATH, 1)
	assert_eq(r.source, "main")
	assert_eq(JSON.stringify(r.profile.to_dict()), JSON.stringify(p.to_dict()), "profile identical after the round trip")
	assert_false(FileAccess.file_exists(PATH + ".tmp"), "temp file is gone after the atomic move")


func test_corrupt_save_falls_back_to_backup_then_to_new_game() -> void:
	var p := _sample()
	SaveSystem.save(p, PATH)
	p.wallet.grant(500, 0, "second save")
	SaveSystem.save(p, PATH)   # now save.json = newest, save.json.bak = previous good save
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	f.store_string("{ this is not json")
	f.close()
	var r := SaveSystem.load_profile(PATH, 1)
	assert_eq(r.source, "backup")
	assert_eq(r.profile.wallet.dd, 1234, "backup holds the previous save")
	f = FileAccess.open(PATH + ".bak", FileAccess.WRITE)
	f.store_string("{\"version\": 1, \"data\": {\"wallet\": {\"dd\": -5, \"gold\": 0}}}")   # valid JSON, invalid profile
	f.close()
	var r2 := SaveSystem.load_profile(PATH, 1)
	assert_eq(r2.source, "new", "invalid files are never half-loaded")
	assert_eq(r2.profile.owned, [1] as Array[int])
	assert_eq(r2.profile.wallet.dd, 0)
	# A save written by a newer game version is refused, not guessed.
	f = FileAccess.open(PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": SaveSystem.VERSION + 1, "data": _sample().to_dict()}))
	f.close()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH + ".bak"))
	assert_eq(SaveSystem.load_profile(PATH, 1).source, "new")
	assert_false(CloudSave.is_available(), "cloud save is a stub")


func test_a_save_that_does_not_read_is_kept_and_never_replaces_the_backup() -> void:
	var p := _sample()
	SaveSystem.save(p, PATH)
	p.wallet.grant(500, 0, "second save")
	SaveSystem.save(p, PATH)   # main = 1734 DD, backup = 1234 DD
	var newer := JSON.stringify({"version": SaveSystem.VERSION + 1, "data": "from a newer game"})
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	f.store_string(newer)
	f.close()
	assert_eq(SaveSystem.load_profile(PATH, 1).source, "backup")
	p.wallet.grant(1, 0, "play on")
	assert_true(SaveSystem.save(p, PATH))
	assert_eq(FileAccess.get_file_as_string(PATH + ".unreadable"), newer, "the unreadable file is kept, not overwritten")
	assert_eq(SaveSystem.load_profile(PATH + ".bak", 1).profile.wallet.dd, 1234, "the good backup is not replaced by the damaged file")
	assert_eq(SaveSystem.load_profile(PATH, 1).profile.wallet.dd, 1735)


func test_a_save_with_wrong_value_types_loads_with_defaults() -> void:
	var d := _sample().to_dict()
	d.login_streak = [1, 2]
	d.parts_packages = {"a": 1}
	d.kit_tokens = null
	d.installed = {"1": "bad", "5": {"engine": "pro"}}
	d.damage = {"1": {}}
	d.tandem = {"b": []}
	d.campaign = {"stars": {"1-1": {}}}
	var p := Profile.from_dict(d)
	assert_not_null(p, "a wrong type is a default, not a crash")
	SaveSystem.clean(p)
	assert_eq(p.login_streak, 0)
	assert_false(p.installed.has("1"), "a car's fitted parts that are not a dictionary are dropped")
	assert_eq(p.installed["5"].engine, "pro")
	assert_eq(p.wallet.dd, 1234, "money is untouched")


func test_stat_mapping_makes_categories_drive_differently_and_keeps_the_phase1_baseline() -> void:
	var physics := JsonData.load_physics()
	var roster: Array[CarStats] = CarDb.load_file("res://data/cars.json").roster
	var tsubame := roster[0]
	var v := tsubame.physics_values(physics)
	assert_almost_eq(float(v.top_speed), 170.0 / 3.6, 0.05, "starter has its real top speed")
	assert_almost_eq(float(v.accel), 12.15 * 0.15, 0.05)
	assert_almost_eq(float(v.grip_drift), 4.5, 0.01)
	# Same stats, different category: Powerhouse slides longer.
	var a := CarStats.from_entry({"id": 900, "category": "Import", "tier": "C", "stats": {"acceleration": 50, "top_speed": 50, "handling": 50, "grip": 50, "boost": 50}})
	var b := CarStats.from_entry({"id": 901, "category": "Powerhouse", "tier": "C", "stats": {"acceleration": 50, "top_speed": 50, "handling": 50, "grip": 50, "boost": 50}})
	assert_lt(float(b.physics_values(physics).grip_drift), float(a.physics_values(physics).grip_drift))
	# More top-speed stat is always faster, all the way up.
	var hi := CarStats.from_entry({"id": 903, "category": "Touring", "tier": "S", "stats": {"top_speed": 90}})
	var lo := CarStats.from_entry({"id": 904, "category": "Touring", "tier": "S", "stats": {"top_speed": 80}})
	assert_gt(float(hi.physics_values(physics).top_speed), float(lo.physics_values(physics).top_speed))


func test_dev_reference_field_is_never_loaded_or_shipped_in_game_files() -> void:
	var db := CarDb.load_file("res://data/cars.json")
	assert_eq(db.roster.size(), (JsonData.load_file("res://data/cars.json").cars as Array).size())
	for c: CarStats in db.roster:
		for prop in c.get_property_list():
			assert_false(str(prop.name).contains("design_reference"), "CarStats has no reference property")
	var hits: Array[String] = []
	for dir in ["res://scripts", "res://scenes"]:
		_scan(dir, DEV_FIELD, hits)
	assert_eq(hits, [] as Array[String], "no shipped script or scene names the field")
	assert_false(FileAccess.get_file_as_string("res://data/cars.json").contains(DEV_FIELD), "nor does the roster data")


func _scan(dir: String, needle: String, hits: Array[String]) -> void:
	var d := DirAccess.open(dir)
	if d == null:
		return
	for sub in d.get_directories():
		_scan(dir.path_join(sub), needle, hits)
	for f in d.get_files():
		if f.ends_with(".gd") or f.ends_with(".tscn") or f.ends_with(".tres"):
			if FileAccess.get_file_as_string(dir.path_join(f)).contains(needle):
				hits.append(dir.path_join(f))


## STAB-04: a save from before the first migration comes through every step, whatever order they are written in.
func test_a_very_old_save_gets_every_field_and_keeps_what_it_had() -> void:
	var old := {"wallet": {"dd": 700, "gold": 3}, "tutorial_done": true, "owned_kits": ["a", "b"], "equipped": {"1": "a"}}
	var d := SaveSystem.migrate(old.duplicate(true), 0)
	assert_eq(int(d.wallet.dd), 700)
	assert_eq(d.tutorial_done, true, "kept")
	assert_eq(d.tutorial_skipped, false)
	assert_eq(d.first_run_measured, false)
	for k in ["quests", "installed", "pity", "spins", "xp_boost_races"]:
		assert_true(d.has(k), k)
	for k in ["unlocked_vehicles", "liveries", "part_tokens", "roulette_log", "spare_tyres"]:
		assert_eq(d[k] as Array, [], k)
	assert_eq(int(d.kit_tokens), 2, "each old part kit became a token")
	assert_eq(d.owned_kits as Array, [])
	assert_eq(d.equipped as Dictionary, {})


## v14 -> v15: cars speed up slower, so the old best times go. Medals stay.
func test_a_v14_save_loses_its_best_times_and_keeps_its_medals() -> void:
	var old := {"tt": {"city:downtown_loop:F": {"time": 61.5, "hash": "x", "medal": 2}}}
	var d := SaveSystem.migrate(old.duplicate(true), 14)
	var e: Dictionary = d.tt["city:downtown_loop:F"]
	assert_eq([float(e.time), int(e.medal), str(d.notice)], [0.0, 2, "tt_cleared"])
