extends GutTest
## SYS-04 tutorial data/flag persistence and SYS-06 telemetry consent + rotation.

const SAVE := "user://test_ftue_save.json"
const LOG := "user://test_telemetry.log"


func _cleanup() -> void:
	for base in [SAVE, LOG]:
		for suffix in ["", ".tmp", ".bak", ".1", ".2", ".3"]:
			if FileAccess.file_exists(base + suffix):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(base + suffix))


func before_each() -> void:
	_cleanup()


func after_all() -> void:
	_cleanup()


func test_tutorial_steps_fit_under_three_minutes_and_reward_once_and_flag_persists() -> void:
	var t := JsonData.load_file("res://data/tutorial.json")
	var nominal := 0.0
	var worst := float(JsonData.load_file("res://data/modes.json").countdown_s)
	for s: Dictionary in t.steps:
		nominal += float(s.est_s)
		worst += float(s.timeout_s)
		assert_lte(float(s.est_s), float(s.timeout_s))
		assert_lt(str(s.text).length(), 140, "hints are short, not walls of text")
	assert_lt(nominal, 180.0, "nominal scripted time under 3 minutes")
	assert_lt(worst, 180.0, "even if every step times out the tutorial ends in under 3 minutes")
	var p := Profile.new_game(1)
	assert_false(Ftue.complete_tutorial(p, t, false).granted, "the reward comes after the driving lessons")
	assert_true(Ftue.course_pending(p))
	assert_eq(Ftue.next_step(p, JsonData.load_file("res://data/parts.json"), CarDb.load_file("res://data/cars.json").roster,
			JsonData.load_file("res://data/economy.json")), "tutorial", "the hub still points at the lessons")
	assert_eq(Ftue.next_lesson(p, LessonRule.ids()), "gutter")
	Story.mark(p, Ftue.lesson_mark("gutter"))
	assert_eq(Ftue.next_lesson(p, LessonRule.ids()), "blind", "the next one after a restart")
	var r1 := Ftue.finish_course(p, t, false)
	assert_true(r1.granted)
	assert_false(Ftue.course_pending(p))
	assert_eq(p.wallet.dd, int(t.reward.dd))
	assert_eq(p.parts_packages, 1)
	assert_eq(Ftue.complete_tutorial(p, t, false).granted, false, "a replay pays nothing")
	assert_eq(Ftue.finish_course(p, t, false).granted, false, "reward only once")
	assert_eq(p.wallet.dd, int(t.reward.dd))
	assert_true(SaveSystem.save(p, SAVE))
	var loaded: Profile = SaveSystem.load_profile(SAVE, 1).profile
	assert_true(loaded.tutorial_done, "the flag survives a restart: the tutorial does not repeat")
	var q := Profile.new_game(1)
	var skip := Ftue.complete_tutorial(q, t, true)
	assert_eq([skip.dd, skip.packages, q.wallet.dd, q.parts_packages], [0, 1, 0, 1], "skipping gives the parts package and no DD")
	assert_false(Ftue.course_pending(q))
	var old := Profile.new_game(1)
	old.tutorial_done = true
	assert_false(Ftue.course_pending(old), "a player from before the lessons is not made to take them")
	assert_false(Ftue.finish_course(old, t, false).granted)
	assert_true(q.tutorial_done and q.tutorial_skipped, "but a skip is remembered too")
	var cfg := JsonData.load_file("res://data/economy.json")
	var roster: Array[CarStats] = CarDb.load_file("res://data/cars.json").roster
	var parts := JsonData.load_file("res://data/parts.json")
	assert_eq(Ftue.next_step(Profile.new_game(1), parts, roster, cfg), "tutorial")
	assert_eq(Ftue.next_step(p, parts, roster, cfg), "upgrade", "first upgrade comes next")
	p.installed["1"] = {"engine": "budget"}
	assert_eq(Ftue.next_step(p, parts, roster, cfg), "earn", "then earn Drift Dollars")
	p.wallet.grant(100000, 0, "t")
	assert_eq(Ftue.next_step(p, parts, roster, cfg), "buy_car")
	p.owned.append(2)
	assert_eq(Ftue.next_step(p, parts, roster, cfg), "done")
	assert_eq(Ftue.menu_target("done"), {}, "no highlight once finished")
	assert_eq(Ftue.menu_target("tutorial").room, "events")
	assert_eq(Ftue.menu_target("upgrade").room, "shop")
	assert_eq(Ftue.menu_target("earn"), {"room": "race", "button": "Story"})
	assert_eq(Ftue.menu_target("buy_car").room, "garage")


func test_telemetry_respects_consent_and_rotates() -> void:
	var consent := {"on": false}
	var t := TelemetryLog.new()
	t.path = LOG
	t.max_bytes = 600
	t.keep_files = 2
	t.consent = func() -> bool: return consent.on
	assert_false(t.log_event("race_start", {"mode": "circuit"}), "consent off: nothing written")
	assert_false(FileAccess.file_exists(LOG))
	consent.on = true
	assert_true(t.log_event("race_start", {"mode": "circuit"}))
	assert_true(t.log_event("purchase", {"kind": "car", "id": 2}))
	var lines := FileAccess.get_file_as_string(LOG).strip_edges().split("\n")
	assert_eq(lines.size(), 2)
	var first: Dictionary = JSON.parse_string(lines[0])
	assert_eq(first.e, "race_start")
	assert_eq(first.p.mode, "circuit")
	for i in 60:   # push past the size cap several times
		t.log_event("roulette_spin", {"n": i, "pity": i})
	assert_true(FileAccess.file_exists(LOG + ".1"), "rotated")
	assert_false(FileAccess.file_exists(LOG + ".3"), "rotated copies stay capped at keep_files")
	assert_lt(FileAccess.open(LOG, FileAccess.READ).get_length(), 900, "the live file stays near the cap")
	consent.on = false
	var before := t.written
	t.log_event("stuck", {})
	assert_eq(t.written, before, "consent withdrawn: logging stops at once")
	var sink := {"n": 0}
	t.remote_sink = func(_e: Dictionary) -> void: sink.n += 1
	consent.on = true
	t.log_event("tutorial_step", {"step": "steer"})
	assert_eq(sink.n, 1, "Phase 10 hook receives events")


func test_every_tutorial_condition_exists_and_its_track_has_a_tight_corner() -> void:
	var t := JsonData.load_file("res://data/tutorial.json")
	var rule := FileAccess.get_file_as_string("res://scripts/onboarding/tutorial_rule.gd")
	for s: Dictionary in t.steps:
		assert_true(rule.contains("\"%s\":" % s.cond), str(s.cond))
		assert_false(str(s.text).to_lower().contains("swipe") or str(s.text).to_lower().contains("brakes itself"), str(s.id))
	var track := Track.new()
	autofree(track)
	track.load_from(Config.track_data(str(t.track)))
	var need := float(t.steps.filter(func(s: Dictionary) -> bool: return s.cond == "corner_drift")[0].need)
	var tight := 0
	for k in track.main.kappas:
		tight += 1 if absf(k) >= need else 0
	assert_gt(tight * track.main.ds, 40.0, "metres of tight corner")
