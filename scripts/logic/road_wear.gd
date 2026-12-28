class_name RoadWear
extends RefCounted
## What is wrong with the road of a map set: potholes, the studs on a centre line and road works. Pure.
## Positions: data/map_sets/<map>_set.json. Numbers: data/hazards.json -> potholes and works.

const CELL := 8.0

static var _cache := {}
static var _config := {}

var holes: Array[Vector3] = []      # x, z, radius
var works: Array[Dictionary] = []   # {at, along, side (towards the closed half), inner, half_len}
var studs: Array[PackedVector2Array] = []
var _grid := {}                     # Vector2i -> PackedInt32Array


static func config() -> Dictionary:
	if _config.is_empty():
		_config = JsonData.load_file("res://data/hazards.json").potholes
	return _config


## Null when the map has none of these.
static func of(map_id: String) -> RoadWear:
	if not _cache.has(map_id):
		var set_data := MapSet.of(map_id)
		var w: RoadWear = null
		if set_data.has("potholes") or set_data.has("road_works") or set_data.has("cat_eyes") or set_data.has("crane_loads"):
			w = RoadWear.new()
			w._read(map_id, set_data)
		_cache[map_id] = w
	return _cache[map_id]


func _read(map_id: String, set_data: Dictionary) -> void:
	for h: Dictionary in set_data.get("potholes", []):
		var p := Vector2(float(h.at[0]), float(h.at[1]))
		_grid.get_or_add(Vector2i(floori(p.x / CELL), floori(p.y / CELL)), PackedInt32Array()).append(holes.size())
		holes.append(Vector3(p.x, p.y, float(h.r)))
	var hw := float(MapPack.definition(map_id).get("road_width_m", 14.0)) * 0.5
	for r: Dictionary in set_data.get("road_works", []):
		var line := MapSet.edge_line(map_id, int(r.edge))
		var at := _on(line, Vector2(float(r.at[0]), float(r.at[1])))   # the set gives a point in the closed half
		var along := _along(line, at)
		var side := Vector2(-along.y, along.x) * (1.0 if str(r.side) == "right" else -1.0)
		works.append({"at": at, "along": along, "side": side, "inner": float(r.free_width_m) - hw, "half_len": float(r.length_m) * 0.5,
				"things": r.get("things", []), "hw": hw})
	for c: Dictionary in set_data.get("crane_loads", []):   # rivals simply keep to the free half there
		var line := MapSet.edge_line(map_id, int(c.edge))
		var at := _on(line, Vector2(float(c.at[0]), float(c.at[1])))
		var along := _along(line, at)
		var side := Vector2(-along.y, along.x) * (1.0 if str(c.side) == "right" else -1.0)
		works.append({"at": at, "along": along, "side": side, "inner": 0.0, "half_len": 6.0, "hw": hw})
	for e: float in set_data.get("cat_eyes", {}).get("edges", []):
		studs.append(MapSet.edge_line(map_id, int(e)))


## The point of a line closest to p.
static func _on(line: PackedVector2Array, p: Vector2) -> Vector2:
	var best := INF
	var out := p
	for i in line.size() - 1:
		var q := Geometry2D.get_closest_point_to_segment(p, line[i], line[i + 1])
		if p.distance_squared_to(q) < best:
			best = p.distance_squared_to(q)
			out = q
	return out


## The direction of a line where it passes closest to p.
static func _along(line: PackedVector2Array, p: Vector2) -> Vector2:
	var best := INF
	var out := Vector2.RIGHT
	for i in line.size() - 1:
		var d := p.distance_squared_to(Geometry2D.get_closest_point_to_segment(p, line[i], line[i + 1]))
		if d < best and line[i] != line[i + 1]:
			best = d
			out = (line[i + 1] - line[i]).normalized()
	return out


## The pothole under a car at p whose wheels reach `reach` to each side, or -1.
func hole_at(p: Vector2, reach: float) -> int:
	var c := Vector2i(floori(p.x / CELL), floori(p.y / CELL))
	for dx in range(-1, 2):
		for dy in range(-1, 2):
			var list: Variant = _grid.get(c + Vector2i(dx, dy))
			if list == null:
				continue
			for i: int in list:
				var h := holes[i]
				var r := h.z + reach
				if p.distance_squared_to(Vector2(h.x, h.y)) < r * r:
					return i
	return -1


## Whether p is on a studded centre line.
func on_studs(p: Vector2, half_w: float) -> bool:
	for line in studs:
		for i in line.size() - 1:
			var a := line[i]
			if absf(a.x - p.x) + absf(a.y - p.y) > 40.0:
				continue
			if p.distance_squared_to(Geometry2D.get_closest_point_to_segment(p, a, line[i + 1])) < half_w * half_w:
				return true
	return false


## Tells the rivals where not to drive on this route, by the place of the car (metres right of the centre): path.lo and
## path.hi for road works, which hold, and path.soft_lo and path.soft_hi for potholes, which give way to the works.
func mark_line(path: PathSamples) -> void:
	var cfg := config()
	path.lo.resize(path.count)
	path.hi.resize(path.count)
	path.soft_lo.resize(path.count)
	path.soft_hi.resize(path.count)
	path.lo.fill(-INF)
	path.hi.fill(INF)
	path.soft_lo.fill(-INF)
	path.soft_hi.fill(INF)
	for w: Dictionary in works:
		_block(path, path.lo, path.hi, w.at + (w.side as Vector2) * float(w.inner), float(cfg.dodge_m), float(w.half_len) + 35.0, float(w.half_len) + 2.0,
				w.side, w.hw)
	for h in holes:
		_block(path, path.soft_lo, path.soft_hi, Vector2(h.x, h.y), h.z + float(cfg.dodge_m), 30.0, 3.0, Vector2.ZERO, 8.0)


## Closes the side of the road on which `edge` lies (or the side `towards` points to), from `before` metres ahead of it.
func _block(path: PathSamples, lo: PackedFloat32Array, hi: PackedFloat32Array, edge: Vector2, clear: float, before: float, after: float, towards: Vector2, within: float) -> void:
	var i := path.nearest_index(edge, -1)
	var lat := (edge - path.points[i]).dot(path.right_of(i))
	if path.points[i].distance_to(edge) > within:
		return   # not on this route
	var right := lat >= 0.0 if towards == Vector2.ZERO else towards.dot(path.right_of(i)) > 0.0
	for k in range(-ceili(before / path.ds), ceili(after / path.ds) + 1):
		var j := path.wrap_i(i + k)
		if right:
			var v := minf(hi[j], lat - clear)
			if v > lo[j]:
				hi[j] = v
		else:
			var v := maxf(lo[j], lat + clear)
			if v < hi[j]:
				lo[j] = v
