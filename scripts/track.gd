class_name Track
extends Node3D
## Track loaded from data/tracks/*.json: main spline (closed or open), optional branch roads
## (shortcut alleys), AI route variants, checkpoints, spawn grid, mode tags.
## Meshes are flat vertex-coloured quads (placeholder art, no textures).

const ROAD_Y := 0.05
const LINE_Y := 0.08

var track_id := ""
var display_name := ""
var road_width := 14.0
var closed := true
var modes: Array = []
var night := false
var main: PathSamples
var roads: Array[PathSamples] = []    # main first, then branch roads
var routes: Array[PathSamples] = []   # AI route variants (main first, then one per branch)
var checkpoints_s := PackedFloat32Array()
var grid_slots: Array = []            # [[s_offset, lateral_m], ...]
var player_slot := 0
# Phase 7 (maps)
var map_id := ""
var map_def: Dictionary = {}
var terrain: TerrainMap                # null on the flat test track
var road_surface := "asphalt"          # surface of the roads (dirt on Dirt Rally); off-road is always dirt
var brake_markers := PackedFloat32Array()   # s (m) of AI brake markers
var laps := 3
var tiers: Array = ["F", "S"]
var build_stats := {}
var edge_walls := false                # guardrails along the road edge (data/walls.json per map)
var guardrail_offset := 2.5                  # triangle counts of the map build (for reports)


## with_meshes: build the visible world. load_terrain: load heights (needed for car height and cliff walls);
## defaults to with_meshes so headless logic tests stay fast unless they ask for it.
func load_from(data: Dictionary, with_meshes: bool = true, load_terrain: bool = with_meshes) -> void:
	var t0 := Time.get_ticks_msec()
	track_id = str(data.get("id", ""))
	display_name = str(data.get("name", track_id))
	road_width = float(data.get("road_width", 14.0))
	closed = bool(data.get("closed", true))
	modes = data.get("modes", [])
	night = bool(data.get("night", false))
	road_surface = str(data.get("surface", "asphalt"))
	map_id = str(data.get("map_id", ""))
	laps = int(data.get("laps", 3))
	tiers = data.get("tiers", ["F", "S"])
	var spacing := float(data.get("sample_spacing_m", 2.0))
	main = PathSamples.new()
	main.build(data.get("control_points", []), spacing, closed)
	roads = [main]
	routes = [main]
	for b: Dictionary in data.get("branches", []):
		var br := PathSamples.new()
		br.build(b.get("control_points", []), spacing, false)
		roads.append(br)
		var route := _make_route(br)
		if route:
			routes.append(route)
	# Police Pursuit: the whole road network is drivable and the suspect follows a walk over it.
	if data.has("network"):
		var nodes: Array = data.network.nodes
		for e: Array in data.network.edges:
			var ep := PathSamples.new()
			ep.build([nodes[int(e[0])], nodes[int(e[1])]], 12.0, false)
			roads.append(ep)
		if data.has("suspect_walk"):
			var walk := PathSamples.new()
			walk.build(data.suspect_walk, spacing, false)
			routes = [walk]
	brake_markers = TrackGen.brake_markers(main)
	checkpoints_s.clear()
	for f in data.get("checkpoints", []):
		checkpoints_s.append(float(f) * main.length)
	var grid: Dictionary = data.get("grid", {})
	grid_slots = grid.get("slots", [[0.0, 0.0]])
	player_slot = int(grid.get("player_slot", 0))
	if map_id != "" and MapPack.exists(map_id):
		map_def = MapPack.definition(map_id)
		if load_terrain:
			terrain = TerrainMap.from_map(map_def)
			terrain.flatten_under(roads, road_width)
			var wc := JsonData.load_file("res://data/walls.json")
			edge_walls = bool(wc.road_edge_walls.get(map_id, false))
			guardrail_offset = float(wc.guardrail_offset_m)
			var m := MapPack.mpp(map_def)
			var rects: Array = []
			for b: Array in map_def.buildings_px:
				rects.append([float(b[0]) * m, float(b[1]) * m, float(b[2]) * m, float(b[3]) * m])
			terrain.stamp_buildings(rects)
	if with_meshes:
		_build_meshes()
		if terrain != null:
			build_stats = MapBuilder.build(self, map_def, terrain)
			build_stats["load_ms"] = Time.get_ticks_msec() - t0
			print("MAP %s built in %d ms: %s" % [track_id, build_stats.load_ms, str(build_stats)])


