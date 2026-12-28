class_name GutterLine
extends RefCounted
## ENV-18: the gutters of a map as one route meets them: where each begins along it, how long it is and where across
## the road a car has to be to take it. Built once per route and shared by every driver on it.

static var _cache := {}   # [route id, set id] -> Array of {id, s, len, lat, tight}


## The gutter of the route being ridden or coming up within `reach` of `here` (metres along it); {} = none.
static func next(route: PathSamples, set_: GutterSet, here: float, reach: float) -> Dictionary:
	var best: Dictionary = {}
	var best_d := INF
	for g: Dictionary in of(route, set_):
		var d: float = float(g.s) - here
		if route.closed:
			d = fposmod(d + float(g.len), route.length) - float(g.len)
		if d > -float(g.len) and d < reach and d < best_d:
			best_d = d
			best = g
	return best


static func of(route: PathSamples, set_: GutterSet) -> Array:
	var key := Vector2i(route.get_instance_id(), set_.get_instance_id())
	if _cache.has(key):
		return _cache[key]
	if _cache.size() > 24:   # other tracks' routes, long gone
		_cache.clear()
	var wheel := float(GutterFinder.config().enter.wheel_half_m)
	var near := float(GutterFinder.config().ai.on_route_m)
	var out: Array = []
	for id in set_.gutters.size():
		var g: Dictionary = set_.gutters[id]
		var pts: PackedVector2Array = g.pts
		var last := pts.size() - 1
		var at: Array[int] = []
		for k: int in [0, last / 2, last]:
			var i := route.nearest_index(pts[k], -1)
			if route.lateral_distance(pts[k], i) > near:
				break
			at.append(i)
		if at.size() < 3 or absf(route.tangents[at[0]].dot((pts[1] - pts[0]).normalized())) < 0.8:
			continue   # another road's gutter
		var forward := route.tangents[at[0]].dot(pts[1] - pts[0]) > 0.0
		var k0 := 0 if forward else last
		var i0: int = at[0] if forward else at[2]
		var line: Vector2 = pts[k0] - (g.out[k0] as Vector2) * wheel
		out.append({"id": id, "s": i0 * route.ds, "len": float(g.len), "lat": (line - route.points[i0]).dot(route.right_of(i0)), "tight": float(g.tight)})
	_cache[key] = out
	return out
