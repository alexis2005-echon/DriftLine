class_name Cutscenes
extends RefCounted
## GDM-28 which film belongs to what. Pure over data/cutscenes.json. A story film stands in for the cards of its `scenes`
## (data/story.json has the words, so a line is written once); a race intro belongs to a mode.

static var _cfg: Dictionary = {}


static func config() -> Dictionary:
	if _cfg.is_empty():
		_cfg = JsonData.load_file("res://data/cutscenes.json")
	return _cfg


static func film(id: String) -> Dictionary:
	for f: Dictionary in config().films:
		if f.id == id:
			return f
	return {}


## The film that shows a story scene, or {}.
static func of_scene(scene_id: String) -> Dictionary:
	for f: Dictionary in config().films:
		if (f.get("scenes", []) as Array).has(scene_id):
			return f
	return {}


## Scenes to show, as steps in order: {film, scenes} or {card}. A film takes the scenes it covers out of the list.
## films_on false: cards only.
static func steps(ids: Array, films_on: bool) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var done := {}
	for id: String in ids:
		if done.has(id):
			continue
		var f := of_scene(id) if films_on else {}
		if f.is_empty():
			out.append({"card": id})
			continue
		for s: String in f.scenes:
			done[s] = true
		out.append({"film": str(f.id), "scenes": f.scenes})
	return out


static func has_film(list: Array[Dictionary]) -> bool:
	return list.any(func(s: Dictionary) -> bool: return s.has("film"))


## The words of a film: the lines of its scenes one after the other, [[speaker, text], ...].
static func lines(f: Dictionary) -> Array:
	var out: Array = []
	for id: String in f.get("scenes", []):
		out.append_array(Story.scene(id))
	return out


## The film before a race of this mode, "" for none.
static func intro(mode_id: String, night: bool) -> String:
	if mode_id == "pursuit":
		return "race_pursuit"
	if mode_id == "circuit" or mode_id == "sprint":
		return "race_night" if night else "race_day"
	return ""


## How a named driver's car looks, in films and in the race: {color, kit}. {} = as it left the factory.
static func look(driver: String) -> Dictionary:
	return config().looks.get(driver.to_lower(), {})


## The kit of that look for a car, {} when it has none.
static func look_kit(driver: String, car_id: int) -> Dictionary:
	return Config.kits_by_id.get("%d_%s" % [car_id, str(look(driver).get("kit", ""))], {})


## The car a King drives in his own race.
static func king_car(no: int) -> int:
	var tier := str(Campaign.config().chapters[no - 1].tier)
	return PrRules.boss(tier, Config.roster, -1, Campaign.king_pick(tier)).id
