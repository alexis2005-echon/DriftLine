extends GutTest
## SYS-09 the signed save and the clock guard.

const PATH := "user://test_seal.json"


func after_each() -> void:
	for s in ["", ".tmp", ".bak"]:
		if FileAccess.file_exists(PATH + s):
			DirAccess.remove_absolute(PATH + s)


func _edit(from: String, to: String) -> void:
	var text := FileAccess.get_file_as_string(PATH)
	assert_true(text.contains(from), "the edit finds its place")
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	f.store_string(text.replace(from, to))
	f.close()


func test_a_hundred_honest_round_trips() -> void:
	var p := Profile.new_game(1)
	p.clock_hour = 13.123456789
	var bad := 0
	for i in 100:
		p.wallet.grant(i * 7, i % 3, "t")
		p.stats.drift.best_x5_hold_s = i / 7.0
		SaveSystem.save(p, PATH)
		var r := SaveSystem.load_profile(PATH, 1)
		bad += int(r.source != "main" or r.profile.edited or JSON.stringify(r.profile.to_dict()) != JSON.stringify(p.to_dict()))
		p = r.profile
	assert_eq(bad, 0)


func test_edited_money_loads_the_backup() -> void:
	var p := Profile.new_game(1)
	p.wallet.grant(500, 0, "t")
	SaveSystem.save(p, PATH)
	SaveSystem.save(p, PATH)
	_edit("\\\"dd\\\":500", "\\\"dd\\\":999999")
	var r := SaveSystem.load_profile(PATH, 1)
	assert_eq([r.source, r.profile.wallet.dd, r.profile.edited], ["backup", 500, false])


func test_edited_money_without_a_backup_is_kept_and_marked() -> void:
	var p := Profile.new_game(1)
	p.wallet.grant(500, 0, "t")
	SaveSystem.save(p, PATH)
	_edit("\\\"dd\\\":500", "\\\"dd\\\":777")
	var r := SaveSystem.load_profile(PATH, 1)
	assert_eq([r.source, r.profile.wallet.dd, r.profile.edited], ["main", 777, true])
	SaveSystem.save(r.profile, PATH)
	assert_true(SaveSystem.load_profile(PATH, 1).profile.edited, "the mark stays")


func test_things_that_do_not_exist_are_taken_out() -> void:
	var p := Profile.new_game(1)
	p.owned.append_array([9999, 101])
	p.active_car = 9999
	p.installed = {"1": {"engine": "pro", "wings": "pro", "brakes": "golden"}}
	SaveSystem.save(p, PATH)
	var q: Profile = SaveSystem.load_profile(PATH, 1).profile
	assert_eq([q.owned, q.active_car, q.installed], [[1] as Array[int], 1, {"1": {"engine": "pro"}}])


func test_a_clock_set_back_pays_nothing() -> void:
	var p := Profile.new_game(1)
	assert_true(Economy.claim_daily(p, 100, Config.economy).claimed)
	assert_false(Economy.claim_daily(p, 99, Config.economy).claimed)
	assert_false(Economy.claim_daily(p, 100, Config.economy).claimed)
	assert_true(Economy.claim_daily(p, 101, Config.economy).claimed)
	assert_eq(p.login_streak, 2)


## The scripts in tests/sim and tests/soak run without the autoloads. What they load must not name one.
func test_the_standalone_scripts_do_not_reach_an_autoload() -> void:
	var seen := {}
	var todo := ["res://scripts/logic/vehicle_sim.gd", "res://scripts/logic/profile.gd", "res://scripts/logic/ai_driver.gd", "res://scripts/logic/economy.gd"]
	var classes := {}
	for c: Dictionary in ProjectSettings.get_global_class_list():
		classes[c["class"]] = c["path"]
	var word := RegEx.create_from_string("\\b[A-Z][A-Za-z0-9]+\\b")
	var auto := RegEx.create_from_string("\\b(Config|GameState|Prefs|AudioManager|Telemetry)\\.")
	while not todo.is_empty():
		var path: String = todo.pop_back()
		if seen.has(path) or not path.begins_with("res://scripts/logic/"):
			continue
		seen[path] = true
		var code := ""
		for line in FileAccess.get_file_as_string(path).split("\n"):
			code += line.get_slice("#", 0) + "\n"
		assert_null(auto.search(code), "%s uses an autoload" % path)
		for m in word.search_all(code):
			if classes.has(m.get_string()):
				todo.append(classes[m.get_string()])
