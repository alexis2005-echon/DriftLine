class_name ReplayShots
extends RefCounted
## Where the replay's fixed cameras stand on a route (corners, landmarks, bridges, crests, jumps, finish) and whether a
## camera can see a point: ground, roofs, decks, trees, roadside things and structures over the road all block it.
## No nodes. data/replay_cameras.json gives each map its own look.

const PATH := "res://data/replay_cameras.json"
const CELL := 12.0
const STEP_M := 1.5
const CAR_R := 1.5
const EYE_CLEAR := 0.25

static var _cfg: Dictionary = {}

var track: Track
var _grid := {}   # cell -> Array of [plane position, radius, bottom, top, seen_through]


static func config() -> Dictionary:
	if _cfg.is_empty():
		_cfg = JsonData.load_file(PATH)
	return _cfg


static func style(map_id: String, route_id: String) -> Dictionary:
	var c := config()
	var out: Dictionary = (c.default as Dictionary).duplicate(true)
	for over: Dictionary in [c.maps.get(map_id, {}), c.routes.get("%s:%s" % [map_id, route_id], {})]:
		for k: String in over:
			if k == "weights":
				(out.weights as Dictionary).merge(over.weights, true)
			else:
				out[k] = over[k]
	return out


func setup(p_track: Track) -> void:
	track = p_track
	_grid.clear()
	for p in track.tree_points:
		var h := track.height_at(p)
		add_obstacle(p, 2.2, h, h + 8.0)
	if track.smacks != null:
		for i in track.smacks.size():
			var kit := track.smacks.name_of(i)
			if kit.begins_with("tree"):
				continue   # in tree_points already
			var tall := _tall(kit)
			if tall > 0.0:
				var y := track.smacks.height_of(i)
				add_obstacle(track.smacks.position_of(i), 2.6 if kit == "billboard" else 0.7, y, y + tall)
	if track.flares != null:
		for xf: Transform3D in track.flares.posts():   # the flares of the gates, with their smoke
			var at := Vector2(xf.origin.x, xf.origin.z)
			add_obstacle(at, 0.7, xf.origin.y, xf.origin.y + 2.5)
			add_obstacle(at, 4.5, xf.origin.y, xf.origin.y + 7.0, true)   # no camera in the smoke; the car shows through it
	if track.surface != null:
		for c: Vector3 in track.surface.cars:   # parked
			var p := Vector2(c.x, c.y)
			var h := track.height_at(p)
			add_obstacle(p, 1.7, h, h + 1.7)
	for l: Dictionary in track.landmarks:
		var y := float(l.y)
		if l.has("width"):   # across the road: a camera sees under it, not through it
			add_obstacle(l.pos, float(l.width) * 0.5 + 2.0, y + 4.5, y + 9.0)
		else:
			add_obstacle(l.pos, 4.0, y, y + 14.0)


static func _tall(kit: String) -> float:
	for row: Array in [["billboard", 7.0], ["lamp", 6.0], ["pole", 7.0], ["light", 6.0], ["sign", 2.8], ["house", 6.0], ["shop", 5.0],
			["barn", 8.0], ["silo", 11.0], ["tower", 14.0], ["container", 3.0], ["stall", 3.0], ["shelter", 3.0]]:
		if kit.contains(row[0]):
			return row[1]
	return 0.0   # low: a camera looks over it


## seen_through: a camera keeps out of it but may film past it.
func add_obstacle(p: Vector2, radius: float, bottom: float, top: float, seen_through: bool = false) -> void:
	var row := [p, radius, bottom, top, seen_through]
	for cx in range(floori((p.x - radius) / CELL), floori((p.x + radius) / CELL) + 1):
		for cz in range(floori((p.y - radius) / CELL), floori((p.y + radius) / CELL) + 1):
			_grid.get_or_add(Vector2i(cx, cz), []).append(row)


func _hits(q: Vector3, margin: float, sight: bool = false) -> bool:
	var p := Vector2(q.x, q.z)
	for o: Array in _grid.get(Vector2i(floori(p.x / CELL), floori(p.y / CELL)), []):
		if not (sight and o[4]) and q.y > float(o[2]) - margin and q.y < float(o[3]) + margin and p.distance_to(o[0]) < float(o[1]) + margin:
			return true
	return false


