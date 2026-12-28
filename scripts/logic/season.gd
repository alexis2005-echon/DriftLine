class_name Season
extends RefCounted
## ENV-16: the four seasons. Pure. They turn by themselves with the time spent racing; the season of an event is fixed the
## first time the event is seen and kept in profile.held_season until it is finished, like the weather. "" means no season:
## the maps as they were built, for everything that is measured (time trials, quests, bots). Numbers: data/seasons.json.

static var _cfg: Dictionary = {}


static func config() -> Dictionary:
	if _cfg.is_empty():
		_cfg = JsonData.load_file("res://data/seasons.json")
	return _cfg


## The season after this many game days of racing.
static func at_day(day: float) -> String:
	var c: Array = config().cycle
	return str(c[posmod(c.find(config().start) + floori(day / float(config().days)), c.size())])


static func is_season(id: String) -> bool:
	return config().seasons.has(id)


## The season waiting on an event. key: "map:route" or a story event's id. Save after a new one.
static func for_event(p: Profile, key: String) -> String:
	var story: Dictionary = config().story
	if story.has(key):
		return str(story[key])
	if not is_season(str(p.held_season.get(key, ""))):
		p.held_season[key] = at_day(p.season_day)
	return p.held_season[key]


static func used(p: Profile, key: String) -> void:
	p.held_season.erase(key)


## Everything about a season on a map: the season's entry with the map's own "road", "look" and "note" in place of it.
static func of(id: String, map_id: String) -> Dictionary:
	if not is_season(id):
		return {"name": "", "note": "", "road": {"grip": 1.0, "patches": [], "piles": 1.0}, "look": {}}
	var out: Dictionary = (config().seasons[id] as Dictionary).duplicate()
	out.merge(config().maps.get(map_id, {}).get(id, {}), true)
	return out


## The weather a rolled kind becomes: rain falls as snow where the ground is white.
static func weather_kind(id: String, season: String, map_id: String) -> String:
	if float(of(season, map_id).look.get("snow", 0.0)) <= 0.0:
		return id
	return {"rain": "snow", "storm": "blizzard"}.get(id, id)


## The season's light over a blended preset (EnvPreset.blend). Summer and "" change nothing.
static func over(p: Dictionary, look: Dictionary) -> Dictionary:
	if not look.has("sky"):
		return p
	var r := p.duplicate(true)
	var w: Vector3 = p.get("w", Vector3(1, 0, 0))
	var light := 1.0 - w.z * 0.85   # at night the seasons look nearly alike
	var sky := Color.html(str(look.sky[0]))
	var a := float(look.sky[1]) * light
	r.sky.horizon = (p.sky.horizon as Color).lerp(sky, a)
	r.sky.top = (p.sky.top as Color).lerp(sky, a * 0.6)
	r.fog.color = (p.fog.color as Color).lerp(sky, a)
	r.fog["end"] = float(p.fog["end"]) * float(look.get("fog", 1.0))
	r.sun.color = (p.sun.color as Color).lerp(Color.html(str(look.sun[0])), 0.5 * light)
	r.sun.energy = float(p.sun.energy) * lerpf(1.0, float(look.sun[1]), light)
	r["damp"] = maxf(float(p.get("damp", 0.0)), float(look.get("damp", 0.0)))
	return r


## A ground colour in this season: the green parts take its colour, snow covers what is not steep. slope_n: normal.y.
static func ground(c: Color, look: Dictionary, slope_n: float = 1.0) -> Color:
	if not look.has("ground"):
		return c
	var to := Color.html(str(look.ground[0]))
	var share := float(look.ground[1])
	if float(look.get("snow", 0.0)) > 0.0:
		return c.lerp(to, share * smoothstep(0.62, 0.86, slope_n))
	var green := clampf((c.g - maxf(c.r, c.b)) * 8.0, 0.0, 1.0)
	return c.lerp(to, share * green)
