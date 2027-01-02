class_name EnvPreset
extends RefCounted
## ENV-01: environment presets from data/environments.json. One preset per map and time of day (day, dusk, night).
## Pure logic: load, pick the variant, parse colours, and apply a quality preset (data/settings.json). The scene side
## lives in scripts/race/world_env.gd.

const VARIANTS: Array[String] = ["day", "dusk", "night"]


static func load_config() -> Dictionary:
	return JsonData.load_file("res://data/environments.json")


## Map id of a track id: "<map>:<route>" comes from the map pack, anything else (the flat test track) has none.
static func map_of_track(track_id: String) -> String:
	return track_id.get_slice(":", 0) if track_id.contains(":") else ""


## night events always use the night variant; otherwise the map's own default (City is a dusk map).
static func variant_for(cfg: Dictionary, map_id: String, night: bool) -> String:
	if night:
		return "night"
	var m: Dictionary = _map(cfg, map_id)
	var v := str(m.get("default_variant", "day"))
	return v if v in VARIANTS else "day"


static func _map(cfg: Dictionary, map_id: String) -> Dictionary:
	var maps: Dictionary = cfg.get("maps", {})
	if maps.has(map_id):
		return maps[map_id]
	return maps.get(str(cfg.get("fallback_map", "")), {})


static func _c(v: Variant) -> Color:
	return Color.html(str(v))


## Parsed preset (Colors, floats) for a map and time of day. Unknown maps use the fallback map.
static func get_preset(cfg: Dictionary, map_id: String, night: bool) -> Dictionary:
	return variant_preset(cfg, map_id, variant_for(cfg, map_id, night))


## Parsed preset of one variant ("day", "dusk", "night") of a map.
static func variant_preset(cfg: Dictionary, map_id: String, variant: String) -> Dictionary:
	var m := _map(cfg, map_id)
	var d: Dictionary = m.get(variant, {})
	if d.is_empty():
		return {}
	var g: Dictionary = m.get("grade", {})
	return {
		"map_id": map_id, "variant": variant, "night": variant == "night", "lamps": bool(d.get("lamps", false)), "haze": bool(d.get("haze", false)),
		"accent": _c(m.get("accent", "#FFFFFF")),
		"grade": {"brightness": float(g.get("brightness", 1.0)), "contrast": float(g.get("contrast", 1.0)), "saturation": float(g.get("saturation", 1.0)), "tint": str(g.get("tint", "#FFFFFF")), "tint_amount": float(g.get("tint_amount", 0.0))},
		"sky": {"top": _c(d.sky.top), "horizon": _c(d.sky.horizon), "ground": _c(d.sky.ground)},
		"fog": {"color": _c(d.fog.color), "start": float(d.fog.start), "end": float(d.fog["end"]), "height_density": float(d.fog.get("height_density", 0.0))},
		"sun": {"pitch": float(d.sun.pitch), "yaw": float(d.sun.yaw), "color": _c(d.sun.color), "energy": float(d.sun.energy)},
		"ambient": float(d.ambient),
		"tonemap": {"mode": str(d.tonemap.mode), "exposure": float(d.tonemap.exposure), "white": float(d.tonemap.white)},
		"glow": {"threshold": float(d.glow.threshold), "strength": float(d.glow.strength)},
		"water": {"shallow": _c(d.water.shallow), "deep": _c(d.water.deep), "scroll": float(d.water.scroll)},
	}


# --- ENV-10: day / night cycle -----------------------------------------------------------------

## The three presets of a map, parsed once, for sample() and sun_angles().
static func day_frames(cfg: Dictionary, map_id: String) -> Dictionary:
	return {"day": variant_preset(cfg, map_id, "day"), "dusk": variant_preset(cfg, map_id, "dusk"), "night": variant_preset(cfg, map_id, "night")}


## The preset of a map at a game hour: data/time.json keyframes, blended. Same keys as get_preset, plus "lamp" (lamp glow),
## "windows", "damp" (road sheen) and "w" (weights of day, dusk, night).
static func sample(cfg: Dictionary, map_id: String, hour: float, time_cfg: Dictionary = {}) -> Dictionary:
	var tc := time_cfg if not time_cfg.is_empty() else WorldClock.load_config()
	return blend(day_frames(cfg, map_id), tc, hour)


## Index of the keyframe at or before the hour, and how far it is towards the next one (x, y).
static func _span(keys: Array, hour: float) -> Vector2:
	var h := fposmod(hour, 24.0)
	var i := keys.size() - 1
	for k in keys.size():
		if float(keys[k].hour) <= h:
			i = k
	var from := float(keys[i].hour)
	var to := float(keys[(i + 1) % keys.size()].hour)
	var length := fposmod(to - from, 24.0)
	return Vector2(i, clampf(fposmod(h - from, 24.0) / length, 0.0, 1.0) if length > 0.0 else 0.0)


static func _yaw(frames: Dictionary, key: Dictionary) -> float:
	var yaw := float(frames[str(key.preset)].sun.yaw)
	return -yaw if bool(key.get("mirror_sun", false)) else yaw


