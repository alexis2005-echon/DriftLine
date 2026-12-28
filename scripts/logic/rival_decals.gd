class_name RivalDecals
extends RefCounted
## The decals of the AI racers (data/rival_decals.json): a fixed set per King and story rival, one of eight light sets
## for every other racer. Looks only. Police and traffic get none (nobody asks for them).

static var _cfg: Dictionary = {}


static func config() -> Dictionary:
	if _cfg.is_empty():
		_cfg = JsonData.load_file("res://data/rival_decals.json")
	return _cfg


## The set of the driver called `driver` in the car `car_id` with that paint: always the same for the same racer.
static func set_for(driver: String, car_id: int, paint: Color) -> Array:
	var who := driver.get_slice(" ", 0).to_lower()
	var cfg := config()
	var set_: Array
	if cfg.kings.has(who):
		set_ = cfg.kings[who]
	elif cfg.rivals.has(who):
		set_ = cfg.rivals[who]
	else:
		var shared: Array = cfg.shared
		set_ = shared[(driver.hash() if driver != "" else car_id) % shared.size()]
	return readable(DecalSet.for_car(car_id, DecalSet.clean(set_)).set, paint)


## No black on dark paint, no white on light paint.
static func readable(set_: Array, paint: Color) -> Array:
	var light := paint.get_luminance()
	var out := set_.duplicate(true)
	for d: Dictionary in out:
		if d.colour == "black" and light < 0.22:
			d.colour = "white"
		elif d.colour == "white" and light > 0.6:
			d.colour = "black"
	return out


## The paint a car wears when nothing else is asked for.
static func stock_paint(car_id: int) -> Color:
	return Color.html(str(Config.car_models.get("cars", {}).get(str(car_id), {}).get("color", "#888888")))
