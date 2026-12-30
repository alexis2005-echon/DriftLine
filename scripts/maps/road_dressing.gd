class_name RoadDressing
extends RefCounted
## ENV-02: dresses a Track's roads. Everything flat (run-off strips, tyre-wear lanes or ruts, curbs on sharp corners,
## tyre walls) goes into the chunked road mesh and belongs to the map (build_world: every road, so it is the same for
## every event). Standing furniture (chevron boards, checkpoint gates, start/finish gantry, cones) belongs to the event
## (build_event) and is chunk-free MultiMeshes, one per kind. Corner furniture comes from curvature (CornerFinder).
## Nothing here changes collision or the AI line.
## Settings: data/dressing.json (default plus per map).

const POST_COLOR := Color(0.16, 0.17, 0.2)
const BLOCK_HALF_DEPTH := 0.3
const ROAD_TOP := 0.19   # the drawn road surface above the ground (Track.ROAD_Y + ROAD_LIFT)
const SMACK_KITS := {"Cones": "cone", "ChevronBoards": "chevron_board"}

static var _mesh_cache := {}

var _t: Track
var _cfg: Dictionary
var _hw := 7.0
var corners: Array[Dictionary] = []   # the event route's corners (boards)
var world_corners: Array = []         # [PathSamples, corner] over every road and turn of the map (curbs, tyre walls)
var _role := 4.0
var stats := {"crosswalks": 0, "trap_quads": 0, "corners": 0, "curb_corners": 0, "chevrons": 0, "gates": 0, "cones": 0, "runoff_quads": 0, "lane_quads": 0, "tyre_wall_m": 0.0, "multimeshes": 0, "barriers": 0, "junction_boards": 0}
var placed := {}                      # name -> [Transform3D] of the standing furniture (the headless renderer keeps none)
var _event_index := RoadIndex.new()   # the event road, for "no board on it"


## data/dressing.json merged for a map (runoff is merged key by key).
static func settings_for(all: Dictionary, map_id: String) -> Dictionary:
	var d: Dictionary = (all.get("default", {}) as Dictionary).duplicate(true)
	var m: Dictionary = all.get("maps", {}).get(map_id, {})
	for k: String in m:
		if typeof(m[k]) == TYPE_DICTIONARY and d.has(k) and typeof(d[k]) == TYPE_DICTIONARY:
			d[k].merge(m[k], true)
		else:
			d[k] = m[k]
	d["runoff_colors"] = all.get("runoff_colors", {})
	return d


static func load_settings(map_id: String) -> Dictionary:
	return settings_for(JsonData.load_file("res://data/dressing.json"), map_id)


## Road base colour: asphalt or the dirt / gravel of Dirt Rally.
static func road_color(cfg: Dictionary, surface: String) -> Color:
	return Color.html(str(cfg.road_asphalt if surface == "asphalt" else cfg.road_dirt))


## s (m) of the chevron board that warns of a corner: lead_m before its start. -1 when there is no room (open route).
static func chevron_s(path: PathSamples, corner: Dictionary, lead_m: float) -> float:
	var s: float = float(corner.s_start) - lead_m
	if path.closed:
		return fposmod(s, path.length)
	return s if s >= 0.0 else -1.0


func setup(track: Track) -> void:
	_t = track
	_hw = track.road_width * 0.5
	_cfg = load_settings(track.map_id)
	corners = CornerFinder.find(track.main, float(_cfg.corner_radius_m), float(_cfg.merge_gap_m), float(_cfg.min_corner_len_m))
	stats.corners = corners.size()
	_event_index = RoadIndex.new()
	_event_index.add([track.main])
	world_corners.clear()
	for path: PathSamples in track.world_roads + track.world_turns:
		for c in CornerFinder.find(path, float(_cfg.corner_radius_m), float(_cfg.merge_gap_m), float(_cfg.min_corner_len_m)):
			world_corners.append([path, c])