## True if the plane position is inside a wall. edge_ok = false near the ends of an open route (start grid, finish run-off). road_lat = distance to the nearest road. Roads are never walls
## (so a bridge over water is fine); beyond the guardrail offset the road edge is a wall on flagged maps.
func wall_at(p: Vector2, road_lat: float, edge_ok: bool = true) -> bool:
	if terrain == null:
		return false
	var hw := road_width * 0.5
	if road_lat <= hw + 1.0:
		return false
	if not terrain.in_bounds(p.x, p.y):
		return true
	if terrain.is_cliff(p.x, p.y) or terrain.is_water(p.x, p.y) or terrain.is_building(p.x, p.y):
		return true
	return edge_ok and edge_walls and road_lat > hw + guardrail_offset


## Direction from the wall into free space at p (unit vector). road_pt = nearest point on the road.
func wall_normal(p: Vector2, road_pt: Vector2, road_lat: float, edge_ok: bool = true) -> Vector2:
	var hw := road_width * 0.5
	if edge_ok and edge_walls and road_lat > hw + guardrail_offset and not (terrain.is_cliff(p.x, p.y) or terrain.is_water(p.x, p.y) or terrain.is_building(p.x, p.y)):
		return (road_pt - p).normalized()
	var n := Vector2.ZERO
	for i in 8:
		var a := TAU * i / 8.0
		var d := Vector2(cos(a), sin(a))
		var q := p + d * 3.5
		if not (terrain.is_cliff(q.x, q.y) or terrain.is_water(q.x, q.y) or terrain.is_building(q.x, q.y)) and terrain.in_bounds(q.x, q.y):
			n += d
	if n.length() < 0.01:
		n = (road_pt - p)
	return n.normalized() if n.length() > 0.001 else Vector2.UP


## Ground height (m) at a plane position; 0 on the flat test track.
func height_at(p: Vector2) -> float:
	return terrain.height_at(p.x, p.y) if terrain != null else 0.0


func _make_route(branch: PathSamples) -> PathSamples:
	if not closed:
		return null
	var i_from := main.nearest_index(branch.points[0], -1)
	var i_to := main.nearest_index(branch.points[branch.count - 1], -1)
	if i_to <= i_from + 2:
		push_warning("Track %s: branch does not run forward along the loop, skipped" % track_id)
		return null
	var pts := PackedVector2Array()
	for i in range(0, i_from + 1):
		pts.append(main.points[i])
	for k in range(1, branch.count - 1):
		pts.append(branch.points[k])
	for i in range(i_to, main.count):
		pts.append(main.points[i])
	var route := PathSamples.new()
	route.from_points(pts, true)
	return route


## Pose of a grid slot: s offset along the main path (negative = behind the start), lateral metres (+ = right).
func grid_pose(slot: int) -> Dictionary:
	var sl: Array = grid_slots[clampi(slot, 0, grid_slots.size() - 1)]
	return pose_at_s(float(sl[0]), float(sl[1]))


func pose_at_s(s: float, lateral: float = 0.0) -> Dictionary:
	var h := main.heading_at_s(s)
	var right := Vector2(cos(h), sin(h))
	return {"pos": main.pos_at_s(s) + right * lateral, "heading": h}


func start_pose() -> Dictionary:
	return pose_at_s(0.0)


# --- mesh -------------------------------------------------------------------

func _pt(path: PathSamples, i: int, off: float, y: float) -> Vector3:
	var t := path.tangents[i]
	var p := path.points[i] + Vector2(-t.y, t.x) * off
	return Vector3(p.x, y + height_at(p), p.y)


func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	for v: Vector3 in [a, b, c, b, d, c]:
		st.set_color(col)
		st.set_normal(Vector3.UP)
		st.add_vertex(v)


func _strip(st: SurfaceTool, path: PathSamples, off_a: float, off_b: float, y: float, col: Color, dash: bool) -> void:
	var edges := path.count if path.closed else path.count - 1
	for i in edges:
		if dash and (i / 3) % 2 == 1:
			continue
		var j := path.wrap_i(i + 1)
		_quad(st, _pt(path, i, off_a, y), _pt(path, i, off_b, y), _pt(path, j, off_a, y), _pt(path, j, off_b, y), col)


