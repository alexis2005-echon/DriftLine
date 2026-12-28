class_name LampPlacer
extends RefCounted
## ENV-11: where the street lamps of a track stand (data/street_lamps.json). Pure and deterministic, no scene nodes.
## Each lamp: {pos, y, yaw, side (+1 right of travel), s, path (index into track.roads), road (road centre beside it),
## tangent, head (Vector3), order (0..1, switch-on wave), pole (false where another prop already stands)}.

const CELL := 24.0
const TUNNEL_STEP_M := 8.0
const CORNER_GAP_M := 12.0

var out: Array[Dictionary] = []

var _t: Track
var _cfg: Dictionary
var _rule: Dictionary
var _hw := 7.0
var _segments := {}          # Vector2i -> Array of [a, b] road segments


static func load_config() -> Dictionary:
	return JsonData.load_file("res://data/street_lamps.json")


static func place(track: Track, cfg: Dictionary) -> Array[Dictionary]:
	var lp := LampPlacer.new()
	lp._t = track
	lp._cfg = cfg
	lp._rule = cfg.maps.get(track.map_id, {})
	lp._hw = track.road_width * 0.5
	if lp._rule.is_empty() or track.terrain == null:
		return lp.out
	lp._index_segments()
	match str(lp._rule.type):
		"line":
			lp._line()
		"corners":
			lp._corners()
		"start":
			lp._start()
		"towers":
			lp._towers()
	return lp.out


## Distance beyond the road edge to the first water in direction `dir` from the road point, INF if none within 90 m.
static func water_distance(track: Track, road: Vector2, dir: Vector2) -> float:
	for d in range(5, 91, 5):
		var q := road + dir * (track.road_width * 0.5 + d)
		if track.terrain.in_bounds(q.x, q.y) and track.terrain.is_water(q.x, q.y):
			return float(d)
	return INF


# --- rules ------------------------------------------------------------------

func _line() -> void:
	var every := float(_rule.every_m)
	var sides := str(_rule.sides)
	var sea := 1.0
	for pi: int in _line_order():
		var path: PathSamples = _t.roads[pi]
		var count := maxi(roundi(path.length / every), 1)
		var step := path.length / count if path.closed else every
		if not path.closed:
			count = int(path.length / every) + 1
		var s := step * 0.5 if path.closed else (path.length - (count - 1) * every) * 0.5
		for k in count:
			var i := path.index_at_s(s)
			var side := 1.0
			match sides:
				"alternate":
					side = 1.0 if k % 2 == 0 else -1.0
				"left":
					side = -1.0
				"sea":
					var right := Vector2(-path.tangents[i].y, path.tangents[i].x)
					var to_right := water_distance(_t, path.points[i], right)
					var to_left := water_distance(_t, path.points[i], -right)
					if to_right != to_left:
						sea = 1.0 if to_right < to_left else -1.0
					side = sea
			_try(pi, i, s, side, k, every * 0.6)
			s += step


## The main road first, then the side roads over a bridge, so that a short deck keeps its lamp.
func _line_order() -> Array[int]:
	var order: Array[int] = [0]
	var rest: Array[int] = []
	for pi in range(1, _t.roads.size()):
		var path: PathSamples = _t.roads[pi]
		var crosses := _t.bridges.any(func(br: BridgeSpan) -> bool:
			var mid := br.centre_point(br.length * 0.5)
			return path.points[path.nearest_index(mid, -1)].distance_to(mid) < br.deck_half)
		if crosses:
			order.append(pi)
		else:
			rest.append(pi)
	order.append_array(rest)
	return order


func _corners() -> void:
	var path := _t.main
	var per := int(_rule.per_corner)
	var k := 0
	for c: Dictionary in CornerFinder.find(path, float(_rule.radius_m)):
		for j in per:
			var i := path.wrap_i(int(c.start) + int(float(c.count) * (j + 0.5) / per))
			var outside := -float(c.sign)
			if not _try(0, i, path.s_of(i), outside, k, CORNER_GAP_M):
				_try(0, i, path.s_of(i), -outside, k, CORNER_GAP_M)   # a drop on the outside
			k += 1
	if not bool(_rule.get("tunnel", false)):
		return
	for m: Dictionary in Landmarks.find(_t, JsonData.load_file("res://data/props.json"), JsonData.load_file("res://data/landmarks.json")):
		if str(m.id) != "tunnel_mouth":
			continue
		for d: float in [-TUNNEL_STEP_M, TUNNEL_STEP_M]:
			var s := float(m.s) + d
			for side: float in [-1.0, 1.0]:
				_try(0, path.index_at_s(s), s, side, k, 0.0)
				k += 1


