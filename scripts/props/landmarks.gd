class_name Landmarks
extends RefCounted
## ENV-04 to ENV-06: finds where each map's landmarks go. Pure logic over a Track (data/landmarks.json):
##  kit landmarks (water tower, lighthouse, lookout, chapel, barn, windmill) stand off the road on legal ground;
##  straddling landmarks (river arch, tunnel mouth, footbridge) stand ON the road, on a straight stretch, visual only.
## Anchors: bridge (the river crossing, from the map's road network), hill, summit (highest ground near the road),
## water_edge (the most water around: a headland), start (beside the start line), s_frac (a fraction of the lap),
## neck (the narrowest part of the circuit between its lobes).
## A landmark that cannot be placed on this route (the river arch on a route that never crosses the river) is skipped.

var _pl: PropPlacer
var _t: Track
var _cfg: Dictionary


## Returns [{id, kit | builder, pos: Vector2, y, yaw, s, width}].
static func find(track: Track, props_cfg: Dictionary, lm_cfg: Dictionary) -> Array[Dictionary]:
	var lm := Landmarks.new()
	return lm.run(track, props_cfg, lm_cfg)


func run(track: Track, props_cfg: Dictionary, lm_cfg: Dictionary) -> Array[Dictionary]:
	_t = track
	_cfg = lm_cfg
	_pl = PropPlacer.new()
	_pl.setup(track, props_cfg)
	var out: Array[Dictionary] = []
	for def: Dictionary in lm_cfg.get("maps", {}).get(track.map_id, []):
		var r := _one(def)
		if not r.is_empty():
			out.append(r)
	return out


func _one(def: Dictionary) -> Dictionary:
	var path := _t.main
	var hw := _t.road_width * 0.5
	var anchor := str(def.anchor)
	if def.has("builder"):
		var s := _straddle_s(def)
		if s < 0.0:
			return {}
		var i := path.index_at_s(s)
		var tg := path.tangents[i]
		return {"id": def.id, "builder": def.builder, "pos": path.points[i], "y": _t.height_at(path.points[i]), "yaw": atan2(-tg.x, -tg.y), "s": s, "width": _t.road_width}
	var best: Variant = _best_spot(def, anchor)
	if best == null:
		return {}
	var p: Vector2 = best.pos
	var toward: Vector2 = (path.points[best.i] - p).normalized()
	return {"id": def.id, "kit": def.kit, "pos": p, "y": _t.terrain.height_at(p.x, p.y), "yaw": atan2(toward.x, toward.y), "s": best.s}


## s (m) along the main road where a straddling landmark stands, or -1 when this route has no such place.
func _straddle_s(def: Dictionary) -> float:
	var path := _t.main
	var anchor := str(def.anchor)
	var target := -1.0
	match anchor:
		"s_frac":
			target = float(def.s_frac) * path.length
		"bridge":
			var best_d := 1.0e9
			var best_i := -1
			for c in _bridge_centres():   # the bridge this route passes nearest
				var i := path.nearest_index(c, -1, path.count)
				var d := path.points[i].distance_to(c)
				if d < best_d:
					best_d = d
					best_i = i
			if best_i < 0 or best_d > float(def.get("max_dist_m", 45.0)):
				return -1.0
			target = path.s_of(best_i)
		"neck":
			target = _neck_s()
	if target < 0.0:
		return -1.0
	return _straightest_near(target, float(def.get("window_m", 120.0)))


## Centres (world m) of the map's river-crossing bridges, from the road network (a bridge = a chain of consecutive nodes).
func _bridge_centres() -> Array[Vector2]:
	var out: Array[Vector2] = []
	var net: Dictionary = _t.map_def.get("network", {})
	var m := MapPack.mpp(_t.map_def)
	var acc := Vector2.ZERO
	var n := 0
	var prev_end := -100
	for b: Array in net.get("bridges", []):
		if int(b[0]) > prev_end + 1 and n > 0:
			out.append(acc / n)
			acc = Vector2.ZERO
			n = 0
		for k in 2:
			var nd: Array = net.nodes[int(b[k])]
			acc += Vector2(float(nd[0]), float(nd[1])) * m
			n += 1
		prev_end = int(b[1])
	if n > 0:
		out.append(acc / n)
	return out


