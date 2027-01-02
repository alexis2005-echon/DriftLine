class_name Settings
extends RefCounted
## SYS-02 settings model. Pure: defaults, validation, presets. `cfg` = data/settings.json.
## The values live in Profile.settings (saved by the save system).

static func defaults(cfg: Dictionary) -> Dictionary:
	var d: Dictionary = cfg.defaults.duplicate()
	d["text_size"] = int(d.text_size)   # JSON numbers load as floats; these two are integers
	d["fps_cap"] = int(d.fps_cap)
	return d


## Fills missing keys with defaults, clamps ranges, drops unknown values, fixes wrong types.
static func sanitize(raw: Dictionary, cfg: Dictionary) -> Dictionary:
	var out := defaults(cfg)
	for k: String in out:
		if not raw.has(k):
			continue
		var d: Variant = out[k]
		var v: Variant = raw[k]
		if typeof(d) == TYPE_DICTIONARY:   # HUD layouts: ControlLayout checks what is inside when it uses them
			out[k] = v if typeof(v) == TYPE_DICTIONARY else d
		elif typeof(d) == TYPE_BOOL:
			out[k] = bool(v) if typeof(v) == TYPE_BOOL else d
		elif cfg.choices.has(k):
			var opts: Array = cfg.choices[k]
			if typeof(v) == TYPE_FLOAT or typeof(v) == TYPE_INT:
				out[k] = int(v) if opts.any(func(o: Variant) -> bool: return int(o) == int(v)) else d   # JSON numbers load as floats
			else:
				out[k] = v if opts.has(v) else d
		elif typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT:
			if cfg.ranges.has(k):
				var r: Array = cfg.ranges[k]
				out[k] = clampf(float(v), float(r[0]), float(r[1]))
				if k == "text_size":
					out[k] = int(out[k])
			else:
				out[k] = d
	if not raw.has("draw_distance"):
		out["draw_distance"] = default_draw_distance(str(out.get("quality", "medium")), cfg)
	if not raw.has("steer_defaults"):   # once: a wheel or tilt value still on the old default moves to the new one
		for old: Array in [["wheel_angle", 110.0], ["tilt_angle", 22.0], ["tilt_dead", 2.0]]:
			if raw.has(old[0]) and is_equal_approx(float(raw[old[0]]), old[1]):
				out[old[0]] = float(cfg.defaults[old[0]])
	return out


static func quality(name: String, cfg: Dictionary) -> Dictionary:
	return cfg.quality.get(name, cfg.quality.medium)


static func dof_available(quality_name: String) -> bool:
	return quality_name == "high"


static func effective_dof(s: Dictionary, cfg: Dictionary) -> String:
	var q := str(s.get("quality", cfg.defaults.get("quality", "medium")))
	if not dof_available(q):
		return "off"
	var v := str(s.get("fx_dof", "off"))
	var opts: Array = cfg.get("choices", {}).get("fx_dof", ["off", "low", "high"])
	return v if opts.has(v) else "off"


static func default_draw_distance(quality_name: String, cfg: Dictionary) -> String:
	return str(quality(quality_name, cfg).get("draw_distance", "normal"))


static func draw_distance_values(choice: String, cfg: Dictionary) -> Dictionary:
	var presets: Dictionary = cfg.get("draw_distance_presets", {})
	return presets.get(choice, presets.get("normal", {"camera_far": 390, "scenery_m": 350, "parked_m": 350, "traffic_m": 330}))


static func text_scale(step: int, cfg: Dictionary) -> float:
	var scales: Array = cfg.text_scales
	return float(scales[clampi(step, 0, scales.size() - 1)])


## Frame-time check for the first run: true = slow device, start on Low.
static func is_slow_device(avg_frame_ms: float, cfg: Dictionary) -> bool:
	return avg_frame_ms > float(cfg.auto_detect.slow_frame_ms)
