class_name Track
extends Node3D
## Track loaded from data/tracks/*.json: main spline (closed or open), optional branch roads
## (shortcut alleys), AI route variants, checkpoints, spawn grid, mode tags.
## Meshes are flat vertex-coloured quads (placeholder art, no textures).

const ROAD_Y := 0.05
const LINE_Y := 0.08
const ROAD_LIFT := 0.14

var track_id := ""
var display_name := ""
var road_width := 14.0
var closed := true
var modes: Array = []
var night := false
var force_night := false               # set by the race before load_from: night event (ENV-01 uses the night preset)
var main: PathSamples
var roads: Array[PathSamples] = []    # main first, then branch roads
var routes: Array[PathSamples] = []   # AI route variants (main first, then one per branch)
var checkpoints_s := PackedFloat32Array()
var flares: FlareGate            # ENV-09 checkpoint and start / finish flares (null without meshes)
var grid_slots: Array = []            # [[s_offset, lateral_m], ...]
var player_slot := 0
# Phase 7 (maps)
var map_id := ""
var map_def: Dictionary = {}
var terrain: TerrainMap                # null on the flat test track
var bridges: Array[BridgeSpan] = []    # MAP-07 river crossings of this map
const ROLE_BODY := 0.0     # road.gdshader roles (UV.x of the road mesh)
const ROLE_PAINT := 1.0
const ROLE_NEUTRAL := 5.0
var _role := 0.0
var road_mat: ShaderMaterial           # set by _build_meshes; the map builder adds the ground colour to it
var terrain_mat: Material              # ENV-10: set by the map builder
var lamps: LampBuilder                 # ENV-11: set by the map builder
# ENV-10: materials that change with the time of day, kept by whoever builds them
var glow_mats: Array[ShaderMaterial] = []     # props, landmarks, bridges: lamp glow
var window_mats: Array[ShaderMaterial] = []   # building walls: lit windows
var water_mat: ShaderMaterial
var road_surface := "asphalt"          # surface of the roads (dirt on Dirt Rally); off-road is always dirt
var brake_markers := PackedFloat32Array()   # s (m) of AI brake markers
var laps := 3
var tiers: Array = ["F", "S"]
var build_stats := {}
var life: MapLife                      # ENV-04..06 map life (animals, crowd, flags); null on the flat test track
var dressing: RoadDressing             # ENV-02: corners and furniture of this track (null until built)
var dressing_stats := {}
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
	night = bool(data.get("night", false)) or force_night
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
			bridges = BridgeSpan.load_map(map_id)
			terrain.flatten_under(roads, road_width, 12.0, bridges)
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


## ENV-10: applies a blended preset (EnvPreset.blend) to the built world. Only shader parameters change.
func apply_time(p: Dictionary) -> void:
	for m in glow_mats:
		m.set_shader_parameter("glow", float(p.lamp))
	for m in window_mats:
		m.set_shader_parameter("lit", float(p.windows))
	if water_mat != null:
		water_mat.set_shader_parameter("shallow_color", p.water.shallow)
		water_mat.set_shader_parameter("deep_color", p.water.deep)
		water_mat.set_shader_parameter("sky_color", p.sky.horizon)
	if lamps != null:
		lamps.set_glow(float(p.lamp))
	if road_mat != null:
		road_mat.set_shader_parameter("damp", float(p.damp))
	if terrain_mat is ShaderMaterial:
		terrain_mat.set_shader_parameter("lift", float(p.ground_lift))
		terrain_mat.set_shader_parameter("moon_color", p.moon)
	elif terrain_mat is StandardMaterial3D:
		terrain_mat.emission = (terrain_mat.get_meta("ground") as Color) * (p.moon as Color)
		terrain_mat.emission_energy_multiplier = float(p.ground_lift)
	if flares != null:
		var w: Vector3 = p.w
		var fg: Dictionary = flares.cfg
		flares.set_light(w.x * float(fg.light_day) + w.y * float(fg.light_dusk) + w.z * float(fg.light_night))


## True if the plane position is inside a wall. edge_ok = false near the ends of an open route (start grid, finish run-off). road_lat = distance to the nearest road. Roads are never walls
## (so a bridge over water is fine); beyond the guardrail offset the road edge is a wall on flagged maps.
func wall_at(p: Vector2, road_lat: float, edge_ok: bool = true) -> bool:
	if terrain == null:
		return false
	var hw := road_width * 0.5
	if road_lat <= hw + 1.0:
		return false
	if at_railing(p):
		return true
	if not terrain.in_bounds(p.x, p.y):
		return true
	if terrain.is_cliff(p.x, p.y) or terrain.is_water(p.x, p.y) or terrain.is_building(p.x, p.y):
		return true
	return edge_ok and edge_walls and road_lat > hw + guardrail_offset


## Direction from the wall into free space at p (unit vector). road_pt = nearest point on the road.
func wall_normal(p: Vector2, road_pt: Vector2, road_lat: float, edge_ok: bool = true) -> Vector2:
	var hw := road_width * 0.5
	if at_railing(p):
		return (road_pt - p).normalized()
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


## Height (m) of what a car stands on: the deck on a bridge, else the ground. 0 on the flat test track.
func height_at(p: Vector2) -> float:
	for br in bridges:
		if br.in_deck(p):
			return br.deck_y(br.s_of(p))
	return terrain.height_at(p.x, p.y) if terrain != null else 0.0


func on_deck(p: Vector2) -> bool:
	for br in bridges:
		if br.in_deck(p):
			return true
	return false


## On a deck or just beyond its edge.
func at_railing(p: Vector2) -> bool:
	for br in bridges:
		if br.at_railing(p):
			return true
	return false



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


