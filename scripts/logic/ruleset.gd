class_name Ruleset
extends RefCounted
## SYS-08: what makes two ranked times comparable. Same hash = same physics, cars, parts and road. Pure.

static var _hashes := {}


static func config() -> Dictionary:
	return JsonData.load_file("res://data/ruleset.json")


## Every part slot at the ruleset's tier, on any car.
static func spec_parts(parts_cfg: Dictionary, rules: Dictionary) -> Dictionary:
	var out := {}
	for slot: String in parts_cfg.slots:
		out[slot] = str(rules.parts)
	return out


static func spec_car(car: CarStats, parts_cfg: Dictionary, tyre := "sport") -> CarStats:
	var rules := config()
	return Tyres.apply(Parts.apply(car, spec_parts(parts_cfg, rules), parts_cfg), {"type": tyre, "quality": str(rules.parts), "wear": 0.0}, parts_cfg)


## Season id of a route ("map:route"): the shipped rule files plus the map. Eight characters are enough to tell seasons apart.
static func hash_of(route: String) -> String:
	var map := route.get_slice(":", 0)
	if _hashes.has(map):
		return _hashes[map]
	var rules := config()
	var h := HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	h.update(str(int(rules.version)).to_utf8_buffer())
	var raised := RaisedRoads.of(map) != null
	for f: String in rules.files:
		var d: Variant = JsonData.load_file("res://data/%s.json" % f)
		if f == "physics" and not raised:   # jumps cannot happen there, so their numbers end no season
			d = (d as Dictionary).duplicate()
			d.erase("air")
		h.update(JSON.stringify(_strip(d), "", true).to_utf8_buffer())
	h.update(_canonical("res://data/maps/driftline_map_pack/%s.json" % map))
	if FileAccess.file_exists(MapSet.path_of(map)):   # its road stretches decide the grip
		h.update(_canonical(MapSet.path_of(map)))
	_hashes[map] = h.finish().hex_encode().left(8)
	return _hashes[map]


## The file's values without comments, spacing or line endings, so an edited note does not end a season.
static func _canonical(path: String) -> PackedByteArray:
	return JSON.stringify(_strip(JsonData.load_file(path)), "", true).to_utf8_buffer()


static func _strip(v: Variant) -> Variant:
	if v is Dictionary:
		var out := {}
		for k: String in v:
			if not k.begins_with("_"):
				out[k] = _strip(v[k])
		return out
	if v is Array:
		return (v as Array).map(_strip)
	return v


## Did the phone keep up? real_s: time on the wall clock without pauses.
static func kept_up(ticks: int, real_s: float, rules: Dictionary) -> bool:
	var run_s := ticks / 60.0
	return run_s > 0.0 and real_s <= run_s * (1.0 + float(rules.max_gap)) + 0.25
