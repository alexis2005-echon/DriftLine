class_name Makers
extends RefCounted
## The six invented car makers (data/makers.json). Looks and names only.

static var _by_id: Dictionary = {}
static var _of_car: Dictionary = {}   # car or special vehicle id -> maker id


static func by_id(id: String) -> Dictionary:
	if _by_id.is_empty():
		for m: Dictionary in JsonData.load_file("res://data/makers.json").makers:
			_by_id[str(m.id)] = m
	return _by_id.get(id, {})


static func name_of(id: String) -> String:
	return str(by_id(id).get("name", ""))


static func ids() -> Array:
	by_id("")
	return _by_id.keys()


## The maker id of a roster car or special vehicle, "" for an unknown id.
static func of_car(car_id: int) -> String:
	if _of_car.is_empty():
		for c: CarStats in CarDb.load_file("res://data/cars.json").roster:
			_of_car[c.id] = c.maker
		for e: Dictionary in JsonData.load_file("res://data/special_vehicles.json").vehicles:
			_of_car[int(e.id)] = str(e.get("maker", ""))
	return str(_of_car.get(car_id, ""))


## The maker's logo, cut from the atlas, for the UI.
static func logo(id: String) -> Texture2D:
	var m := by_id(id)
	if m.is_empty():
		return null
	var t := AtlasTexture.new()
	t.atlas = load("res://assets/decals/atlas.png")
	var r: Array = m.rect
	t.region = Rect2(float(r[0]), float(r[1]), float(r[2]), float(r[3]))
	return t