## Sun (pitch, yaw) in degrees at an hour. Cheap enough for every frame: nothing is built.
static func sun_angles(frames: Dictionary, time_cfg: Dictionary, hour: float) -> Vector2:
	var keys: Array = time_cfg.keyframes
	var sp := _span(keys, hour)
	var a: Dictionary = keys[int(sp.x)]
	var b: Dictionary = keys[(int(sp.x) + 1) % keys.size()]
	return Vector2(lerpf(frames[str(a.preset)].sun.pitch, frames[str(b.preset)].sun.pitch, sp.y), lerpf(_yaw(frames, a), _yaw(frames, b), sp.y))


static func _mix(a: Variant, b: Variant, t: float) -> Variant:
	if a is Color:
		return (a as Color).lerp(b, t)
	if a is float or a is int:
		return lerpf(a, b, t)
	if a is Dictionary:
		var out := {}
		for k: String in a:
			out[k] = _mix(a[k], b[k], t)
		return out
	return a


static func blend(frames: Dictionary, time_cfg: Dictionary, hour: float) -> Dictionary:
	var keys: Array = time_cfg.keyframes
	var sp := _span(keys, hour)
	var ka := str(keys[int(sp.x)].preset)
	var kb := str(keys[(int(sp.x) + 1) % keys.size()].preset)
	var t := sp.y
	var a: Dictionary = frames[ka]
	var b: Dictionary = frames[kb]
	var out := {}
	for k: String in ["sky", "fog", "sun", "ambient", "glow", "water"]:
		out[k] = _mix(a[k], b[k], t)
	var sun := sun_angles(frames, time_cfg, hour)
	out.sun.pitch = sun.x
	out.sun.yaw = sun.y
	out["tonemap"] = _mix(a.tonemap, b.tonemap, t)
	for k: String in ["map_id", "accent", "grade"]:
		out[k] = a[k]
	var w := Vector3.ZERO
	var lamp := 0.0
	var windows := 0.0
	var haze := 0.0
	for pair: Array in [[ka, a, 1.0 - t], [kb, b, t]]:
		var part: float = pair[2]
		w += Vector3(1, 0, 0) * part if pair[0] == "day" else (Vector3(0, 1, 0) * part if pair[0] == "dusk" else Vector3(0, 0, 1) * part)
		lamp += lamp_glow(pair[1]) * part
		windows += window_lit(pair[1]) * part
		haze += part if bool(pair[1].haze) else 0.0
	out["w"] = w
	out["lamp"] = lamp
	out["windows"] = windows
	out["damp"] = w.z * float(time_cfg.damp_night)
	var lift: Dictionary = time_cfg.ground_lift
	out["ground_lift"] = w.y * float(lift.dusk) + w.z * float(lift.night)
	out["moon"] = Color(str(lift.color))
	out["haze"] = haze > 0.5
	out["night"] = w.z >= 0.5
	out["lamps"] = lamp > 0.0
	out["variant"] = "night" if w.z >= 0.5 else ("dusk" if w.y >= w.x else "day")
	out["shadow_opacity"] = 1.0 - smoothstep(0.0, float(time_cfg.shadow_fade_end), w.z)
	return out


## How bright lamps, neon and garden lights burn: off by day, on at dusk, brighter at night.
static func lamp_glow(p: Dictionary) -> float:
	if p.has("lamp"):
		return float(p.lamp)
	if p.is_empty() or not bool(p.get("lamps", false)):
		return 0.0
	return 1.6 if bool(p.get("night", false)) else 1.0


## How many building windows are lit (0 by day, 0.7 at dusk, 1 at night).
static func window_lit(p: Dictionary) -> float:
	if p.has("windows"):
		return float(p.windows)
	if p.is_empty() or not bool(p.get("lamps", false)):
		return 0.0
	return 1.0 if bool(p.get("night", false)) else 0.7


## Applies the quality preset (Config.physics.perf, from data/settings.json): glow strength scale, fog tint,
## height fog, colour grade and sun shadows. Returns a copy with "shadows" and "grade_on" added.
static func for_quality(p: Dictionary, perf: Dictionary) -> Dictionary:
	var r := p.duplicate(true)
	if r.is_empty():
		return r
	r.glow.strength = float(r.glow.strength) * float(perf.get("glow_mult", 1.0))
	r["glow_on"] = float(r.glow.strength) > 0.0
	if not bool(perf.get("fog_tint", true)):
		var fc: Color = r.fog.color
		r.fog.color = Color.from_hsv(0.0, 0.0, fc.v)   # same brightness, no map tint
	if not bool(perf.get("height_fog", true)):
		r.fog.height_density = 0.0
	var scenery := float(perf.get("scenery_m", 0.0))   # the fog ends where the scenery does
	if scenery > 0.0 and float(r.fog["end"]) > scenery:
		r.fog["end"] = scenery
		r.fog.start = minf(float(r.fog.start), scenery * 0.6)
	r["shadow_m"] = float(perf.get("shadow_m", 60.0))
	r["grade_on"] = bool(perf.get("grade", false))
	r["grade_style"] = str(perf.get("fx_color_grade", "off")) if r["grade_on"] else "off"
	r["exp_fog"] = bool(perf.get("fx_exp_fog", false))
	r["fx_bloom"] = bool(perf.get("fx_bloom", false))
	r["fx_anime"] = bool(perf.get("fx_anime", false))
	r["shadow_opacity"] = float(r.get("shadow_opacity", 0.0 if bool(r.night) else 1.0))
	r["shadows"] = bool(perf.get("shadows", false)) and r.shadow_opacity > 0.01
	return r