## Flat dressing of every road of the map.
func build_world(out: ChunkedSurface, y_base: float) -> void:
	if _t.surface != null:   # MAP-09: shoulder, kerbs, lines and crossings are part of the map's road surface
		stats.curb_corners = int(_t.surface.stats.kerb_corners)
		stats.crosswalks = int(_t.surface.stats.crosswalks)
		stats.trap_quads = int(_t.surface.stats.trap_m2)
		if bool(_cfg.tyre_walls):
			_tyre_walls(out)
		return
	_role = 4.0
	await _runoff(out)
	if LoadPacer.due():
		await LoadPacer.frame()
	_corner_runoff(out)
	if LoadPacer.due():
		await LoadPacer.frame()
	_role = 2.0
	_lanes(out, y_base)
	if LoadPacer.due():
		await LoadPacer.frame()
	_role = 1.0
	_crosswalks(out)
	if LoadPacer.due():
		await LoadPacer.frame()
	_role = 3.0
	_curbs(out)
	if LoadPacer.due():
		await LoadPacer.frame()
	if bool(_cfg.tyre_walls):
		_tyre_walls(out)


## Standing furniture of this event.
func build_event() -> Dictionary:
	_barriers()
	_chevrons()
	if bool(_cfg.gates):
		_gates()
	return stats


# --- helpers -------------------------------------------------------------------------------------

func _pt(path: PathSamples, i: int, off: float, y: float) -> Vector3:
	var t := path.tangents[i]
	var p := path.points[i] + Vector2(-t.y, t.x) * off
	return Vector3(p.x, y + _t.height_at(p), p.y)


func _on_water(path: PathSamples, i: int, off: float) -> bool:
	if _t.terrain == null:
		return false
	var t := path.tangents[i]
	var p := path.points[i] + Vector2(-t.y, t.x) * off
	return _t.at_railing(p) or _t.terrain.is_water(p.x, p.y)


func _in_a_road(path: PathSamples, i: int, off: float, clear_m: float) -> bool:
	var t := path.tangents[i]
	return _t.road_index.distance(path.points[i] + Vector2(-t.y, t.x) * off, clear_m + 1.0) < clear_m


## UV = (role, lateral) for road.gdshader: role 1 paint, 2 wear lane, 3 curb, 4 run-off, 5 neutral; lateral is -1..1 across the road.
func _quad(out: ChunkedSurface, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color, lat_a: float = 0.0, lat_b: float = 0.0) -> void:
	var st := out.at(a)
	var verts: Array[Vector3] = [a, b, c, b, d, c]
	var lats: Array[float] = [lat_a, lat_b, lat_a, lat_b, lat_b, lat_a]
	# clockwise from above, whichever side of the road the strip is on (see Track._quad)
	var order := PackedInt32Array([0, 1, 2, 3, 4, 5]) if (b - a).cross(c - a).y < 0.0 else PackedInt32Array([0, 2, 1, 3, 5, 4])
	for k in order:
		st.set_color(col)
		st.set_uv(Vector2(_role, lats[k]))
		st.set_normal(Vector3.UP)
		st.add_vertex(verts[k])


