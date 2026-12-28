class_name MapSet
extends RefCounted
## data/map_sets/<map>_set.json: where the set pieces of a map stand (read its "_comment"). {} for a map without one.
## World metres [x, z]; `edge` is an index into the map's roads_px.

const DIR := "res://data/map_sets/"

static var _cache := {}


static func path_of(map_id: String) -> String:
	return DIR + map_id + "_set.json"


static func of(map_id: String) -> Dictionary:
	if not _cache.has(map_id):
		_cache[map_id] = JsonData.load_file(path_of(map_id)) if FileAccess.file_exists(path_of(map_id)) else {}
	return _cache[map_id]


## The road of one edge in world metres.
static func edge_line(map_id: String, edge: int) -> PackedVector2Array:
	var def := MapPack.definition(map_id)
	var m := MapPack.mpp(def)
	var out := PackedVector2Array()
	for q: Array in def.roads_px[edge]:
		out.append(Vector2(float(q[0]), float(q[1])) * m)
	return out


## Points every `step` metres along the part of a line between two shares of its length (0..1).
static func along(line: PackedVector2Array, from: float, to: float, step: float) -> PackedVector2Array:
	var total := 0.0
	for i in line.size() - 1:
		total += line[i].distance_to(line[i + 1])
	var out := PackedVector2Array()
	var want := from * total
	var done := 0.0
	for i in line.size() - 1:
		var len_i := line[i].distance_to(line[i + 1])
		while want <= done + len_i and want <= to * total and len_i > 0.0:
			out.append(line[i].lerp(line[i + 1], (want - done) / len_i))
			want += step
		done += len_i
	return out
