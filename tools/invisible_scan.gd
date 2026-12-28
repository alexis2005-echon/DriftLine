extends RefCounted
## Used by scan_invisible.gd and the test: {"cause: drawn|NOT DRAWN" -> {n, at}} over the paved width of the event road.

const STEP_S := 1.0
const STEP_LAT := 0.5
const RAIL_M := 2.3           # beside the paint a car still drives, up to the rail
const BLOCK_M := 0.6          # a barrier block, from its face back
const RAIL_NEAR_M := 0.8      # a drawn rail this close to a solid spot is what stops the car there


static func scan(t: Track) -> Dictionary:
	var out := {}
	var hw := t.road_width * 0.5
	var path: PathSamples = t.routes[0]
	var s := 0.0
	while s < path.length:
		var i := path.index_at_s(s)
		var right := path.right_of(i)
		var off := -hw - RAIL_M
		while off <= hw + RAIL_M:
			var q := path.points[i] + right * off
			_wall(t, q, absf(off), out)
			_smack(t, q, out)
			off += STEP_LAT
		s += STEP_S
	return out


static func _note(out: Dictionary, cause: String, drawn: bool, at: Vector2) -> void:
	var key := "%s: %s" % [cause, "drawn" if drawn else "NOT DRAWN"]
	if not out.has(key):
		out[key] = {"n": 0, "at": at}
	out[key].n += 1


static func _wall(t: Track, q: Vector2, lat: float, out: Dictionary) -> void:
	if not t.wall_at(q, lat, true):
		return
	if t.raised != null and t.raised.edge_normal(q) != Vector2.ZERO:
		_note(out, "raised edge", true, q)
		return
	if t.closures != null:
		var b := t.closures.barrier_at(q)
		if b >= 0:
			_note(out, "closure", (q - t.closures.faces[b]).dot(t.closures.dirs[b]) <= BLOCK_M, q)
			return
	if t.surface != null:
		var x := t.surface.exit_at(q)
		if x >= 0:
			var along: float = (q - (t.surface.exits[x].at as Vector2)).dot(t.surface.exits[x].dir)
			_note(out, "exit", along >= RoadSurface.BARRIER_FACE_M - 0.01 and along <= RoadSurface.BARRIER_DEPTH_M + 0.01, q)
			return
		if t.surface.car_at(q) >= 0:
			_note(out, "parked car", true, q)
			return
	var cause := "railing" if t.at_railing(q) else "terrain"
	if t.terrain != null and t.terrain.wall_building(q.x, q.y):
		cause = "building"
	_note(out, cause, cause == "building" or cause == "railing" and _rail_near(t, q), q)   # building: the exact drawn footprint


static func _rail_near(t: Track, q: Vector2) -> bool:
	for br in t.bridges:
		if br.at_railing(q):
			return true   # BridgeBuilder draws its rails
	if t.surface == null:
		return t.edge_walls   # guardrails run along the road
	for line: Array in t.surface.data.rails:
		for i in line.size() - 1:
			var a := Vector2(line[i][0], line[i][1])
			if absf(a.x - q.x) > 6.0 or absf(a.y - q.y) > 6.0:
				continue
			if q.distance_to(Geometry2D.get_closest_point_to_segment(q, a, Vector2(line[i + 1][0], line[i + 1][1]))) <= RAIL_NEAR_M:
				return true
	return false


static func _smack(t: Track, q: Vector2, out: Dictionary) -> void:
	if t.smacks == null:
		return
	var y := t.height_at(q)
	var id := t.smacks.contact(q, 0.05, y)
	if id == SmackIndex.NONE:
		return
	var kit := t.smacks.name_of(id)
	var under := t.smacks.height_of(id) < y - 0.75   # below the road: the deck hides it
	_note(out, "smack %s%s" % [kit, " under the road" if under else ""], not under, q)
