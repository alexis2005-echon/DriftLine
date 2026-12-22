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
	var m := _map(cfg, map_id)
	var variant := variant_for(cfg, map_id, night)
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


## How bright lamps, neon and garden lights burn: off by day, on at dusk, brighter at night.
static func lamp_glow(p: Dictionary) -> float:
	if p.is_empty() or not bool(p.get("lamps", false)):
		return 0.0
	return 1.6 if bool(p.get("night", false)) else 1.0


## How many building windows are lit (0 by day, 0.7 at dusk, 1 at night).
static func window_lit(p: Dictionary) -> float:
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
	r["grade_on"] = bool(perf.get("grade", false))
	r["shadows"] = bool(perf.get("shadows", false)) and not bool(r.night)
	return r
