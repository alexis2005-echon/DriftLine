class_name RoadClosures
extends RefCounted
## MAP-06: the barriers of one circuit or sprint. A line of 2 m blocks stands LINE_M from the centre of the event road wherever
## the ground there is paved: every side road, junction corner and second lane is closed, whatever its shape. Parking lots stay
## open. The solid wall is exactly the line of drawn blocks. Pure data: no nodes; the per-tick queries allocate nothing.

const LINE_M := 8.6            # barrier face to the centre of the event road
const CLEAR_M := 7.7           # no block nearer than this to any part of the event road
const PAVED_M := -0.1          # paved ground counts as an opening (the edge itself does not)
const REACH_M := 1.2           # a line runs on until it is this far off the paving, so nothing is left at a kerb or guardrail
const REACH_MAX_M := 6.0
const BLOCK_M := 2.0
const DEPTH_M := 3.0           # room kept behind a face where the blocks are placed
const MIN_DEPTH_M := 0.6       # the drawn block, and the depth of its wall
const STEP_M := 0.25
const START_CLEAR_M := 34.0    # sprint: open road behind the start (the grid and the race camera stand there)
const FINISH_RUN_M := 30.0     # sprint: open road past the finish
const END_LEAST_M := 17.0      # never closer than this, even where the road meets another one first
const END_SEARCH_M := 30.0     # how much farther a sprint end may look for a narrow place to close
const LOT_MARGIN_M := 4.0      # the rounded corners of a lot entrance
const CELL_M := 8.0

var faces := PackedVector2Array()     # middle of each block's face
var dirs := PackedVector2Array()      # unit, away from the race road
var halves := PackedFloat32Array()    # half the width of each block
var depths := PackedFloat32Array()
var event_path := PathSamples.new()   # the event road with the open road behind the start and past the finish
var caps: Array[Vector2] = []         # where a sprint's road is closed across its full width

var _surface: RoadSurface
var _event := RoadIndex.new()         # event_path
var _main := RoadIndex.new()          # the race road alone
var _grid := {}                       # cell -> PackedInt32Array of blocks


static func build(main: PathSamples, surface: RoadSurface, world: Array[PathSamples]) -> RoadClosures:
	if surface == null:
		return null
	var c := RoadClosures.new()
	c._surface = surface
	c._build(main, world)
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


## True in a parking lot beside the road, or in its entrance.
static func in_lot(surface: RoadSurface, p: Vector2) -> bool:
	for l in surface.lots:
		var rel: Vector2 = p - l.c
		var along := rel.dot(l.u)
		if along >= 0.0 and along <= float(l.d) + 1.0 and absf(rel.cross(l.u)) <= float(l.w) * 0.5 + LOT_MARGIN_M:
			return true
	return false


func _build(main: PathSamples, world: Array[PathSamples]) -> void:
	var pts := main.points.duplicate()
	var ends: Array[Dictionary] = []
	if not main.closed:
		var behind := _run_off(main, true, world)
		var past := _run_off(main, false, world)
		ends = [behind, past]
		var back: PackedVector2Array = behind.points.duplicate()
		back.reverse()
		pts = back + pts + (past.points as PackedVector2Array)
	event_path.from_points(pts, main.closed)
	_event.add([event_path])
	_main.add([main])
	for side: float in [-1.0, 1.0]:
		_walk_side(side)
	for e in ends:
		if e.cap:
			_cap(e.points[e.points.size() - 1], e.dir)


## The road that goes on behind the start (or past the finish): {points, dir, cap}. It ends where the road is closed: by our
## own barrier (cap), by a ROAD CLOSED exit, or because the paving or the road network ends.
func _run_off(main: PathSamples, at_start: bool, world: Array[PathSamples]) -> Dictionary:
	var p := main.points[0 if at_start else main.count - 1]
	var d := -main.tangents[0] if at_start else main.tangents[main.count - 1]
	var rest := RoadIndex.new()   # the route away from this end: the run-off never joins it
	var far := PackedVector2Array()
	for i in main.count:
		var s := i * main.ds
		if (s if at_start else main.length - s) > START_CLEAR_M:
			far.append(main.points[i])
	rest.add_points(far)
	var least := START_CLEAR_M if at_start else FINISH_RUN_M
	var line := _road_from(p, d, least + END_SEARCH_M, world)
	var walked := 0.0
	var best := -1
	var best_w := INF
	var early := -1   # the last narrow place before `least`, for a road that meets another one sooner
	var ended := false
	var last := p
	for i in line.size():
		var q := line[i]
		walked += q.distance_to(last)
		if q.distance_to(last) > 0.01:
			d = (q - last).normalized()
		last = q
		for e in _surface.exits:
			if q.distance_to(e.at) < LINE_M or _surface.exit_at(q) >= 0:
				return {"points": line.slice(0, i + 1), "dir": d, "cap": false}
		if _surface.distance(q) >= 0.0:
			ended = true
			line = line.slice(0, i)
			break
		if rest.distance(q, LINE_M + DEPTH_M + 2.0) < LINE_M + DEPTH_M + 0.5:   # the road joins the route again: close it before that
			break
		if walked >= END_LEAST_M:
			var w := _reach(q, d.orthogonal(), rest) + _reach(q, -d.orthogonal(), rest)
			var narrow := w < (LINE_M + 1.5) * 2.0
			if walked < least:
				if w < LINE_M * 4.0:
					early = i
			elif w < best_w - 0.5:
				best_w = w
				best = i
			if narrow and walked >= least:
				break
	if early >= 0 and best_w > (LINE_M + 1.5) * 2.0:
		best = early
	if best < 0 or (ended and best == early):
		return {"points": line, "dir": d, "cap": false}
	var before := line[best - 1] if best > 0 else p
	return {"points": line.slice(0, best + 1), "dir": (line[best] - before).normalized(), "cap": true}