func _wall_quad(out: ChunkedSurface, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	var st := out.at(a)
	var n := (b - a).cross(c - a).normalized()
	for v: Vector3 in [a, b, c, b, d, c]:
		st.set_color(col)
		st.set_uv(Vector2(5.0, 0.0))
		st.set_normal(n)
		st.add_vertex(v)


## Strip between two lateral offsets along samples i0..i1 (inclusive of the segment i1-1 -> i1), optional alternating colours.
## clear_m > 0 leaves out pieces that would lie inside another road (curbs and traps at a junction).
func _band(out: ChunkedSurface, path: PathSamples, i0: int, i1: int, off_a: float, off_b: float, y: float, col_a: Color, col_b: Color = Color(0, 0, 0, 0), block: int = 0, skip_water: bool = false, clear_m: float = 0.0) -> int:
	var n := 0
	for i in range(i0, i1):
		var a := path.wrap_i(i)
		var b := path.wrap_i(i + 1)
		if skip_water and (_on_water(path, a, off_b) or _on_water(path, b, off_b)):
			continue
		if clear_m > 0.0 and (_in_a_road(path, a, off_b, clear_m) or _in_a_road(path, a, (off_a + off_b) * 0.5, clear_m)):
			continue
		var col := col_a
		if block > 0 and (i / block) % 2 == 1:
			col = col_b
		_quad(out, _pt(path, a, off_a, y), _pt(path, a, off_b, y), _pt(path, b, off_a, y), _pt(path, b, off_b, y), col, off_a / _hw, off_b / _hw)
		n += 1
	return n


# --- flat dressing ---------------------------------------------------------------------------------

func _runoff(out: ChunkedSurface) -> void:
	var ro: Dictionary = _cfg.runoff
	var col := Color.html(str(_cfg.runoff_colors.get(str(ro.type), "#4E7A3A")))
	var w := float(ro.width_m)
	for path in _t.world_roads:
		if LoadPacer.due():
			await LoadPacer.frame()
		var edges := path.count if path.closed else path.count - 1
		for side in [-1.0, 1.0]:
			stats.runoff_quads += _band(out, path, 0, edges, side * _hw, side * (_hw + w), 0.045, col, Color(), 0, true, _hw)


## A different run-off strip on the outside of every sharp corner: the Closed Circuit's gravel traps.
func _corner_runoff(out: ChunkedSurface) -> void:
	if not _cfg.has("corner_runoff"):
		return
	var cr: Dictionary = _cfg.corner_runoff
	var col := Color.html(str(_cfg.runoff_colors.get(str(cr.type), "#8C877C")))
	var w := float(cr.width_m)
	for pc: Array in world_corners:
		var path: PathSamples = pc[0]
		var c: Dictionary = pc[1]
		var side: float = -float(c.sign)
		var i0: int = int(c.start) - 3
		var i1: int = int(c.start) + int(c.count) + 3
		if not path.closed:
			i0 = maxi(i0, 0)
			i1 = mini(i1, path.count - 1)
		stats.trap_quads += _band(out, path, i0, i1, side * _hw, side * (_hw + w), 0.052, col, Color(), 0, true, _hw)

## Zebra crossings on straight stretches (City): bars run along the road, side by side across it. Flat road paint.
func _crosswalks(out: ChunkedSurface) -> void:
	var cw: Variant = _cfg.get("crosswalks")
	if typeof(cw) != TYPE_DICTIONARY:
		return
	var col := Color.html(str(cw.colour))
	var step := float(cw.bar_m) + float(cw.gap_m)
	var s := float(cw.every_m) * 0.5   # running distance over all roads, so short roads get their share
	for path: PathSamples in _t.world_roads:
		var len_n := maxi(roundi(float(cw.len_m) / path.ds), 1)
		while s < path.length - 24.0:
			var i0 := path.index_at_s(s)
			var ok := s > 24.0   # not in a junction
			for d in range(-10, len_n + 10, 2):   # straight over the crossing and a little either side
				if absf(path.kappas[path.wrap_i(i0 + d)]) > float(cw.max_curvature):
					ok = false
					break
			if ok and _on_water(path, i0, 0.0):
				ok = false
			if ok:
				var off := -_hw + 1.0
				while off + float(cw.bar_m) < _hw - 1.0:
					_band(out, path, i0, i0 + len_n, off, off + float(cw.bar_m), 0.095, col)
					off += step
				stats.crosswalks += 1
			s += float(cw.every_m)
		s = maxf(s - path.length, 0.0)

func _lanes(out: ChunkedSurface, _y_base: float) -> void:
	var asphalt := _t.road_surface == "asphalt"
	var base := road_color(_cfg, _t.road_surface)
	var col: Color
	var centre: float
	var width: float
	if asphalt:
		col = Color(base.r * float(_cfg.lane_asphalt_mult), base.g * float(_cfg.lane_asphalt_mult), base.b * float(_cfg.lane_asphalt_mult))
		centre = _hw * 0.32
		width = 0.9
	else:
		col = Color.html(str(_cfg.lane_dirt))   # the darker driven line of a gravel road
		centre = 1.25
		width = 1.0
	for path in _t.world_roads:
		var edges := path.count if path.closed else path.count - 1
		for side in [-1.0, 1.0]:
			stats.lane_quads += _band(out, path, 0, edges, side * (centre - width * 0.5), side * (centre + width * 0.5), 0.065, col)


func _curbs(out: ChunkedSurface) -> void:
	var a := Color.html(str(_cfg.curb_a))
	var b := Color.html(str(_cfg.curb_b))
	var cw := float(_cfg.curb_width_m)
	var pad := 2
	for pc: Array in world_corners:
		var path: PathSamples = pc[0]
		var c: Dictionary = pc[1]
		var block := maxi(roundi(float(_cfg.curb_block_m) / path.ds), 1)
		var edge_i0: int = int(c.start) - pad
		var edge_i1: int = int(c.start) + int(c.count) - 1 + pad
		if not path.closed:
			edge_i0 = maxi(edge_i0, 0)
			edge_i1 = mini(edge_i1, path.count - 1)
		for side in [-int(c.sign), int(c.sign)]:   # outside edge first, then the inside (apex) edge
			var off_a: float = side * (_hw - 0.1)
			var off_b: float = side * (_hw - 0.1 + cw)
			_band(out, path, edge_i0, edge_i1, off_a, off_b, 0.09, a, b, block, false, _hw - 0.6)
		stats.curb_corners += 1

func _tyre_walls(out: ChunkedSurface) -> void:
	var dark := Color(0.08, 0.08, 0.09)
	var red := Color.html(str(_cfg.curb_a))
	var white := Color.html(str(_cfg.curb_b))
	var off: float = _hw + _t.guardrail_offset + 0.6   # just behind the invisible wall
	for pc: Array in world_corners:
		var path: PathSamples = pc[0]
		var c: Dictionary = pc[1]
		var block := maxi(roundi(1.6 / path.ds), 1)
		var side_sign := -float(c.sign)
		var side: float = side_sign * off   # outside of the bend
		var i0: int = int(c.start) - 4
		var i1: int = int(c.start) + int(c.count) + 3
		if not path.closed:
			i0 = maxi(i0, 0)
			i1 = mini(i1, path.count - 1)
		for i in range(i0, i1):
			var a := path.wrap_i(i)
			var b := path.wrap_i(i + 1)
			if _in_a_road(path, a, side, off - 0.8):
				continue
			if _t.surface != null and _t.surface.distance(path.points[a] + Vector2(-path.tangents[a].y, path.tangents[a].x) * side) < 2.0:
				continue
			var k := (i / block) % 2
			var top_col := white if k == 0 else red
			var bulge := 0.22 * (1.0 if i % 2 == 0 else -0.35) * side_sign
			var a0 := _pt(path, a, side + bulge, 0.0)
			var b0 := _pt(path, b, side + bulge * 0.5, 0.0)
			_wall_quad(out, a0, a0 + Vector3(0, 0.72, 0), b0, b0 + Vector3(0, 0.72, 0), dark if i % 2 == 0 else dark.lightened(0.06))
			_wall_quad(out, a0 + Vector3(0, 0.72, 0), a0 + Vector3(0, 1.15, 0), b0 + Vector3(0, 0.72, 0), b0 + Vector3(0, 1.15, 0), top_col)
			_quad(out, _pt(path, a, side + bulge, 1.15), _pt(path, a, side + side_sign * 0.55, 1.15),
				_pt(path, b, side + bulge * 0.5, 1.15), _pt(path, b, side + side_sign * 0.55, 1.15), top_col.darkened(0.14))
			stats.tyre_wall_m += path.ds

# --- standing furniture --------------------------------------------------------------------------------

func _mm(mesh: Mesh, items: Array, mm_name: String) -> void:
	placed[mm_name] = items
	if items.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = items.size()
	for i in items.size():
		mm.set_instance_transform(i, items[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = mm_name
	mmi.multimesh = mm
	mmi.material_override = MeshBuilder.material()
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_t.event_root.add_child(mmi)
	stats.multimeshes += 1
	if SMACK_KITS.has(mm_name):
		_smackable(str(SMACK_KITS[mm_name]), mm, mmi.material_override, items)


## Gate cones and corner arrow boards can be knocked over (data/smackables.json, light).
func _smackable(kit: String, mm: MultiMesh, mat: Material, items: Array) -> void:
	if _t.smacks == null:
		return
	var box := mm.mesh.get_aabb()
	for i in items.size():
		var xf: Transform3D = items[i]
		var yaw := atan2(xf.basis.z.x, xf.basis.z.z)   # from +Z: a mirrored board keeps its heading
		var id := _t.smacks.add_kit(kit, Vector2(xf.origin.x, xf.origin.z), xf.origin.y, yaw, xf.basis.y.length(), box)
		_t.smacks.draws(id, mm, i, mat, xf)


static func _cached(key: String, builder: Callable) -> Mesh:
	if not _mesh_cache.has(key):
		_mesh_cache[key] = builder.call()
	return _mesh_cache[key]


## Chevron board: dark post, yellow plate with an accent border and two black chevrons pointing +X (a right turn).
## Faces +Z, origin on the ground. Mirror it with scale.x = -1 for a left turn.
static func chevron_mesh(accent: Color) -> ArrayMesh:
	var mb := MeshBuilder.new()
	mb.box(Vector3(0, 1.15, -0.05), Vector3(0.2, 2.3, 0.2), POST_COLOR)
	mb.box(Vector3(0, 2.6, 0), Vector3(3.4, 2.2, 0.12), accent.darkened(0.2))                # border / back
	mb.box(Vector3(0, 2.6, 0.02), Vector3(3.1, 1.9, 0.12), Color(1.0, 0.82, 0.10))          # plate
	var z := 0.09
	var ink := Color(0.05, 0.05, 0.06)
	for dx in [-0.55, 0.6]:
		var A := Vector3(-0.7 + dx, 3.35, z)
		var B := Vector3(-0.2 + dx, 3.35, z)
		var C := Vector3(0.55 + dx, 2.6, z)
		var D := Vector3(-0.2 + dx, 1.85, z)
		var E := Vector3(-0.7 + dx, 1.85, z)
		var F := Vector3(0.05 + dx, 2.6, z)
		mb.quad(A, B, C, F, ink)
		mb.quad(F, C, D, E, ink)
	return mb.commit(0.25)


static func cone_mesh() -> ArrayMesh:
	var mb := MeshBuilder.new()
	mb.prism(0, 0, 0.0, 0.55, 0.26, 0.1, 6, Color(1.0, 0.45, 0.08))
	mb.prism(0, 0, 0.55, 0.15, 0.1, 0.07, 6, Color(0.95, 0.95, 0.95))
	return mb.commit(0.3)


func _basis_at(path: PathSamples, i: int) -> Basis:
	var t := path.tangents[i]
	return Basis.looking_at(Vector3(t.x, 0.0, t.y), Vector3.UP)   # -Z along the road, +X to the right


func _chevrons() -> void:
	var accent := EnvPreset.get_preset(EnvPreset.load_config(), _t.map_id, false).get("accent", Color(0.85, 0.27, 0.23)) as Color
	var scale := float(_cfg.chevron_scale)
	var items: Array = []
	var path := _t.main
	for c in corners:
		var s := chevron_s(path, c, float(_cfg.chevron_lead_m))
		if s < 0.0:
			continue
		var i := path.index_at_s(s)
		var side: float = -float(c.sign)   # outside of the bend
		var p := _verge(path, i, side, 3.4 * scale)
		if p != Vector3.INF and not (_on_event_road(p) or _t.at_railing(Vector2(p.x, p.z))):   # MAP-07: no furniture on a bridge
			items.append(_board(path, i, p, float(c.sign), scale))
	for turn: Array in junction_turns():   # MAP-06: a board on the outside of each turn at a junction
		var i: int = turn[0]
		var turn_sign: float = turn[1]
		var p := _verge(path, i, -turn_sign, 3.4 * scale)
		if p == Vector3.INF or _on_event_road(p) or _t.at_railing(Vector2(p.x, p.z)) or items.any(func(t: Transform3D) -> bool: return t.origin.distance_to(p) < 10.0):
			continue
		items.append(_board(path, path.wrap_i(i - roundi(6.0 / path.ds)) if path.closed else maxi(i - roundi(6.0 / path.ds), 0), p, turn_sign, scale))
		stats.junction_boards += 1
	var mesh := _cached("chevron_%s" % accent.to_html(false), func() -> Mesh: return chevron_mesh(accent))
	_mm(mesh, items, "ChevronBoards")
	stats.chevrons = items.size()


# looking_at points -Z along the road, so +Z (the board face) already faces the oncoming car and +X is the driver's right
func _board(path: PathSamples, i: int, p: Vector3, turn_sign: float, scale: float) -> Transform3D:
	var flip := -1.0 if turn_sign < 0.0 else 1.0
	return Transform3D(_basis_at(path, i) * Basis.from_scale(Vector3(scale * flip, scale, scale)), p)


## The first spot beside sample i, `gap` metres off the road, that is not on other paved ground; INF when there is none.
func _verge(path: PathSamples, i: int, side: float, gap: float) -> Vector3:
	var p := _pt(path, i, side * (_hw + gap), 0.0)
	if _t.surface == null:
		return p
	for k in 12:
		if _t.surface.distance(Vector2(p.x, p.z)) >= minf(gap, 3.0) and not _hidden(p, 1.7 * float(_cfg.chevron_scale)):
			return p
		p = _pt(path, i, side * (_hw + gap + k + 1.0), 0.0)
	return Vector3.INF


func _on_event_road(p: Vector3) -> bool:
	return _event_index.distance(Vector2(p.x, p.z), _hw + 1.0) < _hw + 0.5


## [sample index of the event road, +1 right / -1 left] wherever the route turns at a junction of the map.
func junction_turns() -> Array:
	var out: Array = []
	if _t.closures == null:
		return out
	var path := _t.main
	var rdef := MapPack.route_def(_t.map_def, _t.track_id.get_slice(":", 1))
	var m := MapPack.mpp(_t.map_def)
	var reach := roundi(20.0 / path.ds)
	var seen := {}
	for node in RoadClosures.route_nodes(_t.map_def, rdef):
		if seen.has(node):
			continue
		seen[node] = true
		var c := Vector2(_t.map_def.graph.nodes[node][0], _t.map_def.graph.nodes[node][1]) * m
		var i := path.nearest_index(c, -1)
		if path.points[i].distance_to(c) > 30.0 or (not path.closed and (i < reach or i >= path.count - reach)):
			continue
		var turn := path.tangents[path.wrap_i(i - reach)].angle_to(path.tangents[path.wrap_i(i + reach)])
		if absf(turn) > deg_to_rad(35.0):
			out.append([i, signf(turn)])
	return out


## MAP-06: the red and white blocks that close the side roads: each is exactly the front of its piece of wall.
func _barriers() -> void:
	if _t.closures == null:
		return
	var c := _t.closures
	var red: Array = []
	var white: Array = []
	for b in c.faces.size():
		var d := c.dirs[b]
		var q := c.faces[b] + d * BLOCK_HALF_DEPTH
		var basis := Basis.looking_at(Vector3(d.x, 0.0, d.y), Vector3.UP) * Basis.from_scale(Vector3(c.halves[b], 1.0, 1.0))
		(red if b % 2 == 0 else white).append(Transform3D(basis, Vector3(q.x, ROAD_TOP + _t.height_at(q), q.y)))
	_mm(_cached("barrier_red", func() -> Mesh: return barrier_mesh(Color.html(str(_cfg.curb_a)))), red, "SideBarriersRed")
	_mm(_cached("barrier_white", func() -> Mesh: return barrier_mesh(Color.html(str(_cfg.curb_b)))), white, "SideBarriersWhite")
	stats.barriers = c.faces.size()


## True when a board, cone or post at p would stand in or behind a barrier.
func _hidden(p: Vector3, size: float) -> bool:
	return _t.closures != null and _t.closures.hides(Vector2(p.x, p.z), size)


static func barrier_mesh(col: Color) -> ArrayMesh:
	var mb := MeshBuilder.new()
	mb.jersey(Vector3.ZERO, 1.96, 1.2, 0.62, 0.24, col, col.lightened(0.32))
	return mb.commit(0.3, true)


func _gates() -> void:
	var path := _t.main
	var gates: Array[Dictionary] = []
	var cone_items: Array = []
	var finish_s: Array[float] = [0.0]
	if not path.closed:
		finish_s.append(path.length - 6.0)
	for s in _t.checkpoints_s:
		if not finish_s.any(func(f: float) -> bool: return absf(f - s) < 4.0):
			gates.append({"s": float(s), "finish": false})
	for s in finish_s:
		gates.append({"s": s, "finish": true})
	var fg: Dictionary = _cfg.flare_gates
	# looked up by path: --script runs (soak tests) compile this before the autoloads exist
	var config := (Engine.get_main_loop() as SceneTree).root.get_node_or_null("Config")
	var perf: Dictionary = config.physics.get("perf", {}) if config != null else {}
	var puffs := clampi(roundi(int(perf.get("smoke_max", 28)) * float(fg.puffs_per_smoke)), int(fg.puffs_min), int(fg.puffs_max))
	var preset := EnvPreset.get_preset(EnvPreset.load_config(), _t.map_id, _t.night or _t.force_night)
	var light := float(fg.light_night) if bool(preset.get("night", false)) else (float(fg.light_dusk) if bool(preset.get("lamps", false)) else float(fg.light_day))
	var flares := FlareGate.new()
	_t.event_root.add_child(flares)
	_t.flares = flares
	flares.build(_t, gates, fg, UiTheme.checkpoint_color() if UiTheme.colorblind else Color.html(str(fg.checkpoint_color)), puffs, light)
	stats.gates = gates.size()
	stats.multimeshes += 2
	if bool(_cfg.cones):
		for g in gates:
			var i := path.index_at_s(float(g.s))
			if _t.on_deck(path.points[i]):
				continue
			for k in [-1.0, 1.0]:
				for d in ([-3, 3] if bool(g.finish) else [-2, 2]):
					var at := _pt(path, path.wrap_i(i + d), k * (_hw + 0.8), 0.0)
					if _t.surface == null or (_t.surface.distance(Vector2(at.x, at.z)) > 0.3 and not _hidden(at, 0.3) and not (_t.gutters != null and _t.gutters.blocks(Vector2(at.x, at.z)))):
						cone_items.append(Transform3D(Basis(), at))
	_mm(_cached("cone", cone_mesh), cone_items, "Cones")
	stats.cones = cone_items.size()