func _start() -> void:
	var path := _t.main
	var every := float(_rule.every_m)
	var d := -float(_rule.before_m)
	var k := 0
	while d <= float(_rule.after_m):
		var s := fposmod(d, path.length) if path.closed else d
		if s >= 0.0:
			_try(0, path.index_at_s(s), s, 1.0 if k % 2 == 0 else -1.0, k, every * 0.6)
		d += every
		k += 1


## Closed Circuit: no new poles, a pool under each light tower that the props already put there.
func _towers() -> void:
	var path := _t.main
	var k := 0
	for p: Dictionary in PropPlacer.place(_t, JsonData.load_file("res://data/props.json"), 1.0):
		if str(p.kit) != "light_tower":
			continue
		var i := path.nearest_index(p.pos, -1)
		var right := Vector2(-path.tangents[i].y, path.tangents[i].x)
		_add(0, i, path.s_of(i), signf((p.pos - path.points[i]).dot(right)), p.pos, k, false)
		k += 1


# --- one lamp ---------------------------------------------------------------

## Places a pole beside path point i if there is room. min_gap: no other lamp's road point closer than this.
func _try(path_i: int, i: int, s: float, side: float, k: int, min_gap: float) -> bool:
	var path: PathSamples = _t.roads[path_i]
	var road := path.points[i]
	for other in out:
		if road.distance_to(other.road) < min_gap:
			return false
	var right := Vector2(-path.tangents[i].y, path.tangents[i].x)
	var pos := road + right * side * (_hw + float(_rule.get("off_m", _cfg.pole_off_m)))
	if not _pole_ok(pos):
		return false
	_add(path_i, i, s, side, pos, k, true)
	return true


func _add(path_i: int, i: int, s: float, side: float, pos: Vector2, k: int, pole: bool) -> void:
	var path: PathSamples = _t.roads[path_i]
	var t := path.tangents[i]
	var toward := -Vector2(-t.y, t.x) * side
	if pole and _t.gutters != null:   # ENV-18: a post beside a gutter stands further back
		var from := pos
		for n in 6:
			if not _t.gutters.blocks(pos):
				break
			pos -= toward * 0.5
		if pos != from and not _pole_ok(pos):
			return   # no room behind the gutter
	var y := _t.height_at(pos)
	var reach := float(_rule.get("head_reach_m", _cfg.head_reach_m))
	var head := Vector3(pos.x + toward.x * reach, y + float(_rule.get("head_y_m", _cfg.head_y_m)), pos.y + toward.y * reach)
	var wave := int(_cfg.wave)
	out.append({"pos": pos, "y": y, "yaw": atan2(toward.x, toward.y), "side": side, "s": s, "path": path_i, "road": path.points[i], "tangent": t, "head": head, "order": float(k % wave) / wave, "pole": pole})


## Off every road, and not in water, a building or a cliff (a bridge deck is always fine).
func _pole_ok(p: Vector2) -> bool:
	if _road_distance(p) < _hw + 0.8 or (_t.surface != null and _t.surface.distance(p) < 0.8):
		return false
	if _t.on_deck(p):
		return true
	var tr := _t.terrain
	if not tr.in_bounds(p.x, p.y) or tr.is_cliff(p.x, p.y):
		return false
	for d: Vector2 in [Vector2.ZERO, Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
		if tr.is_water(p.x + d.x, p.y + d.y) or tr.is_building(p.x + d.x, p.y + d.y):
			return false
	return true


## Every drawn road of the map (MAP-05), plus the event's own (the police network is coarser than the map's).
func _index_segments() -> void:
	for path: PathSamples in _t.roads + _t.world_roads + _t.world_turns:
		var edges := path.count if path.closed else path.count - 1
		for i in edges:
			var a := path.points[i]
			var b := path.points[path.wrap_i(i + 1)]
			var cells := {}
			var n := maxi(ceili(a.distance_to(b) / (CELL * 0.5)), 1)
			for f in n + 1:
				var p := a.lerp(b, float(f) / n)
				cells[Vector2i(floori(p.x / CELL), floori(p.y / CELL))] = true
			for c: Vector2i in cells:
				_segments.get_or_add(c, []).append([a, b])


## Distance to the nearest road line (segments, so the coarse police network counts too), capped at CELL.
func _road_distance(p: Vector2) -> float:
	var best := CELL
	var c := Vector2i(floori(p.x / CELL), floori(p.y / CELL))
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			for seg: Array in _segments.get(Vector2i(c.x + dx, c.y + dz), []):
				best = minf(best, p.distance_to(Geometry2D.get_closest_point_to_segment(p, seg[0], seg[1])))
	return best
