class_name TrackGen
extends RefCounted
## MAP-02: turns a map-pack route into the track dictionary Track.load_from understands, and generates
## checkpoints and AI brake markers from the route's curvature. Pure data (no nodes).

const CHECK_GAP := 260.0       # nominal metres between checkpoints
const CHECK_MAX_GAP := 340.0   # never farther apart than this (test)
const CHECK_MARGIN := 40.0     # keep clear of the start / finish
const BRAKE_KAPPA := 1.0 / 40.0
const BRAKE_LEAD := 45.0       # markers sit this far before the apex


## "city:bridge_run" -> track data. Returns {} if the map or route does not exist.
static func track_data(spec: String) -> Dictionary:
	var parts := spec.split(":")
	if parts.size() != 2 or not MapPack.exists(parts[0]):
		return {}
	var def := MapPack.definition(parts[0])
	var m := MapPack.mpp(def)
	var pursuit: bool = parts[1] == "pursuit"
	var rdef: Dictionary = {}
	if pursuit:
		for r: Dictionary in def.routes:
			if r.closed:
				rdef = r   # the pursuit start grid sits on the first closed route
				break
	else:
		rdef = MapPack.route_def(def, parts[1])
	if rdef.is_empty():
		return {}
	var pts: Array = []
	for p in rdef.points_px:
		pts.append([float(p[0]) * m, float(p[1]) * m])
	var data := {
		"id": spec, "name": str(def.name) if pursuit else str(rdef.name), "map_id": parts[0], "route_id": parts[1],
		"environment": def.environment, "surface": def.surface, "night": def.night, "road_width": def.road_width_m,
		"closed": bool(rdef.closed), "modes": ["pursuit"] if pursuit else [rdef.mode], "sample_spacing_m": 2.0,
		"control_points": pts, "laps": int(rdef.get("laps", 1)), "tiers": rdef.tiers,
	}
	var closed := bool(rdef.closed)
	if pursuit:
		data["grid"] = {"slots": [[-12.0, 0.0], [28.0, 0.0]], "player_slot": 0}
		data["checkpoints"] = []
		data["network"] = {
			"nodes": (def.network.nodes as Array).map(func(n: Array) -> Array: return [float(n[0]) * m, float(n[1]) * m]),
			"edges": def.network.edges,
		}
		data["suspect_walk"] = suspect_walk(def, data.network, pts, int(def.pursuit.get("seed", 7)))
	else:
		var slots: Array = [[-6.0, -3.5], [-6.0, 3.5], [-16.0, -3.5], [-16.0, 3.5], [-26.0, -3.5], [-26.0, 3.5]] if closed else [[-4.0, -3.5], [-4.0, 3.5], [-14.0, -3.5], [-14.0, 3.5]]
		data["grid"] = {"slots": slots, "player_slot": 4 if closed else 3}
		var path := PathSamples.new()
		path.build(pts, 2.0, closed)
		data["checkpoints"] = Array(checkpoints(path))
	return data


## Checkpoint positions as fractions of the route length: evenly spread (about CHECK_GAP apart), each snapped to
## the sharpest corner within +-60 m when that keeps every gap under CHECK_MAX_GAP.
static func checkpoints(path: PathSamples) -> PackedFloat32Array:
	var length := path.length
	var n := maxi(4, roundi(length / CHECK_GAP))
	var ideal: Array[float] = []
	for k in n:
		ideal.append((k + 0.5) * length / n if path.closed else (k + 1.0) * length / (n + 1))
	var snapped: Array[float] = []
	for s in ideal:
		var best := s
		var best_k := 0.012
		var i0 := path.index_at_s(s)
		var win := int(60.0 / path.ds)
		for o in range(-win, win + 1):
			var i := path.wrap_i(i0 + o)
			var sk := absf(path.kappas[i])
			if sk > best_k:
				best_k = sk
				best = path.s_of(i)
		snapped.append(best)
	if not _gaps_ok(snapped, length, path.closed, CHECK_MARGIN):
		snapped = ideal
	var out := PackedFloat32Array()
	for s in snapped:
		out.append(s / length)
	return out


static func _gaps_ok(s_list: Array[float], length: float, closed: bool, margin: float) -> bool:
	for i in s_list.size():
		var s := s_list[i]
		if s < margin or s > length - margin:
			return false
		if i > 0 and (s - s_list[i - 1] > CHECK_MAX_GAP or s - s_list[i - 1] < 80.0):
			return false
	var first := s_list[0]
	var last := s_list[s_list.size() - 1]
	if closed:
		return first + length - last <= CHECK_MAX_GAP
	return first <= CHECK_MAX_GAP and length - last <= CHECK_MAX_GAP


## Largest gap between consecutive checkpoints (including the start and finish), metres. Used by the test.
static func max_checkpoint_gap(path: PathSamples, fractions: PackedFloat32Array) -> float:
	var worst := 0.0
	var prev := 0.0
	for f in fractions:
		worst = maxf(worst, f * path.length - prev)
		prev = f * path.length
	return maxf(worst, path.length - prev)


