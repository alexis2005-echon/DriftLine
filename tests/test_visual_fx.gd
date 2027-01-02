extends GutTest
## Focused tests for the four High-only optional visual effects:
## motion blur, color grading (5 styles), exponential fog, and mild planar reflections.

const SAVE := "user://test_visual_fx_save.json"

var _path := ""
var _settings := {}


func before_each() -> void:
	_path = GameState.save_path
	GameState.save_path = SAVE
	_settings = GameState.profile.settings.duplicate()


func after_each() -> void:
	GameState.profile.settings = _settings
	Prefs.apply_all()
	GameState.save_path = _path
	DirAccess.remove_absolute(SAVE)


func test_effects_default_off_gate_to_high_and_restore() -> void:
	var d := Settings.defaults(Prefs.cfg())
	assert_false(bool(d.fx_motion_blur))
	assert_eq(str(d.fx_color_grade), "off")
	assert_false(bool(d.fx_exp_fog))
	assert_false(d.has("fx_planar_reflections"))

	Prefs.set_s("quality", "high")
	Prefs.set_s("fx_motion_blur", true)
	Prefs.set_s("fx_color_grade", "cinematic")
	Prefs.set_s("fx_exp_fog", true)

	var perf: Dictionary = Config.physics.perf
	assert_true(bool(perf.fx_motion_blur))
	assert_eq(str(perf.fx_color_grade), "cinematic")
	assert_true(bool(perf.fx_exp_fog))

	# Switch down to Medium -> all effects turn off in perf, saved values stay intact
	Prefs.set_s("quality", "medium")
	perf = Config.physics.perf
	assert_false(bool(perf.fx_motion_blur))
	assert_eq(str(perf.fx_color_grade), "off")
	assert_false(bool(perf.fx_exp_fog))

	# Return to High -> saved choices are restored automatically
	Prefs.set_s("quality", "high")
	perf = Config.physics.perf
	assert_true(bool(perf.fx_motion_blur))
	assert_eq(str(perf.fx_color_grade), "cinematic")
	assert_true(bool(perf.fx_exp_fog))


func test_display_settings_ui_locks_below_high_and_shows_note() -> void:
	Prefs.set_s("quality", "high")
	Prefs.set_s("fx_motion_blur", true)
	Prefs.set_s("quality", "medium")
	var s := SettingsScreen.new()
	add_child_autofree(s)
	s.show_tab("display")
	var t := s.find_child("Toggle_fx_motion_blur", true, false) as BaseButton
	assert_not_null(t)
	assert_true(t.disabled, "toggle disabled below High")
	assert_false(t.button_pressed, "toggle visually Off below High")
	var found_note := false
	for l in s.find_children("*", "Label", true, false):
		if (l as Label).text == SettingsScreen.HIGH_NOTE:
			found_note = true
			break
	assert_true(found_note, "Requires High graphics. note shown")


func test_color_grading_five_styles_are_distinct_and_readable() -> void:
	var mid := Color(0.5, 0.5, 0.5)
	assert_eq(GradeLut.style_color(mid, "off"), mid)
	var seen: Array[Color] = [mid]
	for style: String in ["warm_sunset", "cool_night", "cinematic", "vibrant", "retro_film"]:
		var out := GradeLut.style_color(Color(0.55, 0.48, 0.42), style)
		assert_false(seen.has(out), style + " produces distinct color")
		seen.append(out)
		var dark := GradeLut.style_color(Color(0.15, 0.15, 0.15), style)
		var bright := GradeLut.style_color(Color(0.85, 0.85, 0.85), style)
		assert_gt(bright.get_luminance() - dark.get_luminance(), 0.45, style + " preserves readability")
	var env_cfg := EnvPreset.load_config()
	var perf := Settings.quality("high", Prefs.cfg()).duplicate()
	perf["fx_color_grade"] = "warm_sunset"
	var p := EnvPreset.for_quality(EnvPreset.get_preset(env_cfg, "city", false), perf)
	var w := WorldEnv.build(p)
	assert_true((w.env as Environment).adjustment_enabled)
	assert_not_null((w.env as Environment).adjustment_color_correction)
	(w.sun as DirectionalLight3D).free()


