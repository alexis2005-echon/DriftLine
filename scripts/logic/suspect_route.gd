class_name SuspectRoute
extends RefCounted
## Big Rework pages 2 and the free roam plan: the suspect of a hunt picks its way at every junction. It heads away from
## the police, keeps out of dead ends and likes roads it has not used. Always knows the next two junctions, so tools can
## be laid ahead. Numbers: data/police.json -> pursuit.

const LEGS := 3              # the road it is on and two more
const KEEP_BACK_M := 40.0    # of the road just left, kept behind the car

var legs: Array = []         # [road, direction], the first one is the road it is on
var used := {}               # road -> true
var path: PathSamples
var rng := RandomNumberGenerator.new()
var _lines: Array[PackedVector2Array] = []
var _edges: Array = []
var _adj := {}               # node -> roads
var _tail := PackedVector2Array()
var _ends := PackedFloat32Array()   # metres along the path where each leg ends


func setup(def: Dictionary, seed_value: int) -> void:
	rng.seed = seed_value
	var m := MapPack.mpp(def)
	_lines.clear()
	for road: Array in def.roads_px:
		var line := PackedVector2Array()
		for q: Array in road:
			line.append(Vector2(q[0], q[1]) * m)
		_lines.append(line)
	_edges = def.graph.edges
	_adj.clear()
	for k in _edges.size():
		_adj.get_or_add(int(_edges[k][0]), []).append(k)
		if int(_edges[k][1]) != int(_edges[k][0]):
			_adj.get_or_add(int(_edges[k][1]), []).append(k)


func road_count() -> int:
	return _lines.size()


func piece(leg: Array) -> PackedVector2Array:
	var line := _lines[leg[0]].duplicate()
	if leg[1] < 0:
		line.reverse()
	return line


static func length_of(line: PackedVector2Array) -> float:
	var out := 0.0
	for i in range(1, line.size()):
		out += line[i - 1].distance_to(line[i])
	return out


## Where to begin: the suspect on a random road and the police about start_m away on another one, facing it.
## Returns {"suspect": {pos, heading, road, dir}, "police": {pos, heading}}.
func start_spots(start_m: float, spread_m: float) -> Dictionary:
	for attempt in 80:
		var k := rng.randi() % _lines.size()
		if length_of(_lines[k]) < 70.0:
			continue
		var dir := 1 if rng.randf() < 0.5 else -1
		var line := piece([k, dir])
		var at := _along(line, 30.0)
		var spots: Array = []
		for o in _lines.size():
			if o == k:
				continue
			var other := _lines[o]
			for i in range(2, other.size() - 2):
				var d := other[i].distance_to(at.pos)
				if absf(d - start_m) <= spread_m:
					var way := (other[i + 2] - other[i - 2]).normalized()
					if way.dot(at.pos - other[i]) < 0.0:
						way = -way
					spots.append({"pos": other[i], "heading": atan2(way.x, -way.y)})
		if spots.is_empty():
			continue
		return {"suspect": {"pos": at.pos, "heading": at.heading, "road": k, "dir": dir}, "police": spots[rng.randi() % spots.size()]}
	var fall := _along(_lines[0], 30.0)   # a tiny map: the police behind it on the same road
	return {"suspect": {"pos": fall.pos, "heading": fall.heading, "road": 0, "dir": 1}, "police": _along(_lines[0], 0.0)}


static func _along(line: PackedVector2Array, metres: float) -> Dictionary:
	var gone := 0.0
	for i in range(1, line.size()):
		var step := line[i - 1].distance_to(line[i])
		if gone + step >= metres:
			var way := (line[i] - line[i - 1]).normalized()
			return {"pos": line[i - 1] + way * (metres - gone), "heading": atan2(way.x, -way.y)}
		gone += step
	var last := (line[line.size() - 1] - line[line.size() - 2]).normalized()
	return {"pos": line[line.size() - 1], "heading": atan2(last.x, -last.y)}


func end_node(leg: Array) -> int:
	return int(_edges[leg[0]][1 if leg[1] > 0 else 0])


