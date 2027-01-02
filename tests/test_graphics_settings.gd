extends GutTest
## Tests for Depth of Field and Draw Distance display settings: ranges, defaults per preset, and High-only DoF gating.

var _cfg: Dictionary


func before_each() -> void:
	_cfg = JsonData.load_file("res://data/settings.json")


func test_choices_and_defaults_exist() -> void:
	assert_eq(_cfg.choices.fx_dof, ["off", "low", "high"])
	assert_eq(_cfg.choices.draw_distance, ["short", "normal", "far"])
	assert_eq(_cfg.defaults.fx_dof, "off")
	assert_eq(_cfg.defaults.draw_distance, "normal")


func test_preset_defaults() -> void:
	assert_eq(Settings.default_draw_distance("low", _cfg), "short")
	assert_eq(Settings.default_draw_distance("medium", _cfg), "normal")
	assert_eq(Settings.default_draw_distance("high", _cfg), "far")
	assert_eq(str(Settings.quality("low", _cfg).fx_dof), "off")
	assert_eq(str(Settings.quality("medium", _cfg).fx_dof), "off")
	assert_eq(str(Settings.quality("high", _cfg).fx_dof), "off")


func test_dof_unavailable_below_high() -> void:
	assert_false(Settings.dof_available("low"))
	assert_false(Settings.dof_available("medium"))
	assert_true(Settings.dof_available("high"))
	assert_eq(Settings.effective_dof({"quality": "low", "fx_dof": "high"}, _cfg), "off")
	assert_eq(Settings.effective_dof({"quality": "medium", "fx_dof": "low"}, _cfg), "off")
	assert_eq(Settings.effective_dof({"quality": "high", "fx_dof": "low"}, _cfg), "low")
	assert_eq(Settings.effective_dof({"quality": "high", "fx_dof": "high"}, _cfg), "high")


func test_sanitize_drops_invalid_values_and_fills_preset_draw_distance() -> void:
	var low := Settings.sanitize({"quality": "low", "fx_dof": "ultra"}, _cfg)
	assert_eq(low.draw_distance, "short")
	assert_eq(low.fx_dof, "off")
	var high := Settings.sanitize({"quality": "high", "draw_distance": "infinite", "fx_dof": "high"}, _cfg)
	assert_eq(high.draw_distance, "normal")   # invalid value falls back to default
	assert_eq(high.fx_dof, "high")
	var high_default := Settings.sanitize({"quality": "high"}, _cfg)
	assert_eq(high_default.draw_distance, "far")


func test_draw_distance_values_scale_monotonically_inside_fog() -> void:
	var s := Settings.draw_distance_values("short", _cfg)
	var n := Settings.draw_distance_values("normal", _cfg)
	var f := Settings.draw_distance_values("far", _cfg)
	for key: String in ["camera_far", "scenery_m", "parked_m", "traffic_m"]:
		assert_lt(float(s[key]), float(n[key]), "%s short < normal" % key)
		assert_lt(float(n[key]), float(f[key]), "%s normal < far" % key)
	for d: Dictionary in [s, n, f]:
		assert_lte(float(d.traffic_m), float(d.scenery_m), "traffic culls inside scenery/fog distance")
		assert_lt(float(d.scenery_m), float(d.camera_far), "scenery culls inside camera far plane")


func test_prefs_applies_dof_and_draw_distance_live() -> void:
	var prev_q := str(Prefs.get_s("quality"))
	var prev_dd := str(Prefs.get_s("draw_distance"))
	var prev_dof := str(Prefs.get_s("fx_dof"))
	Prefs.set_s("quality", "low", false)
	assert_eq(str(Prefs.get_s("draw_distance")), "short")
	assert_eq(str(Config.physics.perf.fx_dof), "off")
	assert_eq(float(Config.physics.camera.far), float(Settings.draw_distance_values("short", _cfg).camera_far))
	Prefs.set_s("quality", "high", false)
	assert_eq(str(Prefs.get_s("draw_distance")), "far")
	Prefs.set_s("fx_dof", "high", false)
	assert_eq(str(Config.physics.perf.fx_dof), "high")
	Prefs.set_s("quality", "medium", false)
	assert_eq(str(Prefs.get_s("draw_distance")), "normal")
	assert_eq(str(Config.physics.perf.fx_dof), "off")
	# Restore previous prefs in memory without touching disk.
	Prefs.set_s("quality", prev_q, false)
	Prefs.set_s("draw_distance", prev_dd, false)
	Prefs.set_s("fx_dof", prev_dof, false)