## Samples of the map's roads from p on in direction d; at a junction the straightest road goes on.
func _road_from(p: Vector2, d: Vector2, length: float, world: Array[PathSamples]) -> PackedVector2Array:
	var out := PackedVector2Array()
	var road: PathSamples
	var i := 0
	var best := INF
	for w in world:
		if not w.near_bounds(p, 12.0):
			continue
		var k := w.nearest_index(p, -1)
		var cost := w.points[k].distance_to(p) + (1.0 - absf(w.tangents[k].dot(d))) * 20.0
		if cost < best:
			best = cost
			road = w
			i = k
	var gone := 0.0
	while road != null and gone < length:
		var dir := 1 if road.tangents[i].dot(d) >= 0.0 else -1
		while i >= 0 and i < road.count and gone < length:
			var q := road.points[i]
			var from := out[out.size() - 1] if not out.is_empty() else p
			if (q - from).dot(d) > 0.5:
				gone += q.distance_to(from)
				d = (q - from).normalized()
				out.append(q)
			i += dir
		var here := out[out.size() - 1] if not out.is_empty() else p
		var next: PathSamples
		var align := 0.3
		for w in world:
			if w == road:
				continue
			for at: int in [0, w.count - 1]:
				var t := w.tangents[at] * (1.0 if at == 0 else -1.0)
				if w.points[at].distance_to(here) < 4.0 and t.dot(d) > align:
					align = t.dot(d)
					next = w
					i = at
		road = next
	return out


## Metres from q along n to the edge of the paving (and a little past it), stopping short of the rest of the route.
func _reach(q: Vector2, n: Vector2, rest: RoadIndex = null) -> float:
	var r := 0.0
	while r < 40.0:
		var p := q + n * (r + STEP_M)
		if _surface.distance(p) >= REACH_M or (rest if rest != null else _event).distance(p, CLEAR_M + 1.0) < CLEAR_M and r > LINE_M:
			break
		r += STEP_M
	return r


## The line of blocks on one side of the event road.
func _walk_side(side: float) -> void:
	var path := event_path
	var at := PackedVector2Array()       # the line LINE_M beside the road, every STEP_M
	var out := PackedVector2Array()
	var state := PackedByteArray()       # 0 no block here, 1 only to finish a line, 2 an opening
	for i in (path.count if path.closed else path.count - 1):
		var j := path.wrap_i(i + 1)
		var na := path.right_of(i) * side
		var nb := path.right_of(j) * side
		var a := path.points[i] + na * LINE_M
		var b := path.points[j] + nb * LINE_M
		if (b - a).dot(path.tangents[i]) <= 0.0:
			at.append(a)   # folded over on the inside of a tight bend
			out.append(na)
			state.append(0)
			continue
		var n := maxi(ceili(a.distance_to(b) / STEP_M), 1)
		for k in n:
			var p := a.lerp(b, float(k) / n)
			at.append(p)
			out.append(na.lerp(nb, float(k) / n).normalized())
			var sd := _surface.distance(p)
			if sd >= REACH_M or in_lot(_surface, p) or _event.distance(p, CLEAR_M + 1.0) < CLEAR_M:
				state.append(0)
			else:
				state.append(2 if sd < PAVED_M else 1)
	var total := at.size()
	var first := 0   # on a loop, start where no line stands
	if path.closed:
		while first < total and state[first] != 0:
			first += 1
	var more := roundi(REACH_MAX_M / STEP_M)
	var i := 0
	while i < total:
		if state[(first + i) % total] != 2:
			i += 1
			continue
		var from := i
		while from > 0 and i - from < more and state[(first + from - 1) % total] != 0:
			from -= 1
		var to := i
		var tail := 0   # steps since the last opening: a short kerb between two openings is closed too
		while to + 1 < total and tail < more and state[(first + to + 1) % total] != 0:
			to += 1
			tail = 0 if state[(first + to) % total] == 2 else tail + 1
		_line(at, out, first + from, first + to)
		i = to + 1


