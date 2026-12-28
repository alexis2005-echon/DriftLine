class_name JsonData
extends RefCounted
## JSON loading + small typed getters. Pure, no autoload dependency.

static func load_file(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		push_error("JsonData: missing file %s" % path)
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("JsonData: invalid JSON in %s" % path)
		return {}
	return parsed


static func f(d: Dictionary, key: String, default_value: float = 0.0) -> float:
	return float(d.get(key, default_value))


## physics.json with data/stat_mapping.json merged in under "stat_mapping" (what Config.physics holds).
static func load_physics() -> Dictionary:
	var p := load_file("res://data/physics.json")
	p["stat_mapping"] = load_file("res://data/stat_mapping.json")
	p["walls"] = load_file("res://data/walls.json")
	p["tyres"] = load_file("res://data/tyres.json")
	return p
