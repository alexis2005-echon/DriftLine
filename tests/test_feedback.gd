extends GutTest
## SYS-05 pure mappings: engine pitch, tyre screech, haptic rules.

var cfg: Dictionary


func before_all() -> void:
	cfg = JsonData.load_file("res://data/feedback.json")


func test_engine_pitch_screech_and_haptics_rules() -> void:
	var a: Dictionary = cfg.audio
	var idle := AudioMap.engine_pitch(0.0, 1.0, "Touring", a)
	var top := AudioMap.engine_pitch(1.0, 1.0, "Touring", a)
	assert_lt(idle, top, "pitch rises with speed")
	assert_gt(AudioMap.engine_pitch(0.5, 1.0, "Touring", a), AudioMap.engine_pitch(0.5, 0.0, "Touring", a), "more throttle, higher pitch")
	assert_gt(AudioMap.engine_pitch(0.5, 1.0, "Electric", a), AudioMap.engine_pitch(0.5, 1.0, "Powerhouse", a), "category offset: EV whine above V8 rumble")
	assert_lt(AudioMap.engine_volume_db(0.0, a), AudioMap.engine_volume_db(1.0, a))
	assert_eq(AudioMap.skid_volume_db(5.0, a), -80.0, "no screech below the slip threshold")
	assert_gt(AudioMap.skid_volume_db(25.0, a), AudioMap.skid_volume_db(12.0, a))
	assert_almost_eq(AudioMap.skid_volume_db(-60.0, a), float(a.skid.vol_max_db), 0.001, "slip sign does not matter, loudest at full slip")
	assert_false(Haptics.should_vibrate(false, true), "haptics off: nothing vibrates")
	assert_false(Haptics.should_vibrate(true, false), "never on desktop")
	assert_true(Haptics.should_vibrate(true, true))
	var weak := Haptics.pattern("reward", 0.5, cfg.haptics)
	var strong := Haptics.pattern("reward", 1.0, cfg.haptics)
	assert_eq(weak.size(), 3)
	assert_almost_eq(float(weak[0].amp), float(strong[0].amp) * 0.5, 0.001, "strength scales the amplitude")
	assert_eq(Haptics.pattern("nope", 1.0, cfg.haptics).size(), 0)
	for kind in ["drift_start", "boost", "collision", "reward", "ui_confirm"]:
		assert_gt(Haptics.pattern(kind, 1.0, cfg.haptics).size(), 0, "pattern %s exists" % kind)
	for sound in ["engine_loop", "skid_loop", "boost", "ui_click", "ui_confirm", "ui_back", "coin", "finish", "roulette_tick", "roulette_win", "music_menu", "music_race"]:
		assert_true(FileAccess.file_exists("res://assets/audio/%s.wav" % sound) or FileAccess.file_exists("res://assets/audio/%s.ogg" % sound), "sound file %s" % sound)


func test_haptics_test_sequence_covers_every_pattern_in_order() -> void:
	var cfg: Dictionary = JsonData.load_file("res://data/feedback.json").haptics
	var seq := Haptics.test_sequence(1.0, cfg)
	var kinds := {}
	var last := -1.0
	for e in seq:
		kinds[e.kind] = true
		assert_gt(e.at_s, last - 0.0001, "events are in time order")
		last = e.at_s
	assert_eq(kinds.size(), cfg.patterns.size())
