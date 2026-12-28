extends GutTest
## ENV-01 environment presets: data completeness, variant choice, quality trimming, engine objects, water shader.

const MAPS := ["city", "suburban", "coastal", "mountain_pass", "dirt_rally", "closed_circuit", "midnight_bayline", "maple_switchbacks", "pinewood_ring", "prairie_junction", "ironhook_port", "patchwork_ridge"]

var _cfg: Dictionary
var _settings: Dictionary


func before_all() -> void:
	_cfg = EnvPreset.load_config()
	_settings = JsonData.load_file("res://data/settings.json")


func _perf(q: String) -> Dictionary:
	return Settings.quality(q, _settings)


func test_every_map_has_day_dusk_and_night() -> void:
	for m in MAPS:
		for v in EnvPreset.VARIANTS:
			var p := EnvPreset.get_preset(_cfg, m, v == "night")
			assert_false(p.is_empty(), "%s %s" % [m, v])
		for v in EnvPreset.VARIANTS:
			assert_true(_cfg.maps[m].has(v), "%s has %s" % [m, v])
		assert_true(_cfg.maps[m].has("accent"), m + " accent")


func test_night_events_use_night_and_city_defaults_to_dusk() -> void:
	assert_eq(EnvPreset.variant_for(_cfg, "city", false), "dusk")
	assert_eq(EnvPreset.variant_for(_cfg, "coastal", false), "day")
	for m in MAPS:
		assert_eq(EnvPreset.variant_for(_cfg, m, true), "night", m)
		assert_true(EnvPreset.get_preset(_cfg, m, true).night)


func test_unknown_map_falls_back_and_track_ids_map_to_maps() -> void:
	assert_false(EnvPreset.get_preset(_cfg, "", false).is_empty(), "flat test track still gets a preset")
	assert_eq(EnvPreset.map_of_track("coastal:coastal_sprint"), "coastal")
	assert_eq(EnvPreset.map_of_track("circuit_loop"), "")


func test_preset_fields_are_sane() -> void:
	for m in MAPS:
		for night in [false, true]:
			var p := EnvPreset.get_preset(_cfg, m, night)
			assert_lt(p.sun.pitch, 0.0, "%s sun points down" % m)
			assert_lt(p.fog.start, p.fog["end"], m + " fog range")
			assert_gt(p.glow.strength, 0.0)
			assert_true(p.tonemap.mode in ["filmic", "aces"], m)
			assert_gt(p.water.scroll, 0.0)
		var day := EnvPreset.get_preset(_cfg, m, false)
		var night_p := EnvPreset.get_preset(_cfg, m, true)
		if str(_cfg.maps[m].default_variant) != "night":   # the port is a night map: its plain preset is the night one
			assert_gt(day.sun.energy, night_p.sun.energy * 2.0, m + " night is a dim moon")
		assert_true(night_p.lamps, m + " night turns the street lamps on")


func test_low_quality_turns_glow_and_fog_tint_off() -> void:
	var p := EnvPreset.for_quality(EnvPreset.get_preset(_cfg, "coastal", false), _perf("low"))
	assert_false(p.glow_on)
	assert_eq(p.fog.color.s, 0.0, "untinted fog keeps only brightness")
	assert_eq(p.fog.height_density, 0.0)
	assert_false(p.shadows)


func test_medium_has_light_glow_tinted_fog_and_no_real_shadow() -> void:
	var base := EnvPreset.get_preset(_cfg, "mountain_pass", false)
	var p := EnvPreset.for_quality(base, _perf("medium"))
	assert_true(p.glow_on)
	assert_almost_eq(p.glow.strength, base.glow.strength * 0.6, 0.001)
	assert_eq(p.fog.color, base.fog.color, "fog keeps the map tint")
	assert_eq(p.fog.height_density, 0.0, "height fog is High only")
	assert_false(p.shadows)
	assert_false(p.grade_on)


func test_high_adds_shadow_height_fog_and_grade_but_not_at_night() -> void:
	var day := EnvPreset.for_quality(EnvPreset.get_preset(_cfg, "mountain_pass", false), _perf("high"))
	assert_true(day.shadows)
	assert_gt(day.fog.height_density, 0.0, "valley fog on Mountain Pass")
	assert_true(day.grade_on)
	var night := EnvPreset.for_quality(EnvPreset.get_preset(_cfg, "mountain_pass", true), _perf("high"))
	assert_false(night.shadows, "the moon casts no real shadow")


