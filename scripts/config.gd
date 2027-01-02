extends Node
## Autoload "Config". Loads data/*.json, then layers user://tuning.json (saved from the
## on-screen tuning panel) on top. reload() re-reads everything.

const TUNING_PATH := "user://tuning.json"

var physics: Dictionary = {}          # physics.json + "stat_mapping" (stat_mapping.json)
var surfaces: Dictionary = {}
var ai: Dictionary = {}
var modes: Dictionary = {}
var economy: Dictionary = {}
var parts: Dictionary = {}
var roulette: Dictionary = {}
var style: Dictionary = {}
var settings: Dictionary = {}
var tutorial: Dictionary = {}
var feedback: Dictionary = {}
signal reloaded
var quests: Dictionary = {}
var kits: Array = []              # data/kits.json: three whole-car kits per roster car, in level order
var kits_by_id := {}
var specials: Array[CarStats] = []   # GDM-10 special vehicles (ids 101+), not in the roster
var tiers: Dictionary = {}            # cars.json "tiers" (order, unlock_level, ...)
var roster: Array[CarStats] = []      # 69 cars, sorted by id
var car_models: Dictionary = {}       # data/car_models.json (body base + colour per car id)
var cockpits: Dictionary = {}         # data/cockpits.json (GDM-34: interior, driver side, dial_max, kit)
var engine_sounds: Dictionary = {}    # data/engine_sounds.json (profiles + per-car profile/tune)
var overrides: Dictionary = {}        # {"physics": {...}, "surfaces": {...}} partial, nested like the files

var ranked := false                   # SYS-08: a ranked race runs on the shipped physics; set before reload()

var _by_id := {}


func _ready() -> void:
	overrides = _read_tuning()
	reload()


func reload() -> void:
	physics = JsonData.load_physics()
	surfaces = JsonData.load_file("res://data/surfaces.json")
	ai = JsonData.load_file("res://data/ai.json")
	modes = JsonData.load_file("res://data/modes.json")
	economy = JsonData.load_file("res://data/economy.json")
	parts = JsonData.load_file("res://data/parts.json")
	roulette = JsonData.load_file("res://data/roulette.json")
	style = JsonData.load_file("res://data/style.json")
	settings = JsonData.load_file("res://data/settings.json")
	tutorial = JsonData.load_file("res://data/tutorial.json")
	feedback = JsonData.load_file("res://data/feedback.json")
	quests = JsonData.load_file("res://data/quests.json")
	kits = JsonData.load_file("res://data/kits.json").get("kits", [])
	kits_by_id.clear()
	for k: Dictionary in kits:
		kits_by_id[k.id] = k
	car_models = JsonData.load_file("res://data/car_models.json")
	cockpits = JsonData.load_file("res://data/cockpits.json").get("cars", {})
	engine_sounds = JsonData.load_file("res://data/engine_sounds.json")
	var db := CarDb.load_file("res://data/cars.json")
	tiers = db.tiers
	roster = db.roster
	_by_id.clear()
	for c in roster:
		_by_id[c.id] = c
	specials.clear()
	for e: Dictionary in JsonData.load_file("res://data/special_vehicles.json").get("vehicles", []):
		var sc := CarStats.from_entry(e)
		sc.special = true
		sc.key = str(e.get("key", ""))
		specials.append(sc)
		_by_id[sc.id] = sc
		car_models["cars"][str(sc.id)] = e.get("model", {})
	if not ranked:
		_merge(physics, overrides.get("physics", {}))
		_merge(surfaces, overrides.get("surfaces", {}))
	reloaded.emit()


func has_car(id: int) -> bool:
	return _by_id.has(id)


func car(id: int) -> CarStats:
	if not _by_id.has(id):
		push_error("Config: unknown car id %d" % id)
		return roster[0]
	return _by_id[id]


## GDM-34: cockpit layout for a car id. Missing ids fall back to left-hand saloon with dial_max from top speed.
func cockpit_for(id: int) -> Dictionary:
	var key := str(id)
	if cockpits.has(key):
		return cockpits[key]
	var top := float(car(id).top_speed_kmh) if has_car(id) else 200.0
	var dial_max := maxi(120, ceili(top * 1.04 / 60.0) * 60)
	return {"interior": "saloon", "side": "left", "dial_max": dial_max}


func tier_unlock_level(tier: String) -> int:
	return int(tiers.get("unlock_level", {}).get(tier, 1))


func track_data(id: String) -> Dictionary:
	if id.contains(":"):
		return TrackGen.track_data(id)   # "<map>:<route>" from the map pack
	return JsonData.load_file("res://data/tracks/%s.json" % id)


## Live edit from the tuning panel: file is "physics" or "surfaces"; path e.g. ["drift", "grip_drift"].
func set_value(file: String, path: Array, value: float) -> void:
	var live: Dictionary = physics if file == "physics" else surfaces
	_set_path(live, path, value)
	_set_path(overrides.get_or_add(file, {}), path, value)


func get_value(file: String, path: Array, default_value: float = 0.0) -> float:
	var node: Variant = physics if file == "physics" else surfaces
	for k in path:
		if typeof(node) != TYPE_DICTIONARY or not (node as Dictionary).has(k):
			return default_value
		node = (node as Dictionary)[k]
	return float(node)


## Writes the overrides to user://tuning.json and returns the file text (for on-screen display).
func save_tuning() -> String:
	var text := JSON.stringify(overrides, "  ")
	var f := FileAccess.open(TUNING_PATH, FileAccess.WRITE)
	if f:
		f.store_string(text)
	else:
		push_error("Config: cannot write %s" % TUNING_PATH)
	return text


func clear_tuning() -> void:
	overrides = {}
	if FileAccess.file_exists(TUNING_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TUNING_PATH))
	reload()


func tuning_path() -> String:
	return ProjectSettings.globalize_path(TUNING_PATH)


func _read_tuning() -> Dictionary:
	if not OS.is_debug_build() or not FileAccess.file_exists(TUNING_PATH):   # SYS-09: a release ignores it
		return {}
	return JsonData.load_file(TUNING_PATH)


static func _set_path(d: Dictionary, path: Array, value: Variant) -> void:
	var node := d
	for i in path.size() - 1:
		node = node.get_or_add(path[i], {})
	node[path[path.size() - 1]] = value


static func _merge(base: Dictionary, over: Dictionary) -> void:
	for k in over:
		if typeof(over[k]) == TYPE_DICTIONARY and typeof(base.get(k)) == TYPE_DICTIONARY:
			_merge(base[k], over[k])
		else:
			base[k] = over[k]


func special_by_key(key: String) -> CarStats:
	for s in specials:
		if s.key == key:
			return s
	return null