func test_exponential_fog_blends_with_weather_and_reverts_when_off() -> void:
	var env_cfg := EnvPreset.load_config()
	var wx_cfg := Weather.load_config()
	var perf := Settings.quality("high", Prefs.cfg()).duplicate()
	var base := EnvPreset.get_preset(env_cfg, "city", false)
	var rain := Weather.over(base, wx_cfg, "rain")

	# Off -> depth fog
	perf["fx_exp_fog"] = false
	var w_off := WorldEnv.build(EnvPreset.for_quality(base, perf))
	assert_eq((w_off.env as Environment).fog_mode, Environment.FOG_MODE_DEPTH)
	(w_off.sun as DirectionalLight3D).free()

	# On -> exponential fog; rain density stays gentle and capped
	perf["fx_exp_fog"] = true
	var p_clear := EnvPreset.for_quality(base, perf)
	var p_rain := EnvPreset.for_quality(rain, perf)
	var ef_clear := WorldEnv.exp_fog_params(p_clear)
	var ef_rain := WorldEnv.exp_fog_params(p_rain)
	assert_gt(float(ef_clear.density), 0.001)
	assert_lt(float(ef_clear.density), 0.005)
	assert_gt(float(ef_rain.density), float(ef_clear.density))
	assert_lte(float(ef_rain.density), 0.016, "weather exp fog density stays readable")
	var w_on := WorldEnv.build(p_clear)
	assert_eq((w_on.env as Environment).fog_mode, Environment.FOG_MODE_EXPONENTIAL)
	(w_on.sun as DirectionalLight3D).free()


func test_motion_blur_scales_with_speed_and_respects_flags() -> void:
	assert_eq(MotionBlur.strength_for(60.0, 60.0, false, false), 0.0)
	assert_eq(MotionBlur.strength_for(60.0, 60.0, true, true), 0.0, "off in reduced motion")
	assert_eq(MotionBlur.strength_for(10.0, 60.0, true, false), 0.0, "off at low speed")
	var mid := MotionBlur.strength_for(40.0, 60.0, true, false)
	var fast := MotionBlur.strength_for(65.0, 60.0, true, false)
	assert_gt(mid, 0.0)
	assert_gt(fast, mid)
	assert_lte(fast, MotionBlur.MAX_STRENGTH)
	assert_not_null(load("res://assets/shaders/motion_blur.gdshader"))


func test_flare_fx_shader_compiles_and_puff_budget_is_lean() -> void:
	var sh := load("res://assets/shaders/flare_fx.gdshader") as Shader
	assert_not_null(sh)
	var dressing := JsonData.load_file("res://data/dressing.json")
	var fg: Dictionary = dressing.default.flare_gates
	assert_lte(int(fg.puffs_max), 5, "capped flare smoke puffs prevent start-line overdraw")


func test_part2_fx_defaults_gating_harmony_and_ui_tags() -> void:
	var d := Settings.defaults(Prefs.cfg())
	for k in ["fx_instancing", "fx_pbr", "fx_bloom", "fx_volumetric", "fx_anime"]:
		assert_false(bool(d[k]), k + " defaults off")
	assert_not_null(load("res://assets/shaders/volumetric_beam.gdshader"))
	assert_not_null(load("res://assets/shaders/anime_outline.gdshader"))
	# High-only gating for volumetric & anime; bloom/instancing/pbr work on medium
	Prefs.set_s("quality", "medium")
	Prefs.set_s("fx_bloom", true)
	Prefs.set_s("fx_instancing", true)
	Prefs.set_s("fx_pbr", true)
	Prefs.set_s("fx_volumetric", true)
	Prefs.set_s("fx_anime", true)
	var perf: Dictionary = Config.physics.perf
	assert_true(bool(perf.fx_bloom))
	assert_true(bool(perf.fx_instancing))
	assert_true(bool(perf.fx_pbr))
	assert_false(bool(perf.fx_volumetric), "volumetric gated to High")
	assert_false(bool(perf.fx_anime), "anime gated to High")
	# Anime + Bloom / PBR harmony tightens glow & highlights
	var b_plain := VisualFxManager.bloom_params(true, false)
	var b_anime := VisualFxManager.bloom_params(true, true)
	assert_lt(float(b_anime.intensity), float(b_plain.intensity))
	assert_gt(float(b_anime.threshold), float(b_plain.threshold))
	var p_plain := VisualFxManager.pbr_params(true, false)
	var p_anime := VisualFxManager.pbr_params(true, true)
	assert_lt(float(p_anime.clearcoat), float(p_plain.clearcoat))
	# Display settings UI shows tags and only ONE Color grading block
	var s := SettingsScreen.new()
	add_child_autofree(s)
	s.show_tab("display")
	var cg_count := 0
	var tags_found := {}
	for l in s.find_children("*", "Label", true, false):
		var txt := (l as Label).text
		if txt == "Color grading":
			cg_count += 1
		if txt in ["Light", "Medium", "High only"]:
			tags_found[txt] = true
	assert_eq(cg_count, 1, "reuses existing Color grading without duplicating")
	assert_true(tags_found.has("Light") and tags_found.has("Medium") and tags_found.has("High only"), "performance tags shown")
	var tv := s.find_child("Toggle_fx_volumetric", true, false) as BaseButton
	var ta := s.find_child("Toggle_fx_anime", true, false) as BaseButton
	assert_true(tv != null and tv.disabled, "volumetric disabled below High")
	assert_true(ta != null and ta.disabled, "anime disabled below High")