func test_world_env_builds_sky_fog_tonemap_and_sun() -> void:
	var p := EnvPreset.for_quality(EnvPreset.get_preset(_cfg, "city", false), _perf("high"))
	var w := WorldEnv.build(p)
	var env: Environment = w.env
	var sun: DirectionalLight3D = w.sun
	assert_eq(env.background_mode, Environment.BG_SKY)
	assert_true(env.sky.sky_material is ProceduralSkyMaterial)
	assert_eq((env.sky.sky_material as ProceduralSkyMaterial).sky_top_color, p.sky.top)
	assert_true(env.fog_enabled)
	assert_eq(env.fog_mode, Environment.FOG_MODE_DEPTH)
	assert_eq(env.fog_light_color, p.fog.color)
	assert_eq(env.fog_depth_begin, p.fog.start)
	assert_eq(env.tonemap_mode, Environment.TONE_MAPPER_FILMIC)
	assert_true(env.glow_enabled)
	assert_true(env.adjustment_enabled)
	assert_eq(sun.light_color, p.sun.color)
	assert_true(sun.shadow_enabled)
	assert_true(sun.is_in_group("sun"))
	sun.free()


func test_low_quality_world_env_has_glow_and_grade_off() -> void:
	var p := EnvPreset.for_quality(EnvPreset.get_preset(_cfg, "dirt_rally", false), _perf("low"))
	var w := WorldEnv.build(p)
	assert_false((w.env as Environment).glow_enabled)
	assert_false((w.env as Environment).adjustment_enabled)
	assert_false((w.sun as DirectionalLight3D).shadow_enabled)
	(w.sun as DirectionalLight3D).free()


func test_water_shader_compiles_and_takes_preset_colours() -> void:
	var sh := load("res://assets/shaders/water.gdshader") as Shader
	assert_not_null(sh)
	var names: Array = []
	for u in sh.get_shader_uniform_list():
		names.append(u.name)
	assert_true(names.has("shallow_color") and names.has("deep_color") and names.has("scroll_speed"), str(names))
	var mb := MapBuilder.new()
	mb._def = {"id": "coastal"}
	mb._track = Track.new()
	var mat := mb.water_material() as ShaderMaterial
	var p := EnvPreset.get_preset(_cfg, "coastal", false)
	assert_eq(mat.get_shader_parameter("shallow_color"), p.water.shallow)
	assert_eq(mat.get_shader_parameter("scroll_speed"), p.water.scroll)
	mb._track.free()


func test_every_quality_preset_has_the_new_flags() -> void:
	for q in ["low", "medium", "high"]:
		var perf := _perf(q)
		for k in ["glow_mult", "fog_tint", "height_fog", "grade", "blob_shadow", "skid_persist", "prop_density"]:
			assert_true(perf.has(k), "%s.%s" % [q, k])
	assert_eq(_perf("low").glow_mult, 0.0)
	assert_true(_perf("medium").blob_shadow and not _perf("medium").shadows, "Medium: blob shadows under cars only")


func test_grade_lut_is_identity_when_neutral_and_tints_when_asked() -> void:
	var neutral := {"brightness": 1.0, "contrast": 1.0, "saturation": 1.0, "tint": "#FFFFFF", "tint_amount": 0.0}
	for c in [Color(0.2, 0.5, 0.9), Color(1, 1, 1), Color(0, 0, 0)]:
		var out := GradeLut.grade_color(c, neutral)
		assert_almost_eq(out.r, c.r, 0.001)
		assert_almost_eq(out.g, c.g, 0.001)
	var grey := GradeLut.grade_color(Color(0.8, 0.2, 0.2), {"saturation": 0.0})
	assert_almost_eq(grey.r, grey.g, 0.001, "saturation 0 is grey")
	var warm := GradeLut.grade_color(Color(0.5, 0.5, 0.5), {"tint": "#FFC080", "tint_amount": 1.0})
	assert_gt(warm.r, warm.b, "a warm tint raises red over blue")
	var tex := GradeLut.texture("test_neutral", neutral)
	assert_eq(tex.get_width(), 16)
	assert_eq(tex.get_depth(), 16)


func test_high_quality_uses_the_lut_and_medium_does_not() -> void:
	var p := EnvPreset.get_preset(_cfg, "dirt_rally", false)
	var high := WorldEnv.build(EnvPreset.for_quality(p, _perf("high")))
	assert_true((high.env as Environment).adjustment_enabled)
	assert_true((high.env as Environment).adjustment_color_correction is Texture3D)
	(high.sun as DirectionalLight3D).free()
	var med := WorldEnv.build(EnvPreset.for_quality(p, _perf("medium")))
	assert_false((med.env as Environment).adjustment_enabled)
	(med.sun as DirectionalLight3D).free()


func test_heat_haze_only_on_dirt_rally_by_day_and_never_with_reduced_motion() -> void:
	assert_true(EnvPreset.get_preset(_cfg, "dirt_rally", false).haze)
	assert_false(EnvPreset.get_preset(_cfg, "dirt_rally", true).haze, "not at night")
	assert_false(EnvPreset.get_preset(_cfg, "coastal", false).haze)
	assert_true(HeatHaze.wanted(true, true, false))
	assert_false(HeatHaze.wanted(true, true, true), "Reduced motion")
	assert_false(HeatHaze.wanted(true, false, false), "Low quality")
	assert_false(_perf("low").haze)
	assert_true(_perf("medium").haze)
