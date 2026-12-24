class_name RoadClosures
extends RefCounted
## MAP-06: the side roads of one event's route, each closed by a barrier about BARRIER_M from the centre of the event road.
## A barrier is a wall; the piece of side road in front of it (the stub) drives like the road. Pure data: no nodes.

const BARRIER_M := 13.0      # barrier face to the centre of the event road
const CLEAR_M := 0.5         # least gap between any corner of a barrier and the event road edge
const DEPTH_M := 3.0         # wall depth behind the face: more than a car moves in one tick
const STEP_M := 0.5
const START_RUN_M := 18.0    # sprint: open road behind A (the grid stands there)
const START_CLEAR_M := 34.0    # sprint: no barrier nearer than this along the road behind the start (the race camera stands there)
const FINISH_RUN_M := 30.0   # sprint: open road past B
const MAX_WALK_M := 90.0
const END_AT_NODE_M := 25.0  # a sprint ending farther than this from its end junction stops part-way along the road

var half_width := 7.0
var skirt := 0.0                        # how far a barrier's wall reaches past the road edge (to the guardrail, where there is one)
var faces := PackedVector2Array()       # barrier face centres
var dirs := PackedVector2Array()        # unit, from the event road out into the closed road
var origins: Array[Vector2i] = []       # (route node, side edge) every side road that is closed
var stubs: Array[PackedVector2Array] = []   # side road from its junction up to the barrier face
var open_sides: Array[Vector2i] = []    # nubs and second lanes inside the event road's width: part of the road, no barrier
var _boxes: Array[Rect2] = []
var _stub_face: Array[int] = []         # barrier that ends each stub, -1 for a side road left open

var _event := RoadIndex.new()
var _clear_run := 0.0
var _lines: Array[PackedVector2Array] = []   # one per graph edge, metres
var _incident := {}                      # node -> [edge]
var _edges: Array = []
var _route_edges := {}
var _route_nodes := {}


static func build(map_def: Dictionary, route_id: String, main: PathSamples, road_width: float) -> RoadClosures:
	var rdef := MapPack.route_def(map_def, route_id)
	if not map_def.has("graph") or not rdef.has("edges"):
		return null
	var c := RoadClosures.new()
	c.half_width = road_width * 0.5
	c._build(map_def, rdef, main)
	return c


## The graph nodes a route passes, in order (the first and last are the same on a circuit).
static func route_nodes(map_def: Dictionary, rdef: Dictionary) -> PackedInt32Array:
	var out := PackedInt32Array()
	for step: Array in rdef.edges:
		var e: Array = map_def.graph.edges[int(step[0])]
		var forward: bool = int(step[1]) > 0
		if out.is_empty():
			out.append(int(e[0 if forward else 1]))
		out.append(int(e[1 if forward else 0]))
	return out


func _build(map_def: Dictionary, rdef: Dictionary, main: PathSamples) -> void:
	var m := MapPack.mpp(map_def)
	_edges = map_def.graph.edges
	for i in _edges.size():
		var line := PackedVector2Array()
		for q: Array in map_def.roads_px[i]:
			line.append(Vector2(float(q[0]), float(q[1])) * m)
		_lines.append(line)
		for n in _edges[i]:
			if not _incident.has(int(n)):
				_incident[int(n)] = []
			_incident[int(n)].append(i)
	for step: Array in rdef.edges:
		_route_edges[int(step[0])] = true
	_event.add([main])
	if not main.closed:
		var behind := PackedVector2Array()
		var past := PackedVector2Array()
		for i in range(1, int(START_RUN_M / 2.0) + 1):
			behind.append(main.points[0] - main.tangents[0] * i * 2.0)
		for i in range(1, int(FINISH_RUN_M / 2.0) + 1):
			past.append(main.points[main.count - 1] + main.tangents[main.count - 1] * i * 2.0)
		_event.add_points(behind)
		_event.add_points(past)
	var nodes := route_nodes(map_def, rdef)
	var short_ends: Array[int] = []   # which ends of a sprint stop before their junction
	if not main.closed:
		for k in [0, nodes.size() - 1]:
			var at := Vector2(map_def.graph.nodes[nodes[k]][0], map_def.graph.nodes[nodes[k]][1]) * m
			if at.distance_to(main.points[0 if k == 0 else main.count - 1]) > END_AT_NODE_M:
				short_ends.append(k)
	for k in nodes.size():
		if not short_ends.has(k):
			_route_nodes[nodes[k]] = true
	var done := {}
	for node: int in _route_nodes:
		for edge: int in _incident.get(node, []):
			if _route_edges.has(edge) or done.has(Vector2i(node, edge)):
				continue
			done[Vector2i(node, edge)] = true
			var line := _lines[edge].duplicate()
			var far := int(_edges[edge][1])
			if int(_edges[edge][0]) != node:
				line.reverse()
				far = int(_edges[edge][0])
			_walk(Vector2i(node, edge), line, far, edge, PackedVector2Array(), {}, 0.0)
	# a sprint that stops part-way along a road: that road is closed behind the start / past the finish
	for k in short_ends:
		var edge := int(rdef.edges[0 if k == 0 else rdef.edges.size() - 1][0])
		var from := main.points[0 if k == 0 else main.count - 1]
		_clear_run = START_CLEAR_M if k == 0 else 0.0
		_walk(Vector2i(nodes[k], edge), _piece(edge, from, nodes[k]), nodes[k], edge, PackedVector2Array(), {}, 0.0)
		_clear_run = 0.0