## The camera would be in (or nearly in) something here. cars: positions of the cars it must keep out of.
func inside(eye: Vector3, cars: Array = []) -> bool:
	if track.solid_top(Vector2(eye.x, eye.z)) > eye.y - EYE_CLEAR:
		return true
	for c: Vector3 in cars:
		if eye.distance_to(c + Vector3.UP * 0.6) < 1.9:
			return true
	return _hits(eye, 0.4)


## The line from the eye to `at` is open. cars: positions of the other cars, which block it too.
func sees(eye: Vector3, at: Vector3, cars: Array = []) -> bool:
	var d := at.distance_to(eye)
	var n := maxi(ceili(d / STEP_M), 1)
	for i in range(1, n):
		var q := at.lerp(eye, float(i) / n)
		if d * i / n < 1.2:
			continue   # the watched car's own place
		if track.solid_top(Vector2(q.x, q.z)) > q.y or _hits(q, 0.0, true):
			return false
	var a := Vector2(at.x, at.z)
	var e := Vector2(eye.x, eye.z)
	for c: Vector3 in cars:
		var p := Vector2(c.x, c.z)
		var on := Geometry2D.get_closest_point_to_segment(p, a, e)
		if on.distance_to(p) < CAR_R and on.distance_to(a) > 1.6:
			var span := maxf(a.distance_to(e), 0.001)
			if lerpf(at.y, eye.y, on.distance_to(a) / span) < c.y + 1.5:
				return false
	return true


# --- the fixed cameras of a route -----------------------------------------------------------------------------

## [{id, kind, s, from, to, eye, frame_m}]: `from`..`to` is the stretch (distance along the route) the camera films.
## marks: landmark positions (plane metres). jumps: take-off places (plane metres).
func spots(path: PathSamples, st: Dictionary, marks: Array = [], jumps: Array = []) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var out_m := float(st.out_m)
	var crane := float(st.crane_m)
	var low := float(st.low_m)
	var frame := float(st.frame_m)
	for c in CornerFinder.find(path, float(st.corner_radius_m), 10.0, 8.0):
		var deg := _turn_deg(path, c)
		if deg < 25.0:
			continue
		var outside := -float(c.sign)
		var apex := float(c.s_apex)
		var s0 := float(c.s_start)
		var s1 := float(c.s_end)
		_try(out, path, "trackside", apex, outside, [out_m, out_m + 3.0, 2.6], [3.0, 5.0, 8.5], 55.0, 40.0, frame)
		_try(out, path, "low", s0 + 4.0, outside, [1.2, 0.8, 1.6], [low, low + 0.6, low + 1.6], 38.0, 18.0, frame * 0.9)
		_try(out, path, "low", s1, outside, [1.2, 0.8, 1.6], [low, low + 0.6, low + 1.6], 22.0, 32.0, frame * 0.9)
		if deg >= float(st.crane_min_deg):
			_try(out, path, "crane", apex, outside, [out_m + 6.0, out_m + 11.0, out_m + 2.0], [crane, crane * 1.35, crane * 0.7], 55.0, 45.0, frame * 1.8)
	var n := maxi(roundi(path.length / float(st.straight_m)), 1)
	for k in n:
		var s := (k + 0.5) * path.length / n
		if not _near(out, "trackside", s, float(st.straight_m) * 0.45):
			_try(out, path, "trackside", s, 1.0 if k % 2 == 0 else -1.0, [out_m, out_m * 0.6, 2.6, out_m + 4.0], [2.4, 4.0, 7.0], 55.0, 40.0, frame)
	for p: Vector2 in marks:   # across the road from it, so it stands behind the car
		var i := path.nearest_index(p, -1)
		if path.points[i].distance_to(p) < 150.0:
			var away := -signf((p - path.points[i]).dot(path.right_of(i)))
			_try(out, path, "landmark", path.s_of(i), away if away != 0.0 else 1.0, [3.0, 5.5, 2.0], [2.0, 3.5, 6.0], 48.0, 32.0, frame * 1.6, true)
	for br in track.bridges:
		var i := path.nearest_index(br.a.lerp(br.b, 0.5), -1)
		if path.points[i].distance_to(br.a.lerp(br.b, 0.5)) < 12.0:
			var s := path.s_of(i)
			var half := br.a.distance_to(br.b) * 0.5
			_try(out, path, "bridge", s, 1.0, [1.0, 7.0, 14.0], [2.2, 4.0, 9.0], half + 30.0, half + 15.0, frame * 1.5)
			_try(out, path, "bridge", s + half, -1.0, [1.0, 2.0], [low, 1.8], half + 20.0, 25.0, frame)
	for p: Vector2 in jumps:
		var i := path.nearest_index(p, -1)
		if path.points[i].distance_to(p) < 14.0:
			_try(out, path, "jump", path.s_of(i) + 12.0, 1.0, [1.2, 3.0, 6.0], [low, 1.6, 3.0], 45.0, 22.0, frame)
	_crests(out, path, st)
	var line := 0.0 if path.closed else path.length - 8.0
	_try(out, path, "finish", line, 1.0, [1.2, 3.0, out_m], [low + 0.3, 2.5, 5.0], 45.0, 15.0, frame)
	return out


