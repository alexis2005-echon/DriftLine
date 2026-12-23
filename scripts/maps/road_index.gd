class_name RoadIndex
extends RefCounted
## MAP-05: grid of the sample points of a set of roads, for "how far is the nearest road" queries.

const CELL := 24.0

var _grid := {}   # Vector2i -> PackedVector2Array


func add(paths: Array) -> void:
	for path: PathSamples in paths:
		add_points(path.points)


func add_points(points: PackedVector2Array) -> void:
	for p in points:
		var k := Vector2i(floori(p.x / CELL), floori(p.y / CELL))
		var arr: PackedVector2Array = _grid.get(k, PackedVector2Array())   # packed arrays are values: write back
		arr.append(p)
		_grid[k] = arr


## Distance from p to the nearest road sample, searched up to `cap` metres; cap if none is closer.
func distance(p: Vector2, cap: float = 60.0) -> float:
	var best := cap
	var c := Vector2i(floori(p.x / CELL), floori(p.y / CELL))
	var rings := ceili(cap / CELL)
	for ring in range(0, rings + 1):
		if (ring - 1) * CELL > best:
			break
		for dx in range(-ring, ring + 1):
			for dz in range(-ring, ring + 1):
				if maxi(absi(dx), absi(dz)) != ring:
					continue
				var k := Vector2i(c.x + dx, c.y + dz)
				if _grid.has(k):
					for q in (_grid[k] as PackedVector2Array):
						best = minf(best, p.distance_to(q))
	return best
