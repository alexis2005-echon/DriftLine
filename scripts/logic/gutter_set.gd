class_name GutterSet
extends RefCounted
## ENV-18: the gutters of a map in a grid, to ask what is near a point. Filled from GutterFinder. Pure.

const CELL := 8.0

var gutters: Array[Dictionary] = []
var seg := 0             # of the last under(): the piece of the channel found
var _cells := {}         # Vector2i -> Array of Vector2i(gutter, segment) of the channels
var _guard_cells := {}   # the same for the longer lines that have to stay clear


func add(g: Dictionary) -> void:
	var id := gutters.size()
	gutters.append(g)
	_index(_cells, g.pts, id)
	_index(_guard_cells, g.guard, id)


func _index(cells: Dictionary, pts: PackedVector2Array, id: int) -> void:
	for k in pts.size() - 1:
		var a := pts[k]
		var b := pts[k + 1]
		for cx in range(floori(minf(a.x, b.x) / CELL), floori(maxf(a.x, b.x) / CELL) + 1):
			for cz in range(floori(minf(a.y, b.y) / CELL), floori(maxf(a.y, b.y) / CELL) + 1):
				var key := Vector2i(cx, cz)
				if not cells.has(key):
					cells[key] = []
				(cells[key] as Array).append(Vector2i(id, k))


## Is p within `m` of the centre line of a channel?
func near(p: Vector2, m: float) -> bool:
	return _near(_cells, false, p, m)


## The gutter whose channel is within `m` of p, or -1; `seg` says which piece of it.
func under(p: Vector2, m: float) -> int:
	for cx in range(floori((p.x - m) / CELL), floori((p.x + m) / CELL) + 1):
		for cz in range(floori((p.y - m) / CELL), floori((p.y + m) / CELL) + 1):
			var key := Vector2i(cx, cz)
			if not _cells.has(key):
				continue
			for ref: Vector2i in _cells[key]:
				var pts: PackedVector2Array = gutters[ref.x].pts
				if p.distance_squared_to(Geometry2D.get_closest_point_to_segment(p, pts[ref.y], pts[ref.y + 1])) <= m * m:
					seg = ref.y
					return ref.x
	return -1


## Is p within `m` of gutter `id`?
func near_gutter(id: int, p: Vector2, m: float) -> bool:
	var pts: PackedVector2Array = gutters[id].pts
	for k in pts.size() - 1:
		if p.distance_squared_to(Geometry2D.get_closest_point_to_segment(p, pts[k], pts[k + 1])) <= m * m:
			return true
	return false


## Is p in or beside a gutter or the stretch before and after it (where nothing that can be hit may stand)?
func blocks(p: Vector2) -> bool:
	return _near(_guard_cells, true, p, float(GutterFinder.config().finder.clear_m))


func _near(cells: Dictionary, guard: bool, p: Vector2, m: float) -> bool:
	for cx in range(floori((p.x - m) / CELL), floori((p.x + m) / CELL) + 1):
		for cz in range(floori((p.y - m) / CELL), floori((p.y + m) / CELL) + 1):
			var key := Vector2i(cx, cz)
			if not cells.has(key):
				continue
			for ref: Vector2i in cells[key]:
				var pts: PackedVector2Array = gutters[ref.x].guard if guard else gutters[ref.x].pts
				if p.distance_squared_to(Geometry2D.get_closest_point_to_segment(p, pts[ref.y], pts[ref.y + 1])) <= m * m:
					return true
	return false