func _bar(st: SurfaceTool, path: PathSamples, s: float, samples: int, col: Color) -> void:
	var hw := road_width * 0.5
	var i0 := path.index_at_s(s)
	var i1 := path.wrap_i(i0 + samples)
	if i1 == i0:
		i0 = maxi(i0 - samples, 0)
	_quad(st, _pt(path, i0, -hw, LINE_Y + 0.01), _pt(path, i0, hw, LINE_Y + 0.01), _pt(path, i1, -hw, LINE_Y + 0.01), _pt(path, i1, hw, LINE_Y + 0.01), col)


## Visible guardrail on both sides of the main road (same place as the invisible wall, data/walls.json): a low
## ribbon with a lighter top rail, one segment per 2 samples. Skipped near the ends of an open route (no wall there).
func _guardrails(st: SurfaceTool) -> void:
	var off := road_width * 0.5 + guardrail_offset
	var rail := Color(0.72, 0.74, 0.78)
	var top := Color(0.95, 0.95, 0.97)
	var step := 2
	var first := 0 if main.closed else 8
	var last := main.count if main.closed else main.count - 9
	var i := first
	while i + step <= last:
		var j := main.wrap_i(i + step)
		for side in [-1.0, 1.0]:
			var o: float = off * side
			_quad(st, _pt(main, i, o, 0.15), _pt(main, i, o, 0.85), _pt(main, j, o, 0.15), _pt(main, j, o, 0.85), rail)
			_quad(st, _pt(main, i, o - 0.12, 0.88), _pt(main, i, o + 0.12, 0.88), _pt(main, j, o - 0.12, 0.88), _pt(main, j, o + 0.12, 0.88), top)
		i += step


func _material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 1.0
	return m


func _build_meshes() -> void:
	var hw := road_width * 0.5
	var road := SurfaceTool.new()
	road.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lift := 0.0
	var asphalt := road_surface == "asphalt"
	var road_col := Color(0.20, 0.21, 0.24) if asphalt else Color(0.58, 0.46, 0.30)
	for path in roads:
		_strip(road, path, -hw, hw, ROAD_Y + lift, road_col, false)
		_strip(road, path, hw - 0.9, hw - 0.5, LINE_Y + lift, Color(0.92, 0.92, 0.88), false)
		_strip(road, path, -hw + 0.5, -hw + 0.9, LINE_Y + lift, Color(0.92, 0.92, 0.88), false)
		_strip(road, path, -0.15, 0.15, LINE_Y + lift, Color(0.95, 0.80, 0.25), true)
		lift += 0.01
	for s in checkpoints_s:
		_bar(road, main, s, 1, Color(0.25, 0.85, 0.95))
	if closed:
		_bar(road, main, 0.0, 2, Color(1, 1, 1))
	else:
		_bar(road, main, 0.0, 3, Color(0.25, 0.9, 0.35))             # A pad
		_bar(road, main, main.length - 6.0, 3, Color(0.95, 0.35, 0.7))  # B pad
	if edge_walls:
		_guardrails(road)
	var road_mi := MeshInstance3D.new()
	road_mi.mesh = road.commit()
	road_mi.material_override = _material()
	add_child(road_mi)

	if terrain != null:
		return   # the map builder provides the ground, water and props
	var ground := SurfaceTool.new()
	ground.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cell := 40.0
	var area := main.bounds.grow(360.0)
	var nx := ceili(area.size.x / cell)
	var nz := ceili(area.size.y / cell)
	for gx in nx:
		for gz in nz:
			var col := Color(0.38, 0.56, 0.31) if (gx + gz) % 2 == 0 else Color(0.34, 0.51, 0.28)
			var x0 := area.position.x + gx * cell
			var z0 := area.position.y + gz * cell
			_quad(ground, Vector3(x0, 0, z0), Vector3(x0 + cell, 0, z0), Vector3(x0, 0, z0 + cell), Vector3(x0 + cell, 0, z0 + cell), col)
	var ground_mi := MeshInstance3D.new()
	ground_mi.mesh = ground.commit()
	ground_mi.material_override = _material()
	add_child(ground_mi)
