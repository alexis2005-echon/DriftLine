class_name GutterFinder
extends RefCounted
## ENV-18: which bends get a gutter (data/gutters.json "finder"). Pure: a path, the paved surface and the bridges in,
## the gutters out. A bend gets one on the longest stretch of its inside edge that has no paved ground beside it.


static var _config: Dictionary = {}


static func config() -> Dictionary:
	if _config.is_empty():
		_config = JsonData.load_file("res://data/gutters.json")
	return _config


## One gutter per bend of `path`. `half` = half the road width; `on_bridge` (Callable(Vector2) -> bool) may be empty.
## Each: {s0, s1, len, side (+1 = right of the path), pts (centre line of the channel), out (unit, away from the road),
## guard (the same line, lead_m longer at both ends: what has to stay clear), path (the line it was found on)}.
static func find(path: PathSamples, half: float, surface: RoadSurface, on_bridge: Callable = Callable()) -> Array[Dictionary]:
	var cfg: Dictionary = config().finder
	var shape: Dictionary = config().shape
	var out: Array[Dictionary] = []
	if surface == null:
		return out
	var mid := float(shape.from_edge_m) + float(shape.width_m) * 0.5
	for corner in CornerFinder.find(path, float(cfg.corner_max_radius_m), float(cfg.merge_gap_m), float(cfg.min_corner_m)):
		var side := float(corner.sign)
		var best_from := 0
		var best_n := 0
		var run := 0
		for j in int(corner.count):
			var i := CornerFinder.sample(path, corner, j)
			var p := _beside(path, i, side * (half + float(cfg.probe_m)))
			var free: bool = surface.distance(p) > float(cfg.paved_m) and not (on_bridge.is_valid() and on_bridge.call(p))
			run = run + 1 if free else 0
			if run > best_n:
				best_n = run
				best_from = j - run + 1
		if best_n * path.ds < float(cfg.min_free_edge_m):
			continue
		var first := CornerFinder.sample(path, corner, best_from)
		var lead := ceili(float(shape.lead_m) / path.ds)
		var g := {"s0": first * path.ds, "s1": first * path.ds + (best_n - 1) * path.ds, "len": best_n * path.ds, "side": side,
			"pts": PackedVector2Array(), "out": PackedVector2Array(), "guard": PackedVector2Array(),
			"k": PackedFloat32Array(), "tight": 0.0, "path": path}   # the bend's curvature at each point, and the most of it
		for k in range(-lead, best_n + lead):
			var i := first + k
			if not path.closed and (i < 0 or i >= path.count):
				continue
			i = path.wrap_i(i)
			var q := _beside(path, i, side * (half + mid))
			g.guard.append(q)
			if k >= 0 and k < best_n:
				g.pts.append(q)
				g.out.append(Vector2(-path.tangents[i].y, path.tangents[i].x) * side)
				var bend := (absf(path.kappas[path.wrap_i(i - 1)]) + absf(path.kappas[i]) + absf(path.kappas[path.wrap_i(i + 1)])) / 3.0
				g.k.append(bend)
				g.tight = maxf(g.tight, bend)
		out.append(g)
	return out


static func _beside(path: PathSamples, i: int, lateral: float) -> Vector2:
	var t := path.tangents[i]
	return path.points[i] + Vector2(-t.y, t.x) * lateral


## Every gutter of a map: the finder over each of its routes, the same bend counted once. `entries` = the gutter as each
## direction of travel meets it (one, or two where the routes drive the bend both ways), for the marks before it.
static func for_map(map_def: Dictionary, half: float, surface: RoadSurface, on_bridge: Callable = Callable()) -> Array[Dictionary]:
	var all: Array[Dictionary] = []
	var m := MapPack.mpp(map_def)
	for route: Dictionary in map_def.routes:
		var path := PathSamples.new()
		path.build((route.points_px as Array).map(func(q: Array) -> Array: return [float(q[0]) * m, float(q[1]) * m]), 2.0, bool(route.closed))
		all.append_array(find(path, half, surface, on_bridge))
	all.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.len > b.len)
	var out: Array[Dictionary] = []
	var seen := GutterSet.new()
	for g in all:
		var covered := 0
		for q: Vector2 in g.pts:
			covered += int(seen.near(q, float(config().finder.same_m)))
		if covered * 2 <= g.pts.size():
			g["entries"] = [g]
			out.append(g)
			seen.add(g)
		else:
			_add_entry(out, g)
	return out


## `twin` is a bend already kept; where its route drives it the other way round, it is a second way in.
static func _add_entry(kept: Array[Dictionary], twin: Dictionary) -> void:
	var n: int = twin.pts.size()
	var mid: Vector2 = twin.pts[n / 2]
	var way: Vector2 = twin.pts[mini(n / 2 + 1, n - 1)] - twin.pts[maxi(n / 2 - 1, 0)]
	var best: Dictionary = {}
	var at := 0
	var least := INF
	for g in kept:
		for i in (g.pts as PackedVector2Array).size():
			var d := mid.distance_squared_to(g.pts[i])
			if d < least:
				least = d
				best = g
				at = i
	if best.is_empty() or (best.entries as Array).size() > 1:
		return
	var last: int = best.pts.size() - 1
	if way.dot((best.pts[mini(at + 1, last)] as Vector2) - (best.pts[maxi(at - 1, 0)] as Vector2)) < 0.0:
		best.entries.append(twin)