## Blocks end to end from sample a to sample b of a side line.
func _line(at: PackedVector2Array, out: PackedVector2Array, a: int, b: int) -> void:
	var total := at.size()
	var length := 0.0
	for k in range(a, b):
		length += at[k % total].distance_to(at[(k + 1) % total])
	var blocks := maxi(roundi(length / BLOCK_M), 1)
	var width := length / blocks
	if width < 0.5:
		return
	var gone := 0.0
	var made := 0
	for k in range(a, b):
		var step := at[k % total].distance_to(at[(k + 1) % total])
		while made < blocks and gone + step >= width * (made + 0.5):
			var f := (width * (made + 0.5) - gone) / maxf(step, 0.001)
			_add(at[k % total].lerp(at[(k + 1) % total], f), out[k % total], width * 0.5)
			made += 1
		gone += step


## Closes the whole paved width at q, seen along d.
func _cap(q: Vector2, d: Vector2) -> void:
	var n := d.orthogonal()
	var left := _reach(q, n)
	var right := _reach(q, -n)
	var blocks := maxi(roundi((left + right) / BLOCK_M), 1)
	var width := (left + right) / blocks
	for k in blocks:
		_add(q + n * (left - width * (k + 0.5)), d, width * 0.5, _main)
	caps.append(q)


func _add(face: Vector2, dir: Vector2, half: float, keep_off: RoadIndex = _event) -> void:
	var depth := MIN_DEPTH_M   # only as deep as the drawn block: nothing solid is ever unseen (the body sweep stops fast cars)
	var across := dir.orthogonal() * half
	var id := faces.size()
	faces.append(face)
	dirs.append(dir)
	halves.append(half)
	depths.append(depth)
	var box := Rect2(face, Vector2.ZERO).expand(face + across).expand(face - across).expand(face + dir * depth + across).expand(face + dir * depth - across)
	for x in range(floori(box.position.x / CELL_M), floori(box.end.x / CELL_M) + 1):
		for y in range(floori(box.position.y / CELL_M), floori(box.end.y / CELL_M) + 1):
			var here: PackedInt32Array = _grid.get(_cell(x, y), PackedInt32Array())
			here.append(id)
			_grid[_cell(x, y)] = here


static func _cell(x: int, y: int) -> int:
	return x * 100003 + y


## The block whose wall holds p, or -1.
func near(p: Vector2, r: float) -> bool:
	for x in range(floori((p.x - r) / CELL_M), floori((p.x + r) / CELL_M) + 1):
		for y in range(floori((p.y - r) / CELL_M), floori((p.y + r) / CELL_M) + 1):
			if _grid.has(_cell(x, y)):
				return true
	return false


func barrier_at(p: Vector2) -> int:
	var key := _cell(floori(p.x / CELL_M), floori(p.y / CELL_M))
	if not _grid.has(key):
		return -1
	for i: int in _grid[key]:
		var rel := p - faces[i]
		var along := rel.dot(dirs[i])
		if along >= 0.0 and along <= depths[i] and absf(rel.cross(dirs[i])) <= halves[i] + along * 0.1:   # blocks fan out on a bend
			return i
	return -1


## Out of the block i by the shortest way: its front (nobody drives behind it) or an end that no other block stands against.
func normal(i: int, p: Vector2) -> Vector2:
	var rel := p - faces[i]
	var along := rel.dot(dirs[i])
	var out := -dirs[i]
	var across := dirs[i].orthogonal() * (1.0 if rel.dot(dirs[i].orthogonal()) >= 0.0 else -1.0)
	var to_end := halves[i] + along * 0.1 - rel.dot(across)
	if to_end < minf(along, depths[i] - along) and barrier_at(p + across * (to_end + 0.2)) < 0:
		return across
	return out


## True when something `size` metres across at p touches a block, or stands behind one seen from the event road.
func hides(p: Vector2, size: float) -> bool:
	var road := event_path.points[event_path.nearest_index(p, -1)]
	for i in faces.size():
		if faces[i].distance_squared_to(p) > 900.0:
			continue
		var rel := p - faces[i]
		var along := rel.dot(dirs[i])
		if along > -size and along < depths[i] + size and absf(rel.cross(dirs[i])) < halves[i] + size:
			return true
		var across := dirs[i].orthogonal() * halves[i]
		if Geometry2D.segment_intersects_segment(road, p, faces[i] - across, faces[i] + across) != null:
			return true
	return false
