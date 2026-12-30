class_name DecalSet
extends RefCounted
## One car's decals, the same plain format for the player's cars, the saved sets and the rivals: an Array of
## {zone, id, size 0.4..1.7, along -1..1, up -1..1, turn -45..45, colour own|white|black|gold, side both|left|right}.
## Positions are relative to the zone, so a set also fits another car. Pure.

const TONES := ["own", "white", "black", "gold"]
const SIDES := ["both", "left", "right"]
const SLOTS := 6                  # saved sets shared by all cars


static func entry(zone: String, id: String) -> Dictionary:
	return {"zone": zone, "id": id, "size": 1.0, "along": 0.0, "up": 0.0, "turn": 0.0, "colour": "own", "side": "both"}


static func is_side_zone(zone: String) -> bool:
	return bool(CarDecals.data().zones.get(zone, {}).get("sides", false))


## Decals used in a zone on the flank `side` ("left" or "right"; ignored where the zone has no sides).
static func used(set_: Array, zone: String, side: String = "left") -> int:
	var n := 0
	for d: Dictionary in set_:
		if str(d.zone) == zone and (not is_side_zone(zone) or str(d.side) in ["both", side]):
			n += 1
	return n


## Is there a place left for one more decal of `side` in the zone?
static func has_room(set_: Array, zone: String, side: String = "both") -> bool:
	var limit := CarDecals.limit(zone)
	for s: String in (["left", "right"] if side == "both" else [side]):
		if used(set_, zone, s) >= limit:
			return false
	return limit > 0


## A valid copy of anything read from a save or a data file: unknown zones and decals are dropped without a word,
## numbers are clamped and no zone holds more than its limit.
static func clean(raw: Variant) -> Array:
	var out: Array = []
	if not raw is Array:
		return out
	for r: Variant in raw:
		if not r is Dictionary:
			continue
		var zone := str(r.get("zone", ""))
		var id := str(r.get("id", ""))
		if CarDecals.limit(zone) == 0 or CarDecals.decal(id).is_empty():
			continue
		var d := entry(zone, id)
		d.size = clampf(_number(r, "size", 1.0), 0.4, 1.7)
		d.along = clampf(_number(r, "along", 0.0), -1.0, 1.0)
		d.up = clampf(_number(r, "up", 0.0), -1.0, 1.0)
		d.turn = clampf(_number(r, "turn", 0.0), -45.0, 45.0)
		if str(r.get("colour", "")) in TONES:
			d.colour = str(r.colour)
		if is_side_zone(zone) and str(r.get("side", "")) in SIDES:
			d.side = str(r.side)
		if has_room(out, zone, d.side):
			out.append(d)
	return out


static func _number(r: Dictionary, key: String, fallback: float) -> float:
	var v: Variant = r.get(key)
	return float(v) if v is float or v is int else fallback


## The set on one of the player's cars (a copy).
static func on(p: Profile, car_id: int) -> Array:
	return (p.decals.get(str(car_id), []) as Array).duplicate(true)


static func put(p: Profile, car_id: int, set_: Array) -> void:
	var good := clean(set_)
	if good.is_empty():
		p.decals.erase(str(car_id))
	else:
		p.decals[str(car_id)] = good


## Bought once, then free on every car: the first brand of a group and the crew tags cost nothing.
static func owned(p: Profile, id: String) -> bool:
	var d := CarDecals.decal(id)
	return not d.is_empty() and (int(d.price) == 0 or p.owned_decals.has(id))


static func buy(p: Profile, id: String) -> Dictionary:
	if owned(p, id):
		return {"ok": true}
	var locked := Unlocks.lock(p, "decal", id)
	if locked != "":
		return {"ok": false, "need": 0, "text": locked}
	var price := int(CarDecals.decal(id).get("price", 0))
	if not p.wallet.spend("dd", price, "decal"):
		return {"ok": false, "need": p.wallet.shortfall("dd", price)}
	p.owned_decals.append(id)
	return {"ok": true}


## The part of a set this car can carry: {set, skipped} (decals for a zone it does not have).
static func for_car(car_id: int, set_: Array) -> Dictionary:
	var zones := CarDecals.zones(car_id)
	var kept: Array = set_.filter(func(d: Dictionary) -> bool: return zones.has(str(d.zone))).duplicate(true)
	return {"set": kept, "skipped": set_.size() - kept.size()}


## Replaces every decal on a car with `set_`; returns how many did not fit it.
static func apply(p: Profile, car_id: int, set_: Array) -> int:
	var fitted := for_car(car_id, set_)
	put(p, car_id, fitted.set)
	return fitted.skipped


## Saved set `i` (0..SLOTS-1): {name, set}, {} when nothing is stored there.
static func slot(p: Profile, i: int) -> Dictionary:
	return p.decal_sets[i] if i >= 0 and i < p.decal_sets.size() else {}


static func save_slot(p: Profile, i: int, set_: Array) -> void:
	if i < 0 or i >= SLOTS:
		return
	while p.decal_sets.size() < SLOTS:
		p.decal_sets.append({})
	var name := str(p.decal_sets[i].get("name", "Set %d" % (i + 1)))
	p.decal_sets[i] = {"name": name, "set": clean(set_)}


static func rename_slot(p: Profile, i: int, name: String) -> void:
	var s := slot(p, i)
	if not s.is_empty() and name.strip_edges() != "":
		s.name = name.strip_edges().left(20)
