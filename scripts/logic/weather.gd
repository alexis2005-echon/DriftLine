class_name Weather
extends RefCounted
## GDM-25: automatic weather of an event. Pure. The weather of a route is rolled once and kept in profile.weather until
## that route is finished, so a restart, leaving, or closing the game never changes it. Numbers: data/weather.json.

const KINDS: Array[String] = ["clear", "rain", "fog", "storm", "morning_fog"]   # what is rolled; Season.weather_kind() turns rain into snow
const CLEAR_DENSITY := 0.01   # Godot's default: today's barely visible haze


static func load_config() -> Dictionary:
	return JsonData.load_file("res://data/weather.json")


static func kind(cfg: Dictionary, id: String) -> Dictionary:
	return cfg.kinds.get(id, cfg.kinds.clear)


## Chance of each kind for a map at an hour of the game clock.
static func chances(cfg: Dictionary, map_id: String, hour: float, season: String = "") -> Dictionary:
	var c: Dictionary = Season.of(season, map_id).get("weather", cfg.chance)
	var fog := float(c.fog) * float(cfg.get("fog_map_mult", {}).get(map_id, 1.0))
	if hour >= float(cfg.dawn_from) and hour < float(cfg.dawn_to):
		fog *= float(cfg.fog_dawn_mult)
	return {"rain": float(c.rain), "fog": fog, "storm": float(c.storm)}


## roll: 0..1.
static func pick(cfg: Dictionary, map_id: String, hour: float, roll: float, season: String = "") -> String:
	var own: Dictionary = cfg.get("map_variant", {}).get(map_id, {})   # a map's own weather takes its share first
	if not own.is_empty():
		var share := float(own.chance)
		if roll < share:
			return str(own.id)
		roll = (roll - share) / (1.0 - share)
	var c := chances(cfg, map_id, hour, season)
	for id: String in ["storm", "rain", "fog"]:
		roll -= float(c[id])
		if roll < 0.0:
			return id
	return "clear"


## The weather waiting on a route ("map:route"); rolled into the profile the first time it is asked for. Save after it.
static func for_route(p: Profile, spec: String, cfg: Dictionary, rng: RandomNumberGenerator) -> String:
	var have := str(p.weather.get(spec, ""))
	if have in KINDS:
		return have
	p.weather[spec] = pick(cfg, spec.get_slice(":", 0), p.clock_hour, rng.randf(), Season.for_event(p, spec))
	return p.weather[spec]


## The route was finished: the next visit rolls again.
static func used(p: Profile, spec: String) -> void:
	p.weather.erase(spec)


## Share added to the place and drift pay. Only the first bonus_places earn it.
static func bonus(cfg: Dictionary, id: String, place: int = 1) -> float:
	return float(kind(cfg, id).get("bonus", 0.0)) if place >= 1 and place <= int(cfg.get("bonus_places", 3)) else 0.0


## Grip multiplier on a surface: the weather's, but the total never falls under grip_floor.
static func grip(cfg: Dictionary, id: String, mu: float) -> float:
	var g := float(kind(cfg, id).grip)
	return g if g >= 1.0 else maxf(g, float(cfg.grip_floor) / maxf(mu, 0.01))


## How far the road can be seen (m). clear_end: the map's fog end at this hour. dark 0..1: headlights off at night.
## A kind with its own end_m sees that far whatever the map, further where the fog is thin (thin 0..1).
static func view_m(cfg: Dictionary, id: String, clear_end: float, dark: float = 0.0, thin: float = 0.0) -> float:
	var k := kind(cfg, id)
	var end := lerpf(float(k.end_m), float(k.end_high_m), thin) if k.has("end_m") else clear_end * float(k.view)
	return lerpf(end, minf(end, float(cfg.dark_view_m)), dark)


## Puts the weather and the dark view over a blended preset (EnvPreset.blend). Clear with the lights on changes nothing.
static func over(p: Dictionary, cfg: Dictionary, id: String, dark: float = 0.0, thin: float = 0.0) -> Dictionary:
	var k := kind(cfg, id)
	if id == "clear" and dark <= 0.0:
		return p
	var r := p.duplicate(true)
	var end := float(p.fog["end"])
	var amount := 1.0 if id != "clear" else dark
	var start := float(p.fog.start) if id == "clear" else float(k.near_m)
	r.fog.start = lerpf(start, minf(start, float(cfg.dark_near_m)), dark)
	r.fog["end"] = view_m(cfg, id, end, dark, thin)
	r.fog["density"] = lerpf(CLEAR_DENSITY, 1.0, amount)
	if id == "clear":
		r.fog["sky"] = 0.35
		return r
	var night := clampf(float((p.get("w", Vector3.ZERO) as Vector3).z), 0.0, 1.0)
	var grey := Color.html(str(cfg.sky_day)).lerp(Color.html(str(cfg.sky_night)), night)
	var a := float(k.grey)
	r.sky.horizon = (p.sky.horizon as Color).lerp(grey, a)
	r.sky.top = (p.sky.top as Color).lerp(grey.darkened(0.0 if float(k.view) < 0.4 else 0.22), a)
	r.fog.color = r.sky.horizon
	r.fog["sky"] = 1.0 if float(k.view) < 0.4 else 0.6
	r.sun.energy = float(p.sun.energy) * float(k.sun)
	r["shadow_opacity"] = float(p.get("shadow_opacity", 1.0)) * float(k.sun)
	r["damp"] = maxf(float(p.get("damp", 0.0)), float(k.wet))
	r["wet"] = float(k.wet)
	r["haze"] = false   # no heat haze in the rain
	return r
