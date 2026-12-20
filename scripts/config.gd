extends Node
## Autoload "Config". Loads data/*.json. Call reload() to pick up edits.

var physics: Dictionary = {}
var surfaces: Dictionary = {}
var cars: Dictionary = {}


func _ready() -> void:
	reload()


func reload() -> void:
	physics = JsonData.load_file("res://data/physics.json")
	surfaces = JsonData.load_file("res://data/surfaces.json")
	cars = JsonData.load_file("res://data/cars.json")


func car(id: String) -> Dictionary:
	for c: Dictionary in cars.get("cars", []):
		if c.get("id", "") == id:
			return c
	push_error("Config: unknown car '%s'" % id)
	return {}


func track_data(id: String) -> Dictionary:
	return JsonData.load_file("res://data/tracks/%s.json" % id)
