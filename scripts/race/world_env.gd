class_name WorldEnv
extends RefCounted
## ENV-01: turns a parsed EnvPreset (after quality) into engine objects: a procedural sky, depth fog, tonemap, glow
## and colour grade on an Environment, and the sun / moon DirectionalLight3D. Works without a scene tree.


## Fills env and sun from the preset. Safe to call again on live settings changes.
static func apply(p: Dictionary, env: Environment, sun: DirectionalLight3D) -> void:
	var sky := Sky.new()
	sky.sky_material = ProceduralSkyMaterial.new()
	sky.radiance_size = Sky.RADIANCE_SIZE_128   # cleaner sky reflections on glossy paint at night while still lightweight
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	# tonemap
	env.tonemap_mode = Environment.TONE_MAPPER_ACES if str(p.tonemap.mode) == "aces" else Environment.TONE_MAPPER_FILMIC
	# depth fog (+ height fog on High), tinted by the map
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_height = 12.0
	# glow: headlights, brake lights and the boost flame pass the threshold
	env.glow_intensity = 0.8
	env.glow_bloom = 0.0
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	# sun by day, dim moon by night (update also applies fog mode and colour grading LUT)
	update(p, env, sun)
	sun.rotation_degrees = Vector3(p.sun.pitch, p.sun.yaw, 0.0)
	sun.directional_shadow_max_distance = float(p.get("shadow_m", 60.0))
	if not sun.is_in_group("sun"):
		sun.add_to_group("sun")


## Pure calculation of exponential fog parameters from a blended preset (High-only optional effect).
## Blends smoothly with weather fog/rain so visibility is never worse than the default depth fog.
static func exp_fog_params(p: Dictionary) -> Dictionary:
	var base_density := float(p.fog.get("density", Weather.CLEAR_DENSITY))
	var fog_end := maxf(float(p.fog["end"]), 45.0)
	var weather_amt := clampf((base_density - Weather.CLEAR_DENSITY) / maxf(1.0 - Weather.CLEAR_DENSITY, 0.01), 0.0, 1.0)
	var night := bool(p.get("night", false))
	var k := lerpf(0.85, 1.45, weather_amt)
	var density := clampf(k / fog_end, 0.0012, 0.016)
	var sky_affect := lerpf(0.25, float(p.fog.get("sky", 0.6)), weather_amt)
	var aerial := lerpf(0.30, 0.15, weather_amt)
	var scatter := (0.0 if night else 0.16) * (1.0 - weather_amt)
	return {"density": density, "sky": sky_affect, "aerial": aerial, "scatter": scatter}


## ENV-10: the values that change with the time of day, written into the objects apply() made. The sun's direction is set
## by the caller (every frame in a race).
static func update(p: Dictionary, env: Environment, sun: DirectionalLight3D) -> void:
	var sm := env.sky.sky_material as ProceduralSkyMaterial
	var sky_cfg: Dictionary = p.sky
	sm.sky_top_color = sky_cfg.top
	sm.sky_horizon_color = sky_cfg.horizon
	sm.ground_horizon_color = sky_cfg.horizon.lerp(sky_cfg.ground, 0.35)
	sm.ground_bottom_color = sky_cfg.ground
	env.ambient_light_energy = p.ambient
	env.tonemap_exposure = p.tonemap.exposure
	env.tonemap_white = p.tonemap.white
	env.fog_light_color = p.fog.color
	env.fog_height_density = p.fog.height_density
	if bool(p.get("exp_fog", false)):
		var ef := exp_fog_params(p)
		env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
		env.fog_density = float(ef.density)
		env.fog_sky_affect = float(ef.sky)
		env.fog_aerial_perspective = float(ef.aerial)
		env.fog_sun_scatter = float(ef.scatter)
	else:
		env.fog_mode = Environment.FOG_MODE_DEPTH
		env.fog_density = float(p.fog.get("density", Weather.CLEAR_DENSITY))   # GDM-25: 1 in rain and fog
		env.fog_sky_affect = float(p.fog.get("sky", 0.35))
		env.fog_depth_begin = p.fog.start
		env.fog_depth_end = p.fog["end"]
		env.fog_aerial_perspective = 0.0
		env.fog_sun_scatter = 0.0
	env.adjustment_enabled = bool(p.get("grade_on", false))
	if env.adjustment_enabled:
		env.adjustment_brightness = 1.0
		env.adjustment_contrast = 1.0
		env.adjustment_saturation = 1.0
		env.adjustment_color_correction = GradeLut.texture(str(p.map_id), p.grade, str(p.get("grade_style", "off")))
	var bloom_on := bool(p.get("fx_bloom", false))
	var anime_on := bool(p.get("fx_anime", false))
	if bloom_on:
		var bp := VisualFxManager.bloom_params(true, anime_on)
		env.glow_enabled = true
		env.glow_hdr_threshold = float(bp.threshold)
		env.glow_intensity = float(bp.intensity)
		env.glow_bloom = float(bp.bloom)
		env.glow_strength = maxf(float(p.glow.strength), 0.85) * (0.72 if anime_on else 1.0)
	else:
		env.glow_enabled = bool(p.get("glow_on", true))
		env.glow_hdr_threshold = p.glow.threshold
		env.glow_intensity = 0.8
		env.glow_bloom = 0.0
		env.glow_strength = p.glow.strength
	sun.light_color = p.sun.color
	sun.light_energy = p.sun.energy
	sun.shadow_enabled = bool(p.get("shadows", false))
	sun.shadow_opacity = float(p.get("shadow_opacity", 1.0))


static func build(p: Dictionary) -> Dictionary:
	var env := Environment.new()
	var sun := DirectionalLight3D.new()
	apply(p, env, sun)
	return {"env": env, "sun": sun}
