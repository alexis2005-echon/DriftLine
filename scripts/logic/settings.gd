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
		if typeof(d) == TYPE_BOOL:
			out[k] = bool(v) if typeof(v) == TYPE_BOOL else d
		elif cfg.choices.has(k):
			var opts: Array = cfg.choices[k]
			if typeof(v) == TYPE_FLOAT or typeof(v) == TYPE_INT:
				out[k] = int(v) if opts.has(int(v)) else d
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
	return out


static func quality(name: String, cfg: Dictionary) -> Dictionary:
	return cfg.quality.get(name, cfg.quality.medium)


static func text_scale(step: int, cfg: Dictionary) -> float:
	var scales: Array = cfg.text_scales
	return float(scales[clampi(step, 0, scales.size() - 1)])


## Frame-time check for the first run: true = slow device, start on Low.
static func is_slow_device(avg_frame_ms: float, cfg: Dictionary) -> bool:
	return avg_frame_ms > float(cfg.auto_detect.slow_frame_ms)
