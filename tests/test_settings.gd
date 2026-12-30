extends GutTest
## SYS-02 settings: defaults, validation, quality presets, save round trip. Plus UI scale maths.

const PATH := "user://test_settings_save.json"

var cfg: Dictionary


func before_all() -> void:
	cfg = JsonData.load_file("res://data/settings.json")


func after_all() -> void:
	for suffix in ["", ".tmp", ".bak"]:
		if FileAccess.file_exists(PATH + suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH + suffix))


func test_defaults_are_complete_valid_and_missing_keys_fall_back() -> void:
	var d := Settings.defaults(cfg)
	assert_eq(d.quality, "medium")
	assert_eq(d.fps_cap, 60)
	assert_eq(d.haptics_on, true)
	assert_eq(d.telemetry_consent, false, "telemetry consent is off until the player agrees")
	assert_eq(d.text_size, 1)
	assert_eq(Settings.sanitize(d, cfg), d, "defaults are already valid")
	var old := Settings.sanitize({"steer_strength": 1.3}, cfg)   # an old save with one key
	assert_eq(old.steer_strength, 1.3)
	assert_eq(old.music_vol, d.music_vol, "missing settings use their default")
	var bad := Settings.sanitize({"music_vol": 7.0, "steer_strength": 0.0, "quality": "ultra", "fps_cap": 144, "text_size": 9, "haptics_on": "yes", "junk": 1}, cfg)
	assert_eq(bad.music_vol, 1.0, "clamped")
	assert_eq(bad.steer_strength, 0.5)
	assert_eq(bad.quality, "medium", "unknown choice -> default")
	assert_eq(bad.fps_cap, 60)
	assert_eq(bad.text_size, 2)
	assert_eq(bad.haptics_on, true, "wrong type -> default")
	assert_false(bad.has("junk"))


func test_quality_presets_scale_caps_and_low_turns_effects_off() -> void:
	var lo := Settings.quality("low", cfg)
	var mid := Settings.quality("medium", cfg)
	var hi := Settings.quality("high", cfg)
	for k in ["smoke_max", "skid_max", "flame_max", "spark_max", "camera_far"]:
		assert_lte(float(lo[k]), float(mid[k]), "%s low <= medium" % k)
		assert_lte(float(mid[k]), float(hi[k]), "%s medium <= high" % k)
	assert_eq(lo.skid_max, 0, "Low: no skid marks")
	assert_eq(lo.spark_max, 0, "Low: no sparks")
	assert_false(lo.shadows)
	assert_true(hi.shadows)
	assert_eq(Settings.quality("nonsense", cfg), mid, "unknown preset -> medium")
	assert_true(Settings.is_slow_device(30.0, cfg))
	assert_false(Settings.is_slow_device(16.7, cfg))
	assert_eq(Settings.text_scale(0, cfg), 0.85)
	assert_eq(Settings.text_scale(2, cfg), 1.2)


func test_settings_survive_a_save_and_load() -> void:
	var p := Profile.new_game(1)
	p.settings = Settings.sanitize({"music_vol": 0.25, "quality": "low", "left_handed": true, "text_size": 2, "colorblind": true, "telemetry_consent": true}, cfg)
	assert_true(SaveSystem.save(p, PATH))
	var r := SaveSystem.load_profile(PATH, 1)
	assert_eq(r.source, "main")
	var s := Settings.sanitize(r.profile.settings, cfg)
	assert_eq(s.music_vol, 0.25)
	assert_eq(s.quality, "low")
	assert_eq(s.left_handed, true)
	assert_eq(s.text_size, 2)
	assert_eq(s.colorblind, true)
	assert_eq(s.telemetry_consent, true)


func test_tap_target_dp_conversion_and_text_scale() -> void:
	# 48 dp on a 420 dpi phone drawn at 1080 px viewport width in a 1080 px window = 126 px
	assert_almost_eq(UiTheme.dp_to_px(48.0, 420.0, 1080.0, 1080.0), 126.0, 0.01)
	# a 540 px desktop window shows the 1080 px viewport at half size, 96 dpi
	assert_almost_eq(UiTheme.dp_to_px(48.0, 96.0, 540.0, 1080.0), 57.6, 0.01)
	UiTheme.text_scale = 1.2
	assert_eq(UiTheme.fs(31), 36, "UI-01: 31 snaps to the 30 step, then x1.2")
	UiTheme.text_scale = 1.0
	assert_eq(UiTheme.fs(31), 30)
	assert_ne(UiTheme.tier_color("S"), UiTheme.TIERS_CB["S"], "default palette differs from the colour-blind one")


func test_30_fps_stays_picked() -> void:   # the choices load from JSON as floats
	assert_eq(Settings.sanitize({"fps_cap": 30}, cfg).fps_cap, 30)
	assert_eq(Settings.sanitize({"fps_cap": 30.0}, cfg).fps_cap, 30, "from a save file")
