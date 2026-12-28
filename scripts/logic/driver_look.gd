class_name DriverLook
extends RefCounted
## UI-24: what the player's driver looks like: {slot or colour key: index}. Pure. Choices: data/driver.json.

const CAP := 1
const BEANIE := 2
const HELMET := 3
const SUIT := 3

static var _cfg: Dictionary = {}


static func config() -> Dictionary:
	if _cfg.is_empty():
		_cfg = JsonData.load_file("res://data/driver.json")
	return _cfg


static func slot(id: String) -> Dictionary:
	for s: Dictionary in config().slots:
		if s.id == id:
			return s
	return {}


static func palette(s: Dictionary) -> Array:
	return config().palettes.get(str(s.get("palette", "")), [])


static func default_look() -> Dictionary:
	return checked({})


## A full look: missing or unknown values become the default ones.
static func checked(saved: Dictionary) -> Dictionary:
	var out := {}
	for s: Dictionary in config().slots:
		if s.has("options"):
			out[s.id] = _index(saved, str(s.id), (s.options as Array).size())
		if s.has("color"):
			out[s.color] = _index(saved, str(s.color), palette(s).size())
	return out


static func _index(saved: Dictionary, key: String, n: int) -> int:
	var v: Variant = saved.get(key)
	if (v is int or v is float) and int(v) >= 0 and int(v) < n:
		return int(v)
	return int(config()["default"][key])


static func color(look: Dictionary, slot_id: String) -> Color:
	var s := slot(slot_id)
	return Color.html(str(palette(s)[int(look[s.color])]))


## Why a slot has no effect right now, "" when it does. The hidden choice is kept.
static func blocked(look: Dictionary, slot_id: String) -> String:
	if slot_id == "legs" and int(look.top) == SUIT:
		return "The race suit covers the legs. Pick another top to change them."
	if slot_id in ["hair", "face"] and int(look.head) == HELMET:
		return "The helmet covers this. Pick other headwear to change it."
	return ""


static func has_colors(look: Dictionary, slot_id: String) -> bool:
	return slot(slot_id).has("color") and blocked(look, slot_id) == "" and not (slot_id == "head" and int(look.head) == 0)


## Where the driver stands beside the car: the free spot index for a camera at `cam` (car at the origin, metres on the
## ground). Never between the camera and the car. half_view = tangent of half the horizontal view.
static func spot_score(spot: Vector2, cam: Vector2, half_view: float) -> float:
	var l := maxf(cam.length(), 0.001)
	var f := -cam / l
	var depth := spot.dot(f)
	var side := absf(spot.cross(f))
	var at := side / ((l + depth) * half_view) if l + depth > 0.3 else 9.0
	return absf(at - 0.7) + (2.0 if depth < -0.6 and side < 1.9 else 0.0) + (1.0 if at > 0.86 else 0.0)


static func best_spot(spots: Array, cam: Vector2, half_view: float) -> int:
	var best := 0
	for i in spots.size():
		if spot_score(spots[i], cam, half_view) < spot_score(spots[best], cam, half_view) - 0.001:
			best = i
	return best