## The tops of climbs: a low camera where the car comes over.
func _crests(out: Array[Dictionary], path: PathSamples, st: Dictionary) -> void:
	if track.terrain == null:
		return
	var step := 20.0
	var n := int(path.length / step)
	var h := PackedFloat32Array()
	for i in n:
		h.append(track.height_at(path.pos_at_s(i * step)))
	var last := -1000.0
	for i in range(3, n - 3):
		var s := i * step
		if s - last > 150.0 and h[i] >= h[i - 1] and h[i] >= h[i + 1] and h[i] - minf(h[i - 3], h[i + 3]) > 2.5:
			last = s
			_try(out, path, "crest", s, 1.0 if i % 2 == 0 else -1.0, [1.2, 3.0, float(st.out_m)], [float(st.low_m), 2.0, 4.0], 45.0, 30.0, float(st.frame_m))


static func _turn_deg(path: PathSamples, c: Dictionary) -> float:
	var sum := 0.0
	for j in int(c.count):
		sum += absf(path.kappas[CornerFinder.sample(path, c, j)]) * path.ds
	return rad_to_deg(sum)


static func _near(out: Array[Dictionary], kind: String, s: float, within: float) -> bool:
	for sp in out:
		if sp.kind == kind and absf(float(sp.s) - s) < within:
			return true
	return false


## Adds the first place (side, distance beyond the road edge, height) that is clear and sees the road at s and on one
## side of it. either: a camera that may stand on the other side too.
func _try(out: Array[Dictionary], path: PathSamples, kind: String, s: float, side: float, lats: Array, heights: Array,
		before: float, after: float, frame_m: float, either: bool = true) -> void:
	s = fposmod(s, path.length) if path.closed else clampf(s, 0.0, path.length - 0.1)
	var i := path.index_at_s(s)
	var road := path.points[i]
	var right := path.right_of(i)
	var half := track.road_width * 0.5
	var at := _road_point(path, s)
	var a := _road_point(path, s - before * 0.45)
	var b := _road_point(path, s + after * 0.45)
	for height: float in heights:
		for sd: float in ([side, -side] if either else [side]):
			for lat: float in lats:
				var p := road + right * (sd * (half + lat))
				# a camera beyond the guardrail stands high enough to film over it
				var up := maxf(height, 2.2) if lat >= track.guardrail_offset - 0.4 else height
				var eye := Vector3(p.x, maxf(track.height_at(p), track.height_at(road)) + up, p.y)
				if inside(eye) or not sees(eye, at) or not (sees(eye, a) or sees(eye, b)):
					continue
				out.append({"id": out.size(), "kind": kind, "s": s, "from": s - before, "to": s + after, "eye": eye, "frame_m": frame_m})
				return


func _road_point(path: PathSamples, s: float) -> Vector3:
	var p := path.pos_at_s(fposmod(s, path.length) if path.closed else clampf(s, 0.0, path.length - 0.1))
	return Vector3(p.x, track.height_at(p) + 0.7, p.y)


## The car at distance s is on the stretch the spot films.
static func covers(spot: Dictionary, s: float, length: float, closed: bool) -> bool:
	var from := float(spot.from)
	var to := float(spot.to)
	if not closed:
		return s >= from and s <= to
	var rel := fposmod(s - from, length)
	return rel <= to - from
