class_name Liveries
extends RefCounted
## A livery is a body colour with a pattern (car_paint.gdshader), a finish and, on a car's own one, decals. Each car has a
## signature livery (data/liveries.json); the King and story ones (data/paint.json) go on every car. The one worn is
## profile.paint[car].livery: "" none, "sig", or an id in paint.json. It and a plain colour are separate choices: picking
## a colour takes the livery off. Pure over a Profile; `cfg` = data/paint.json.

const SIG := "sig"
## The shader's `pattern` number is the place in this list.
const PATTERNS := ["", "twin_stripe", "centre_stripe", "offset_stripe", "diagonal_slashes", "two_tone", "hood_chevron",
	"rear_checker", "door_roundel", "nose_tail_wedge", "side_bands", "hood_panel", "police_two_tone", "police_slash"]
const STRIPE_PATTERNS := ["twin_stripe", "centre_stripe", "offset_stripe"]   # these hide the player's own stripe

static var _cfg: Dictionary = {}


static func config() -> Dictionary:
	if _cfg.is_empty():
		_cfg = JsonData.load_file("res://data/liveries.json")
	return _cfg


## {} when the car has none (the specials).
static func signature(car_id: int) -> Dictionary:
	return config().cars.get(str(car_id), {})


static func worn_id(p: Profile, car_id: int) -> String:
	return str(p.paint.get(str(car_id), {}).get("livery", ""))


## The data of the livery on the car, {} for none. A saved signature is trusted: unlocks only ever open.
static func worn(p: Profile, car_id: int, cfg: Dictionary) -> Dictionary:
	var id := worn_id(p, car_id)
	if id == SIG:
		return signature(car_id)
	return cfg.get("liveries", {}).get(id, {}) if p.liveries.has(id) else {}


## What CarGlb.apply_finish needs to draw a livery (its colour is the body colour, set apart).
static func look(row: Dictionary) -> Dictionary:
	var fin: Dictionary = row.duplicate()
	if row.has("finish"):
		fin.merge(config().finishes[str(row.finish)])
	return {
		"metallic": float(fin.get("metallic", 0.35)),
		"roughness": float(fin.get("roughness", 0.24)),
		"clearcoat": float(fin.get("clearcoat", 0.85)),
		"flake": float(fin.get("flake", 0.15)),
		"pearl": str(fin.get("pearl", "")),
		"pattern": maxi(PATTERNS.find(str(fin.get("pattern", ""))), 0),
		"colors": fin.get("colors", []),
		"scale": float(fin.get("scale", 1.0)),
		"offset": float(fin.get("offset", 0.0)),
	}


## {open, text} of wearing `id` on a car; "" (none) is always open.
static func state(p: Profile, car_id: int, id: String) -> Dictionary:
	if id == "":
		return {"open": true, "text": ""}
	if id != SIG:
		var earned := p.liveries.has(id)
		return {"open": earned, "text": "" if earned else "Not earned yet"}
	var row := signature(car_id)
	if row.is_empty():
		return {"open": false, "text": "This car has no livery"}
	if not p.is_owned(car_id):
		return {"open": false, "text": "Buy the car first"}
	return {"open": true, "text": ""} if UnlockAll.on() else Unlocks.judge(p, row.unlock)


## The Livery row of the Workshop: none, this car's own, then the King and story ones earned. [{id, name, open, text}]
static func options(p: Profile, car_id: int, cfg: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = [{"id": "", "name": "None"}]
	if not signature(car_id).is_empty():
		out.append({"id": SIG, "name": str(signature(car_id).name)})
	for id: String in p.liveries:
		if cfg.liveries.has(id):
			out.append({"id": id, "name": str(cfg.liveries[id].name)})
	for o in out:
		o.merge(state(p, car_id, str(o.id)))
	return out


static func wear(p: Profile, car_id: int, id: String) -> bool:
	if not state(p, car_id, id).open:
		return false
	p.paint.get_or_add(str(car_id), {})["livery"] = id
	return true


## The decals a livery brings (DecalSet entries, marked to lie under the player's). Not owned, not in any slot.
static func decals_of(row: Dictionary) -> Array:
	var out: Array = []
	for d: Dictionary in row.get("decals", []):
		var e := DecalSet.entry(str(d.zone), str(d.id))
		e.merge(d, true)
		e["under"] = true
		out.append(e)
	return out


## What to draw on a car: its livery's decals with the player's set on top.
static func dressed(p: Profile, car_id: int, set_: Array, cfg: Dictionary = {}) -> Array:
	var paint_cfg := cfg if not cfg.is_empty() else JsonData.load_file("res://data/paint.json")
	return decals_of(worn(p, car_id, paint_cfg)) + set_