## s of the narrowest part of the circuit: the z slice (middle 60% of the lap's z range) where the road is closest together.
func _neck_s() -> float:
	var path := _t.main
	var zmin := 1.0e9
	var zmax := -1.0e9
	for q in path.points:
		zmin = minf(zmin, q.y)
		zmax = maxf(zmax, q.y)
	var best_ext := 1.0e9
	var best_i := 0
	var z := zmin + (zmax - zmin) * 0.2
	while z < zmin + (zmax - zmin) * 0.8:
		var x0 := 1.0e9
		var x1 := -1.0e9
		var mid_i := -1
		for i in path.count:
			var q := path.points[i]
			if q.y >= z and q.y < z + 40.0:
				x0 = minf(x0, q.x)
				x1 = maxf(x1, q.x)
				if mid_i < 0 or absf(q.y - (z + 20.0)) < absf(path.points[mid_i].y - (z + 20.0)):
					mid_i = i
		if mid_i >= 0 and x1 - x0 < best_ext:
			best_ext = x1 - x0
			best_i = mid_i
		z += 40.0
	return path.s_of(best_i)


## The s within window_m of `target` where the road is straightest over 30 m (a straddling structure needs a straight).
func _straightest_near(target: float, window_m: float) -> float:
	var path := _t.main
	var best_s := -1.0
	var best_k := 1.0e9
	var s := target - window_m
	while s <= target + window_m:
		var ss := fposmod(s, path.length) if path.closed else s
		if ss >= 20.0 and ss <= path.length - 20.0:
			var worst := 0.0
			for d in range(-15, 16, 5):
				worst = maxf(worst, absf(path.kappas[path.index_at_s(clampf(ss + d, 0.0, path.length - 0.1))]))
			var score := worst + absf(s - target) * 0.00002   # prefer the target when two stretches are equally straight
			if score < best_k:
				best_k = score
				best_s = ss
		s += 10.0
	return best_s if best_k < 1.0 / 60.0 else -1.0


## Best legal spot off the road for a kit landmark. Returns {pos, i (road sample), s} or null.
func _best_spot(def: Dictionary, anchor: String) -> Variant:
	var path := _t.main
	var hw := _t.road_width * 0.5
	var off: Array = def.get("off_m", [14.0, 60.0])
	var foot := float(def.get("footprint_m", 6.0))
	var best: Variant = null
	var best_score := -1.0e9
	var step := 16.0
	var s := 0.0
	while s < path.length:
		var i := path.index_at_s(s)
		var tg := path.tangents[i]
		var nrm := Vector2(-tg.y, tg.x)
		var fits := true
		match anchor:
			"start":
				fits = absf(s) < 40.0 or (path.closed and path.length - s < 40.0)
			"s_frac":
				fits = absf(s - float(def.s_frac) * path.length) < 120.0
		if not fits:
			s += step
			continue
		for side in [-1.0, 1.0]:
			if str(def.get("side", "any")) == "outside" and path.kappas[i] != 0.0 and signf(path.kappas[i]) == side:
				continue
			for k in 4:
				var lat: float = hw + lerpf(float(off[0]), float(off[1]), k / 3.0)
				var p: Vector2 = path.points[i] + nrm * side * lat
				if not _footprint_ok(p, foot):
					continue
				var score := 0.0
				match anchor:
					"hill", "summit":
						score = _t.terrain.height_at(p.x, p.y)
					"water_edge":
						score = _water_score(p)
					"start":
						score = -absf(s) - lat * 0.1
					_:
						score = -lat * 0.1 - absf(s - float(def.get("s_frac", 0.0)) * path.length) * 0.01
				if score > best_score:
					best_score = score
					best = {"pos": p, "i": i, "s": s}
		s += step
	return best


func _footprint_ok(p: Vector2, r: float) -> bool:
	if not _pl.valid(p, {"max_slope_deg": 18.0}):
		return false
	var tr := _t.terrain
	for a in 8:
		var q := p + Vector2(cos(TAU * a / 8.0), sin(TAU * a / 8.0)) * r
		if not tr.in_bounds(q.x, q.y) or tr.is_water(q.x, q.y) or tr.is_cliff(q.x, q.y) or tr.is_building(q.x, q.y):
			return false
		if _pl.road_distance(q, 20.0) < _t.road_width * 0.5 + 3.0:
			return false
	return true


## Water cells seen from p in 16 directions at 25, 50 and 80 m: a headland scores high.
func _water_score(p: Vector2) -> float:
	var n := 0
	for a in 16:
		var d := Vector2(cos(TAU * a / 16.0), sin(TAU * a / 16.0))
		for r in [25.0, 50.0, 80.0]:
			var q: Vector2 = p + d * r
			if _t.terrain.in_bounds(q.x, q.y) and _t.terrain.is_water(q.x, q.y):
				n += 1
	return float(n)