## Road mesh vertices also carry UV = (role, lateral) for the road shader: role 0 body, 1 paint, 2 wear lane, 3 curb, 4 run-off,
## 5 neutral (rails); lateral is -1..1 across the road (lat_a for the a / c corners, lat_b for b / d). See road.gdshader.
func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color, lat_a: float = 0.0, lat_b: float = 0.0) -> void:
	var verts: Array[Vector3] = [a, b, c, b, d, c]
	var lats: Array[float] = [lat_a, lat_b, lat_a, lat_b, lat_b, lat_a]
	for k in 6:
		st.set_color(col)
		st.set_uv(Vector2(_role, lats[k]))
		st.set_normal(Vector3.UP)
		st.add_vertex(verts[k])


func _strip(st: SurfaceTool, path: PathSamples, off_a: float, off_b: float, y: float, col: Color, dash: bool) -> void:
	var edges := path.count if path.closed else path.count - 1
	for i in edges:
		if dash and (i / 3) % 2 == 1:
			continue
		var j := path.wrap_i(i + 1)
		_quad(st, _pt(path, i, off_a, y), _pt(path, i, off_b, y), _pt(path, j, off_a, y), _pt(path, j, off_b, y), col, off_a / (road_width * 0.5), off_b / (road_width * 0.5))


## Painted line straight across the road at s: `rows` = 1 is a plain white line, more rows make a chequered band. It is
## built from one direction, so it stays square on a bend.
func _line(st: SurfaceTool, path: PathSamples, s: float, rows: int, cell: float) -> void:
	var i := path.index_at_s(s)
	var t := path.tangents[i]
	var n := Vector2(-t.y, t.x)
	var cols := roundi(road_width / 0.875)
	var w := road_width / cols
	var at := func(off: float, along: float) -> Vector3:
		var p := path.points[i] + n * off + t * along
		return Vector3(p.x, height_at(p) + LINE_Y + 0.03, p.y)
	for r in rows:
		var z0 := (r - rows * 0.5) * cell
		for c in cols:
			var x0 := -road_width * 0.5 + w * c
			var col := Color(0.95, 0.95, 0.93) if rows == 1 or (r + c) % 2 == 0 else Color(0.04, 0.04, 0.05)
			_quad(st, at.call(x0, z0), at.call(x0 + w, z0), at.call(x0, z0 + cell), at.call(x0 + w, z0 + cell), col)


## Visible guardrail on both sides of every road (same place as the invisible wall, data/walls.json): a tall dark
## steel ribbon with a lighter top rail, one segment per 2 samples. Walls hurt (every contact slows the car), so the
## rail looks hard and unfriendly (ENV-02). Skipped near the ends of an open route (no wall there).
func _guardrails(st: SurfaceTool) -> void:
	_role = ROLE_NEUTRAL
	var off := road_width * 0.5 + guardrail_offset
	var rail := Color(0.20, 0.21, 0.25)
	var top := Color(0.36, 0.37, 0.43)
	var step := 2
	for path in roads:
		var first := 0 if path.closed else 8
		var last := path.count if path.closed else path.count - 9
		var i := first
		while i + step <= last:
			var j := path.wrap_i(i + step)
			for side in [-1.0, 1.0]:
				var o: float = off * side
				_quad(st, _pt(path, i, o, 0.15), _pt(path, i, o, 0.95), _pt(path, j, o, 0.15), _pt(path, j, o, 0.95), rail)
				_quad(st, _pt(path, i, o - 0.14, 0.98), _pt(path, i, o + 0.14, 0.98), _pt(path, j, o - 0.14, 0.98), _pt(path, j, o + 0.14, 0.98), top)
			i += step


func _material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 1.0
	return m


func _road_material(asphalt: Color) -> ShaderMaterial:
	road_mat = EnvMaterials.road(night, road_surface != "asphalt", asphalt, Color(0.36, 0.55, 0.30), road_width * 0.5)
	return road_mat


func _build_meshes() -> void:
	var hw := road_width * 0.5
	var road := SurfaceTool.new()
	road.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lift := 0.0
	var dcfg := RoadDressing.load_settings(map_id)
	var road_col := RoadDressing.road_color(dcfg, road_surface)
	var line_col := Color.html(str(dcfg.line))
	var centre_col := Color.html(str(dcfg.centre_line))
	_role = ROLE_BODY
	for path in roads:
		for k in 6:   # six lateral bands: the road follows the terrain across its width, so lines and curbs never sink under it
			_strip(road, path, -hw + hw * 2.0 * k / 6.0, -hw + hw * 2.0 * (k + 1) / 6.0, ROAD_Y + lift, road_col, false)
		_role = ROLE_PAINT
		_strip(road, path, hw - 0.9, hw - 0.5, LINE_Y + lift, line_col, false)
		_strip(road, path, -hw + 0.5, -hw + 0.9, LINE_Y + lift, line_col, false)
		_strip(road, path, -0.15, 0.15, LINE_Y + lift, centre_col, true)
		lift += 0.01
		_role = ROLE_BODY
	_role = ROLE_PAINT
	for s in checkpoints_s:
		_line(road, main, s, 1, 0.5)
	_line(road, main, 0.0, 3, 0.875)
	if not closed:
		_line(road, main, main.length - 6.0, 3, 0.875)
	if edge_walls:
		_guardrails(road)
	dressing = RoadDressing.new()
	dressing_stats = dressing.build(self, road, LINE_Y)   # ENV-02: run-off, lanes, curbs, chevrons, gates, cones, tyre walls
	var road_mi := MeshInstance3D.new()
	road_mi.mesh = road.commit()
	road_mi.material_override = _road_material(road_col)
	road_mi.position.y = ROAD_LIFT   # keeps the road clear of the terrain mesh (no pale patches showing through)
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