## The part of an edge from the point nearest `from` to the end at `node`.
func _piece(edge: int, from: Vector2, node: int) -> PackedVector2Array:
	var line := _lines[edge].duplicate()
	if int(_edges[edge][1]) != node:
		line.reverse()
	var best := 0
	var best_d := INF
	var best_p := line[0]
	for i in line.size() - 1:
		var p := Geometry2D.get_closest_point_to_segment(from, line[i], line[i + 1])
		if p.distance_to(from) < best_d:
			best_d = p.distance_to(from)
			best_p = p
			best = i
	var out := PackedVector2Array([best_p])
	out.append_array(line.slice(best + 1))
	return out


## Follow a side road (`line`, on `edge`, ending at node `far`) until there is room for a barrier; fork where the road
## forks first.
func _walk(origin: Vector2i, line: PackedVector2Array, far: int, edge: int, stub: PackedVector2Array, seen: Dictionary, walked: float) -> void:
	seen = seen.duplicate()
	seen[edge] = true
	stub = stub.duplicate()
	if stub.is_empty():
		stub.append(line[0])
	for i in range(1, line.size()):
		var a := line[i - 1]
		var b := line[i]
		var length := a.distance_to(b)
		if length < 0.001:
			continue
		var d := (b - a) / length
		var t := 0.0
		while t < length:
			var p := a + d * t
			if walked >= _clear_run and _fits(p, d):
				stub.append(p)
				_add(origin, p, d, stub)
				return
			t += STEP_M
			walked += STEP_M
			if walked > MAX_WALK_M:
				_leave_open(origin, stub)
				return
		stub.append(b)
	var went := false
	if not _route_nodes.has(far):   # back on the route: that junction closes its own side roads
		for next: int in _incident.get(far, []):
			if not seen.has(next):
				went = true
				var on := _lines[next].duplicate()
				var beyond := int(_edges[next][1])
				if int(_edges[next][0]) != far:
					on.reverse()
					beyond = int(_edges[next][0])
				_walk(origin, on, beyond, next, stub, seen, walked)
	if went:
		return
	var end := stub[stub.size() - 1]
	var out := (end - stub[stub.size() - 2]).normalized()
	if not _route_nodes.has(far) and _clear(end, out):   # a short dead end: close it where it stops
		_add(origin, end, out, stub)
	else:
		_leave_open(origin, stub)


func _fits(p: Vector2, d: Vector2) -> bool:
	return _event.distance(p, BARRIER_M + 1.0) >= BARRIER_M and _clear(p, d)


## No corner of a barrier facing d at p reaches the event road.
func _clear(p: Vector2, d: Vector2) -> bool:
	var side := Vector2(-d.y, d.x) * half_width
	var clear := half_width + CLEAR_M
	for q: Vector2 in [p, p + side, p - side, p + side + d * DEPTH_M, p - side + d * DEPTH_M]:
		if _event.distance(q, clear + 1.0) < clear:
			return false
	return true


func _add(origin: Vector2i, face: Vector2, dir: Vector2, stub: PackedVector2Array) -> void:
	for i in faces.size():
		if faces[i].distance_to(face) < 2.0:   # two side roads that run together: one barrier closes both
			origins.append(origin)
			return
	origins.append(origin)
	faces.append(face)
	dirs.append(dir)
	_add_stub(stub, faces.size() - 1)


func _leave_open(origin: Vector2i, stub: PackedVector2Array) -> void:
	open_sides.append(origin)
	_add_stub(stub, -1)


func _add_stub(stub: PackedVector2Array, face: int) -> void:
	stubs.append(stub)
	_stub_face.append(face)
	var box := Rect2(stub[0], Vector2.ZERO)
	for p in stub:
		box = box.expand(p)
	_boxes.append(box.grow(half_width))


## The barrier whose wall holds p, or -1.
func barrier_at(p: Vector2) -> int:
	for i in faces.size():
		var rel := p - faces[i]
		var along := rel.dot(dirs[i])
		if along >= 0.0 and along <= DEPTH_M:
			var off := absf(rel.cross(dirs[i]))
			if off <= half_width or (off <= half_width + skirt and _event.distance(p, half_width + 3.0) > half_width + 2.5):
				return i
	return -1


## Out of the barrier i, to the side p is on.
func normal(i: int, p: Vector2) -> Vector2:
	return dirs[i] if (p - faces[i]).dot(dirs[i]) > DEPTH_M * 0.5 else -dirs[i]


## Distance from p to the centre of the nearest side stub (in front of its barrier); INF away from every stub.
func stub_distance(p: Vector2) -> float:
	var best := INF
	for k in stubs.size():
		if not _boxes[k].has_point(p):
			continue
		var f := _stub_face[k]
		if f >= 0 and (p - faces[f]).dot(dirs[f]) > 0.0 and p.distance_squared_to(faces[f]) < 4.0 * half_width * half_width:
			continue   # behind the barrier
		var line := stubs[k]
		for i in range(1, line.size()):
			best = minf(best, p.distance_to(Geometry2D.get_closest_point_to_segment(p, line[i - 1], line[i])))
	return best