## s positions (metres) of AI brake markers: BRAKE_LEAD before each curvature peak sharper than R 40 m.
static func brake_markers(path: PathSamples) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var last := -1000.0
	for i in path.count:
		var k := absf(path.kappas[i])
		if k < BRAKE_KAPPA:
			continue
		if k < absf(path.kappas[path.wrap_i(i - 1)]) or k < absf(path.kappas[path.wrap_i(i + 1)]):
			continue
		var s := path.s_of(i) - BRAKE_LEAD
		if path.closed:
			s = fposmod(s, path.length)
		if s < 0.0 or absf(s - last) < 80.0:
			continue
		out.append(s)
		last = s
	return out


# --- Police Pursuit: the suspect flees along the whole road network ------------------------------

## Random walk over the network graph (seeded), starting near the first route point and heading the way the
## route heads. Returns control points in metres with junction corners rounded (radius 22 m).
static func suspect_walk(_def: Dictionary, network: Dictionary, route_pts: Array, seed_value: int, target_m: float = 6500.0) -> Array:
	var nodes: Array = network.nodes
	var adj := {}
	for e: Array in network.edges:
		adj.get_or_add(int(e[0]), []).append(int(e[1]))
		adj.get_or_add(int(e[1]), []).append(int(e[0]))
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var p0 := Vector2(route_pts[0][0], route_pts[0][1])
	var p1 := Vector2(route_pts[1][0], route_pts[1][1])
	var start := 0
	var best := INF
	for i in nodes.size():
		var d := Vector2(nodes[i][0], nodes[i][1]).distance_to(p0)
		if d < best and adj.has(i):
			best = d
			start = i
	var heading := (p1 - p0).normalized()
	var cur := start
	var prev := -1
	var nxt := -1
	var bd := -2.0
	for nb: int in adj[cur]:
		var dir := (Vector2(nodes[nb][0], nodes[nb][1]) - Vector2(nodes[cur][0], nodes[cur][1])).normalized()
		if dir.dot(heading) > bd:
			bd = dir.dot(heading)
			nxt = nb
	var pts := PackedVector2Array([Vector2(nodes[cur][0], nodes[cur][1])])
	var total := 0.0
	while total < target_m:
		var a := Vector2(nodes[cur][0], nodes[cur][1])
		var b := Vector2(nodes[nxt][0], nodes[nxt][1])
		pts.append(b)
		total += a.distance_to(b)
		prev = cur
		cur = nxt
		var options: Array = []
		for nb: int in adj[cur]:
			if nb != prev:
				options.append(nb)
		if options.is_empty():
			options = [prev]   # dead end: turn back
		var dirn := (b - a).normalized()
		var weights: Array[float] = []
		var sum_w := 0.0
		for nb: int in options:
			var d2 := (Vector2(nodes[nb][0], nodes[nb][1]) - b).normalized()
			var w := 0.5 + maxf(d2.dot(dirn), -0.2) + 0.5   # prefer going straight, allow turns
			weights.append(w)
			sum_w += w
		var r := rng.randf() * sum_w
		nxt = options[options.size() - 1]
		for i in options.size():
			r -= weights[i]
			if r <= 0.0:
				nxt = options[i]
				break
	var rounded := round_corners(pts, 22.0)
	var out: Array = []
	for p in rounded:
		out.append([p.x, p.y])
	return out


## Fillets the corners of a polyline with circular arcs and keeps points at most max_gap apart.
static func round_corners(points: PackedVector2Array, radius: float, step_deg: float = 15.0, max_gap: float = 16.0) -> PackedVector2Array:
	var out := PackedVector2Array([points[0]])
	for i in range(1, points.size() - 1):
		var a := points[i - 1]
		var b := points[i]
		var c := points[i + 1]
		var u := a - b
		var v := c - b
		var lu := u.length()
		var lv := v.length()
		if lu < 0.001 or lv < 0.001:
			continue
		u /= lu
		v /= lv
		var theta := acos(clampf(u.dot(v), -1.0, 1.0))
		if theta > PI - 0.05 or theta < 0.05:
			out.append(b)
			continue
		var t := minf(radius / tan(theta / 2.0), minf(lu, lv) * 0.45)
		var r := t * tan(theta / 2.0)
		var p1 := b + u * t
		var p2 := b + v * t
		var bis := (u + v).normalized()
		var center := b + bis * (r / sin(theta / 2.0))
		var a1 := (p1 - center).angle()
		var a2 := (p2 - center).angle()
		var da := fposmod(a2 - a1 + PI, TAU) - PI
		var steps := maxi(2, int(absf(da) / deg_to_rad(step_deg)) + 1)
		for s in steps + 1:
			var ang := a1 + da * s / steps
			out.append(center + Vector2(cos(ang), sin(ang)) * r)
	out.append(points[points.size() - 1])
	var dense := PackedVector2Array([out[0]])
	for i in range(1, out.size()):
		var gap := out[i - 1].distance_to(out[i])
		var k := int(gap / max_gap)
		for s in range(1, k + 1):
			dense.append(out[i - 1].lerp(out[i], float(s) / (k + 1)))
		dense.append(out[i])
	return dense


## Number of distinct turns: curvature peaks sharper than R 60 m, at least 60 m apart.
static func count_turns(path: PathSamples) -> int:
	var n := 0
	var last := -1000.0
	for i in path.count:
		var k := absf(path.kappas[i])
		if k < 1.0 / 60.0:
			continue
		if k < absf(path.kappas[path.wrap_i(i - 1)]) or k < absf(path.kappas[path.wrap_i(i + 1)]):
			continue
		if absf(path.s_of(i) - last) < 60.0:
			continue
		n += 1
		last = path.s_of(i)
	return n