## The road to take after `leg`: never straight back unless it is a dead end. `skip`: a road not to take if there is another.
func next_leg(leg: Array, police: Vector2, skip: int = -1) -> Array:
	var node := end_node(leg)
	var came := piece(leg)
	var here := came[came.size() - 1]
	var heading := (here - came[maxi(came.size() - 4, 0)]).normalized()
	var best: Array = []
	var best_score := -INF
	for o: int in _adj[node]:
		if o == leg[0] or (o == skip and (_adj[node] as Array).size() > 2):
			continue
		var dir := 1 if int(_edges[o][0]) == node else -1
		if int(_edges[o][0]) == int(_edges[o][1]) and rng.randf() < 0.5:
			dir = -1
		var line := piece([o, dir])
		var away := (line[mini(3, line.size() - 1)] - line[0]).normalized()
		var far := line[line.size() - 1]
		var score := clampf((police.distance_to(far) - police.distance_to(here)) / maxf(length_of(line), 1.0), -1.0, 1.0)
		if away.dot((police - here).normalized()) > 0.5 and police.distance_to(here) < 120.0:
			score -= 1.5   # straight at the police
		if (_adj[end_node([o, dir])] as Array).size() == 1:
			score -= 3.0   # dead end
		if not used.has(o):
			score += 0.7
		score += 0.3 * away.dot(heading) + rng.randf() * 1.2
		if score > best_score:
			best_score = score
			best = [o, dir]
	return best if not best.is_empty() else [leg[0], -leg[1]]


## Starts on a road; returns the way ahead.
func begin(road: int, dir: int, police: Vector2) -> PathSamples:
	legs = [[road, dir]]
	used = {road: true}
	_tail = PackedVector2Array()
	_fill(police)
	_rebuild()
	return path


func _fill(police: Vector2) -> void:
	while legs.size() < LEGS:
		var leg := next_leg(legs[legs.size() - 1], police)
		used[leg[0]] = true
		legs.append(leg)


## s: metres the car is along `path`. True when a junction has been passed and there is a new path.
func advance(s: float, police: Vector2) -> bool:
	if legs.size() < 2 or s < _ends[0] + 8.0:
		return false
	var left := piece(legs[0])
	_tail = PackedVector2Array()
	var back := 0.0
	for i in range(left.size() - 1, -1, -1):
		_tail.append(left[i])
		if i < left.size() - 1:
			back += left[i + 1].distance_to(left[i])
		if back >= KEEP_BACK_M:
			break
	_tail.reverse()
	legs.pop_front()
	_fill(police)
	_rebuild()
	return true


## Turns off at a junction before `before_s` (a roadblock stands behind it). False when there is no such junction.
func divert(s: float, before_s: float, police: Vector2) -> bool:
	for i in range(1, legs.size()):
		if _ends[i - 1] < s + 15.0 or _ends[i - 1] > before_s - 8.0:
			continue
		var other := next_leg(legs[i - 1], police, legs[i][0])
		if other[0] == legs[i][0]:
			continue
		legs = legs.slice(0, i)
		legs.append(other)
		used[other[0]] = true
		_fill(police)
		_rebuild()
		return true
	return false


func _rebuild() -> void:
	var pts := _tail.duplicate()
	var total := length_of(pts)
	var ends := PackedFloat32Array()
	for leg: Array in legs:
		var line := piece(leg)
		for i in line.size():
			if not pts.is_empty():
				var d := pts[pts.size() - 1].distance_to(line[i])
				if d < 0.5:
					continue
				total += d
			pts.append(line[i])
		ends.append(total)
	var eased: Array = []
	for p in TrackGen.ease_corners(pts, 20.0, 4.0, 80):
		eased.append([p.x, p.y])
	path = PathSamples.new()
	path.build(eased, 2.0, false)
	_ends = PackedFloat32Array()
	for e in ends:   # rounding the corners makes the way a little shorter
		_ends.append(e * path.length / maxf(total, 1.0))
