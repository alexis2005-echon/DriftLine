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
		data["grid"] = {"slots": [[-12.0, 0.0], [28.0, 0.0], [44.0, 2.5]], "player_slot": 0}
		data["checkpoints"] = []
		data["network"] = {"roads": network_roads(def)}
		data["suspect_walk"] = suspect_walk(def, int(def.pursuit.get("seed", 7)))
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

## Every road of the map and every paved junction turn, in world metres (pursuit can drive all of them).
static func network_roads(def: Dictionary) -> Array:
	var m := MapPack.mpp(def)
	var out: Array = []
	for line: Array in (def.roads_px as Array) + (def.turns_px as Array):
		out.append(line.map(func(q: Array) -> Array: return [float(q[0]) * m, float(q[1]) * m]))
	return out


## Random walk over the map's road graph (seeded), starting on the first edge of the first closed route and heading
## the way the route heads. Returns control points in metres with the junction corners eased.
## start: [road, direction] to begin with another road than the first ring.
static func suspect_walk(def: Dictionary, seed_value: int, target_m: float = 6500.0, start: Array = []) -> Array:
	var m := MapPack.mpp(def)
	var lines: Array[PackedVector2Array] = []
	for road: Array in def.roads_px:
		var line := PackedVector2Array()
		for q: Array in road:
			line.append(Vector2(q[0], q[1]) * m)
		lines.append(line)
	var adj := {}
	var edges: Array = def.graph.edges
	for k in edges.size():
		adj.get_or_add(int(edges[k][0]), []).append(k)
		if int(edges[k][1]) != int(edges[k][0]):
			adj.get_or_add(int(edges[k][1]), []).append(k)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var k := 0
	var dir := 1
	for r: Dictionary in def.routes:
		if r.closed:
			k = int(r.edges[0][0])
			dir = int(r.edges[0][1])
			break
	if not start.is_empty():
		k = int(start[0])
		dir = int(start[1])
	var pts := PackedVector2Array()
	var total := 0.0
	while total < target_m:
		var piece := lines[k].duplicate()
		if dir < 0:
			piece.reverse()
		var node := int(edges[k][1 if dir > 0 else 0])
		for i in range(1 if not pts.is_empty() else 0, piece.size()):
			if not pts.is_empty():
				total += pts[pts.size() - 1].distance_to(piece[i])
			pts.append(piece[i])
		var heading := (piece[piece.size() - 1] - piece[maxi(piece.size() - 4, 0)]).normalized()
		var options: Array = []
		for o: int in adj[node]:
			if o != k:
				options.append(o)
		if options.is_empty():
			options = [k]   # dead end: turn back
		var weights: Array[float] = []
		var sum_w := 0.0
		for o: int in options:
			var from_a := int(edges[o][0]) == node
			var line := lines[o]
			var last := line.size() - 1
			var away := (line[mini(3, last)] - line[0]) if from_a else (line[maxi(last - 3, 0)] - line[last])
			var w := 0.5 + maxf(away.normalized().dot(heading), -0.2) + 0.5   # prefer going straight, allow turns
			weights.append(w)
			sum_w += w
		var pick: int = options[options.size() - 1]
		var roll := rng.randf() * sum_w
		for i in options.size():
			roll -= weights[i]
			if roll <= 0.0:
				pick = options[i]
				break
		k = pick
		dir = 1 if int(edges[k][0]) == node else -1
	var out: Array = []
	for p in ease_corners(pts, 20.0):
		out.append([p.x, p.y])
	return out


## Eases a polyline's corners towards `radius` (points at most 4 m apart, ends kept).
static func ease_corners(points: PackedVector2Array, radius: float, spacing: float = 4.0, iterations: int = 300) -> PackedVector2Array:
	var p := PackedVector2Array([points[0]])
	for i in range(1, points.size()):
		var gap := points[i - 1].distance_to(points[i])
		if gap < 0.5:
			continue
		var k := int(gap / spacing)
		for s in range(1, k + 1):
			p.append(points[i - 1].lerp(points[i], float(s) / (k + 1)))
		p.append(points[i])
	var max_turn := spacing / radius
	for it in iterations:
		var q := p.duplicate()
		var changed := false
		for i in range(1, p.size() - 1):
			if absf((p[i] - p[i - 1]).angle_to(p[i + 1] - p[i])) > max_turn:
				q[i] = p[i] * 0.5 + (p[i - 1] + p[i + 1]) * 0.25
				changed = true
		p = q
		if not changed:
			break
	return p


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
