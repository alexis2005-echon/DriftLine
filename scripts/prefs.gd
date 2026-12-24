extends Node
## Autoload "Prefs": reads/writes Profile.settings (SYS-02) and applies every setting live.
## Anything that depends on a setting listens to `changed(key)` or reads Prefs.get_s() when it is built.

signal changed(key: String)

var _base_autobrake := {}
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
	GameState.profile.settings = Settings.sanitize(s, cfg())
	apply_all()
	changed.emit(key)
	if save:
		GameState.save()


func quality() -> Dictionary:
	return Settings.quality(str(get_s("quality")), cfg())


func _on_profile_loaded() -> void:
	GameState.profile.settings = Settings.sanitize(GameState.profile.settings, cfg())
	_measuring = not GameState.profile.first_run_measured and DisplayServer.get_name() != "headless"
	_measure_t = 0.0
	_measure_frames = 0
	apply_all()


func _on_config_reloaded() -> void:
	_base_autobrake = Config.physics.get("autobrake", {}).duplicate()
	apply_config()


## Everything that is not Config: engine, theme, audio, haptics read their settings here.
func apply_all() -> void:
	var s := GameState.profile.settings
	Engine.max_fps = int(s.fps_cap)
	UiTheme.colorblind = bool(s.colorblind)
	UiTheme.colorblind_type = str(s.get("colorblind_type", "deuteranopia"))
	UiTheme.reduced_motion = bool(s.reduced_motion)
	UiTheme.text_scale = Settings.text_scale(int(s.text_size), cfg())
	UiTheme.get_theme().default_font_size = UiTheme.fs(32)
	apply_config()


## Settings that live in Config.physics (steering, quality caps, camera, auto-brake).
func apply_config() -> void:
	var s := GameState.profile.settings
	var p: Dictionary = Config.physics
	p.get_or_add("steering", {})["sensitivity"] = float(s.steer_sensitivity)
	var q := Settings.quality(str(s.quality), cfg())
	var perf: Dictionary = p.get_or_add("perf", {})
	for k in ["smoke_max", "skid_max", "flame_max", "spark_max", "dust_max", "gravel_max", "terrain_step", "tree_density"]:
		perf[k] = float(q[k]) if k == "tree_density" else int(q[k])
	perf["speed_lines"] = bool(q.speed_lines) and not bool(s.reduced_motion)
	perf["shadows"] = bool(q.shadows)
	perf["glow_mult"] = float(q.get("glow_mult", 1.0))   # ENV-01 / ENV-03 / ENV-02 quality flags
	perf["prop_density"] = float(q.get("prop_density", 1.0))
	perf["skid_persist_max"] = int(q.get("skid_persist_max", 0))
	for k in ["fog_tint", "height_fog", "grade", "blob_shadow", "skid_persist", "haze"]:
		perf[k] = bool(q.get(k, false))
	p.get_or_add("camera", {})["far"] = float(q.camera_far)
	if _base_autobrake.is_empty():
		_base_autobrake = p.get("autobrake", {}).duplicate()
	var ab: Dictionary = p.get_or_add("autobrake", {})
	var preset: Dictionary = cfg().autobrake[str(s.autobrake)]
	var cal := AutoBrake.calibrate(float(get_s("autobrake_assist")), float(_base_autobrake.get("k_b", 3.0)) * float(preset.k_b_mult),
		float(_base_autobrake.get("drift_allowance", 0.15)) + float(preset.allowance_add), cfg().assist)
	ab["k_b"] = cal.k_b
	ab["drift_allowance"] = cal.allowance


## First run: measure frame time for about 2 s, pick Low on slow devices.
func _process(dt: float) -> void:
	if not _measuring or get_tree().has_group("splash") or LoadPacer.active != null:   # UI-18, SYS-10: the splash and a build are not a fair frame-time sample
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
