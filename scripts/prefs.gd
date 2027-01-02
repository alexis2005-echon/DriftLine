extends Node
## Autoload "Prefs": reads/writes Profile.settings (SYS-02) and applies every setting live.
## Anything that depends on a setting listens to `changed(key)` or reads Prefs.get_s() when it is built.

signal changed(key: String)

var _measure_t := 0.0
var _measure_frames := 0
var _measuring := false


func _ready() -> void:
	Config.reloaded.connect(_on_config_reloaded)
	GameState.loaded.connect(_on_profile_loaded)
	_on_profile_loaded()


func cfg() -> Dictionary:
	return Config.settings


func get_s(key: String) -> Variant:
	return GameState.profile.settings.get(key, cfg().defaults.get(key))


## save = false applies without writing the save file (a slider being dragged; the caller saves when the drag ends).
func set_s(key: String, value: Variant, save: bool = true) -> void:
	var s := GameState.profile.settings
	s[key] = value
	if key == "quality":
		s["draw_distance"] = Settings.default_draw_distance(str(value), cfg())
	GameState.profile.settings = Settings.sanitize(s, cfg())
	apply_all()
	changed.emit(key)
	if save:
		GameState.save()


func quality() -> Dictionary:
	return Settings.quality(str(get_s("quality")), cfg())


func _on_profile_loaded() -> void:
	GameState.profile.settings = Settings.sanitize(GameState.profile.settings, cfg())
	_reset_old_layouts(GameState.profile.settings)
	_measuring = not GameState.profile.first_run_measured and DisplayServer.get_name() != "headless"
	_measure_t = 0.0
	_measure_frames = 0
	apply_all()


## The race buttons have new default places (layouts_v 3: a brake on each side): a layout saved before them is dropped once, and the menu says
## so once.
static func _reset_old_layouts(s: Dictionary) -> void:
	if int(s.get("layouts_v", 0)) >= 3:
		return
	if not (s.get("layouts", {}) as Dictionary).is_empty():
		s["layouts"] = {}
		s["layouts_notice"] = true
	s["layouts_v"] = 3


func _on_config_reloaded() -> void:
	apply_config()


## Everything that is not Config: engine, theme, audio, haptics read their settings here.
func apply_all() -> void:
	var s := GameState.profile.settings
	Engine.max_fps = int(s.fps_cap)
	UiTheme.colorblind = bool(s.colorblind)
	UiTheme.colorblind_type = str(s.get("colorblind_type", "deuteranopia"))
	UiTheme.reduced_motion = bool(s.reduced_motion)
	UiTheme.solid_plates = bool(s.hc_plates)
	UiTheme.text_scale = Settings.text_scale(int(s.text_size), cfg())
	UiTheme.get_theme().default_font_size = UiTheme.fs(32)
	apply_config()


## Settings that live in Config.physics (quality caps, camera).
func apply_config() -> void:
	var s := GameState.profile.settings
	var p: Dictionary = Config.physics
	var q := Settings.quality(str(s.quality), cfg())
	var perf: Dictionary = p.get_or_add("perf", {})
	for k in ["smoke_max", "skid_max", "flame_max", "spark_max", "dust_max", "gravel_max", "terrain_step", "tree_density"]:
		perf[k] = float(q[k]) if k == "tree_density" else int(q[k])
	perf["speed_lines"] = bool(q.speed_lines) and not bool(s.reduced_motion)
	perf["shadows"] = bool(q.shadows)
	perf["opponent_detail_m"] = float(q.get("opponent_detail_m", 60.0))
	perf["grass_density"] = float(q.get("grass_density", 1.0))
	for k in ["scenery_m", "container_detail_m", "parked_m", "shadow_m", "render_scale"]:
		perf[k] = float(q[k])
	for k in ["smoke_total", "rival_lamps", "max_draw_calls", "max_tris"]:
		perf[k] = int(q[k])
	for k in ["mirror_hz", "mirror_far_m", "mirror_scale"]:
		perf[k] = float(q[k])
	perf["chopper_beam"] = bool(q.chopper_beam)
	var samples := int(q.get("msaa", 0)) if bool(s.antialiasing) else 0
	if is_inside_tree():
		get_viewport().msaa_3d = {2: Viewport.MSAA_2X, 4: Viewport.MSAA_4X}.get(samples, Viewport.MSAA_DISABLED)   # step-down never touches it
		get_viewport().scaling_3d_scale = float(q.render_scale)   # 3D only: the HUD stays at full resolution
	Engine.max_physics_steps_per_frame = int(cfg().get("max_physics_steps", 8))   # one late frame must not cause the next
	perf["glow_mult"] = float(q.get("glow_mult", 1.0))   # ENV-01 / ENV-03 / ENV-02 quality flags
	perf["prop_density"] = float(q.get("prop_density", 1.0))
	perf["skid_persist_max"] = int(q.get("skid_persist_max", 0))
	for k in ["fog_tint", "height_fog", "grade", "blob_shadow", "skid_persist", "haze"]:
		perf[k] = bool(q.get(k, false))
	var high := str(s.quality) == "high"
	perf["fx_motion_blur"] = high and bool(s.get("fx_motion_blur", false)) and not bool(s.reduced_motion)
	perf["fx_color_grade"] = str(s.get("fx_color_grade", "off")) if high else "off"
	perf["fx_exp_fog"] = high and bool(s.get("fx_exp_fog", false))
	perf["fx_instancing"] = bool(s.get("fx_instancing", false))
	perf["fx_pbr"] = bool(s.get("fx_pbr", false))
	perf["fx_bloom"] = bool(s.get("fx_bloom", false))
	perf["fx_volumetric"] = high and bool(s.get("fx_volumetric", false))
	perf["fx_anime"] = high and bool(s.get("fx_anime", false))
	perf["fx_dof"] = Settings.effective_dof(s, cfg())
	var dd_choice := str(s.get("draw_distance", Settings.default_draw_distance(str(s.quality), cfg())))
	var dd := Settings.draw_distance_values(dd_choice, cfg())
	perf["scenery_m"] = float(dd.get("scenery_m", q.scenery_m))
	perf["parked_m"] = float(dd.get("parked_m", q.parked_m))
	perf["traffic_m"] = float(dd.get("traffic_m", float(dd.get("scenery_m", q.scenery_m)) * 0.95))
	p.get_or_add("camera", {})["far"] = float(dd.get("camera_far", q.camera_far))


## First run: measure frame time for about 2 s, pick Low on slow devices.
func _process(dt: float) -> void:
	if not _measuring or get_tree().has_group("splash") or get_tree().has_group("cutscene") or LoadPacer.active != null:   # UI-18, SYS-10: the splash and a build are not a fair frame-time sample
		return
	_measure_frames += 1
	var ad: Dictionary = cfg().auto_detect
	if _measure_frames <= int(ad.warmup_frames):
		return
	_measure_t += dt
	if _measure_t >= float(ad.measure_s):
		_measuring = false
		var n := _measure_frames - int(ad.warmup_frames)
		var avg_ms := _measure_t / maxf(n, 1) * 1000.0
		GameState.profile.first_run_measured = true
		if Settings.is_slow_device(avg_ms, cfg()):
			set_s("quality", "low")
			print("Prefs: slow device (%.1f ms/frame), quality set to Low" % avg_ms)
		else:
			GameState.save()
