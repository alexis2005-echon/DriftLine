class_name Track
extends Node3D
## Track loaded from data/tracks/*.json: main spline (closed or open), optional branch roads
## (shortcut alleys), AI route variants, checkpoints, spawn grid, mode tags.
## Meshes are flat vertex-coloured quads (placeholder art, no textures).

const ROAD_Y := 0.05
const LINE_Y := 0.08
const ROAD_LIFT := 0.14
const PAVE_Y := 0.085                 # junction paving: over the lines and wear lanes of the roads that meet there
const ROLE_JUNCTION := 6.0            # road.gdshader role for intersection / junction paving
const ROAD_DRAW_M := 420.0            # a road chunk is hidden beyond this (the camera sits 48 m up and 36 m back)

var track_id := ""
var display_name := ""
var road_width := 14.0
var closed := true
var modes: Array = []
var night := false
var map_night := false                 # the map itself is a night map, whatever the hour
var force_night := false               # set by the race before load_from: night event (ENV-01 uses the night preset)
var main: PathSamples
var roads: Array[PathSamples] = []    # what the car simulation drives: main first, then branch roads
# MAP-05: the complete map, the same for every event on it (the flat test track: the event's own roads)
var world_roads: Array[PathSamples] = []   # one per graph edge
var world_turns: Array[PathSamples] = []   # paved junction turns
var world_exits: Array[PathSamples] = []   # MAP-09: roads that leave the map behind a barrier (scenery past it)
var surface: RoadSurface                   # MAP-09: the one road surface of the map; null on the flat test track
var raised: RaisedRoads   # raised roads and ramps of the map set; null = none
var road_index := RoadIndex.new()          # every world road and turn, and the paved ground beside them
var ref_path: PathSamples                  # fixed path of the map for scenery placed "along the start" (its first route)
var world_root: Node3D                     # terrain, water, roads, scenery: depends only on the map, night and quality
var event_root: Node3D                     # start, finish, checkpoints, gates, corner boards, barriers
var season := ""                          # ENV-16: set by the race before load_from; "" = the map as it was built
var tree_points := PackedVector2Array()    # where the builder put the trees
var landmarks: Array[Dictionary] = []      # as MapBuilder placed them: the replay's cameras keep them out of the picture
var smacks: SmackIndex                     # the things beside the road a car can hit; the builders fill it as they draw
var gutters: GutterSet                     # ENV-18: the gutters of the map; null without a road surface
var gutters_on := true                     # the race turns them off in the tutorial
var closures: RoadClosures                 # MAP-06: barriers on the side roads of a circuit or sprint; null otherwise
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
var deck: DeckMap                      # MAP-10: the road heights of a map that stands on viaducts; null when the roads lie on the ground
const ROLE_BODY := 0.0     # road.gdshader roles (UV.x of the road mesh)
const ROLE_PAINT := 1.0
const ROLE_NEUTRAL := 5.0
var _role := 0.0
var road_mat: ShaderMaterial           # set by _build_meshes; the map builder adds the ground colour to it
var terrain_mat: Material              # ENV-10: set by the map builder
var lamps: LampBuilder                 # ENV-11: set by the map builder
var horizon: HorizonBuilder            # 360-degree stylized horizon ring and cloud band
# ENV-10: materials that change with the time of day, kept by whoever builds them
var glow_mats: Array[ShaderMaterial] = []     # props, landmarks, bridges: lamp glow
var window_mats: Array[ShaderMaterial] = []   # building walls: lit windows
var water_mat: ShaderMaterial
var road_surface := "asphalt"          # surface of the roads (dirt on Dirt Rally); off-road is always dirt
var road_type := "asphalt"             # RoadTypes id of the map's roads away from its areas
var road_areas: Array = []             # RoadTypes.areas() of the map
var stretch_cells := {}                # RoadTypes.cells() of the map: road_stretches of its set file
var route_road := "asphalt"            # RoadTypes id this route is driven on (tyre hint, rivals, wear)
var brake_markers := PackedFloat32Array()   # s (m) of AI brake markers
var laps := 3
var tiers: Array = ["F", "S"]
var build_stats := {}
var loaded := false                    # load_from reached its end (a script error inside it stops it early)
var life: MapLife                      # ENV-04..06 map life (animals, crowd, flags); null on the flat test track
var dressing: RoadDressing             # ENV-02: corners and furniture of this track (null until built)
var dressing_stats := {}
var edge_walls := false                # guardrails along the road edge (data/walls.json per map)
const RAIL_HALF_M := 0.14   # half the thickness of the drawn guardrail: cars stop at its face
var guardrail_offset := 2.5                  # triangle counts of the map build (for reports)


## The road type under p (data/road_types.json); off the road it is the gravel beside it. Allocates nothing.
func road_type_at(p: Vector2, on_road: bool) -> String:
	if not on_road:
		return RoadTypes.beside()
	if not stretch_cells.is_empty():
		var type: String = stretch_cells.get(RoadTypes.cell(p), "")
		if type != "":
			return type
	return RoadTypes.at(p, road_areas, road_type)


## Spread over frames while a LoadPacer is active (await it then); otherwise it returns when all is built.
## with_meshes: build the visible world. load_terrain: load heights (needed for car height and cliff walls);
## defaults to with_meshes so headless logic tests stay fast unless they ask for it.
func load_from(data: Dictionary, with_meshes: bool = true, load_terrain: bool = with_meshes) -> void:
	var t0 := Time.get_ticks_msec()
	loaded = false
	track_id = str(data.get("id", ""))
	display_name = str(data.get("name", track_id))
	road_width = float(data.get("road_width", 14.0))
	closed = bool(data.get("closed", true))
	modes = data.get("modes", [])
	map_night = bool(data.get("night", false))
	night = map_night or force_night
	road_surface = str(data.get("surface", "asphalt"))
	map_id = str(data.get("map_id", ""))
	road_type = RoadTypes.base(map_id, road_surface)
	var packed := map_id != "" and MapPack.exists(map_id)
	road_areas = RoadTypes.areas(map_id, MapPack.mpp(MapPack.definition(map_id))) if packed else []
	stretch_cells = RoadTypes.cells(map_id) if packed else {}
	route_road = RoadTypes.route_road(map_id, str(data.get("route_id", "")), road_surface) if packed else road_type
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
		for line: Array in data.network.roads:
			var ep := PathSamples.new()
			ep.build(line, 6.0, false)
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
		raised = RaisedRoads.of(map_id)
		if raised != null:
			for r in routes:
				raised.cap_lines(r)
		var wear := RoadWear.of(map_id)
		if wear != null:
			for r in routes:
				wear.mark_line(r)
		if load_terrain:
			await _load_world_roads()
			if LoadPacer.due():
				await LoadPacer.frame()
			terrain = TerrainMap.from_map(map_def, 35.0, false)
			bridges = BridgeSpan.load_map(map_id)
			deck = DeckMap.load_map(map_def)
			if LoadPacer.due():
				await LoadPacer.frame()
			LoadPacer.at(0.08, "Shaping the land")
			await terrain.flatten_under(world_roads + world_turns + world_exits if deck == null else [], road_width, 12.0, bridges, surface.lots if surface != null else [])
			var wc := JsonData.load_file("res://data/walls.json")
			edge_walls = bool(wc.road_edge_walls.get(map_id, false))
			guardrail_offset = float(wc.guardrail_offset_m)
			var m := MapPack.mpp(map_def)
			var rects: Array = []
			for b: Array in map_def.buildings_px:
				var floors := int(b[4])
				rects.append([float(b[0]) * m, float(b[1]) * m, float(b[2]) * m, float(b[3]) * m, floors * 3.3 + 1.0 if floors > 1 else 5.4])
			var yaws: Array = map_def.get("building_yaw", []).duplicate()
			while yaws.size() < rects.size():
				yaws.append(0.0)
			for e in PropPlacer.placed(map_def):   # ENV-15: cabins, silos and shops are walls too
				var solid: Array = PropKits.definitions().kits[e.kit].get("solid", [])
				if not solid.is_empty():
					var box := Vector2(float(solid[0]), float(solid[1])) * float(e.scale)
					rects.append([e.pos.x - box.x * 0.5, e.pos.y - box.y * 0.5, box.x, box.y, float(solid[2]) * float(e.scale)])
					yaws.append(-rad_to_deg(float(e.yaw)))
			for stack: Array in PortBuilder.walls(map_def):
				rects.append(stack[0])
				yaws.append(stack[1])
			if LoadPacer.due():
				await LoadPacer.frame()
			terrain.stamp_buildings(rects, yaws)
			terrain.set_solids(_footprints(rects, yaws))
	if world_roads.is_empty():
		world_roads = roads.duplicate()
		ref_path = main
	if LoadPacer.due():
		await LoadPacer.frame()
	gutters = null
	if surface != null:   # ENV-18: before anything is put beside the road
		gutters = GutterSet.new()
		for g in GutterFinder.for_map(map_def, road_width * 0.5, surface, on_bridge):
			gutters.add(g)
	if LoadPacer.due():
		await LoadPacer.frame()
	road_index = RoadIndex.new()
	road_index.add(world_roads + world_turns + world_exits)
	if surface != null:
		road_index.add_points(surface.extra)
	if LoadPacer.due():
		await LoadPacer.frame()
	closures = null
	if not map_def.is_empty() and not data.has("network"):
		closures = RoadClosures.build(main, surface, world_roads + world_exits)
	if LoadPacer.due():
		await LoadPacer.frame()
	if with_meshes:
		smacks = SmackIndex.new()
		var fx := SmackFx.new()   # it stays with the track, as what it moved does
		fx.setup(self)
		add_child(fx)
		world_root = Node3D.new()
		world_root.name = "World"
		add_child(world_root)
		event_root = Node3D.new()
		event_root.name = "Event"
		add_child(event_root)
		LoadPacer.at(0.2, "Laying the roads")
		await _build_meshes()
		if terrain != null:
			build_stats = await MapBuilder.build(self, map_def, terrain)
			build_stats["load_ms"] = Time.get_ticks_msec() - t0
			print("MAP %s built in %d ms: %s" % [track_id, build_stats.load_ms, str(build_stats)])
	loaded = true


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
		road_mat.set_shader_parameter("gutter_dark", GutterMesh.dark(p.w))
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
	if horizon != null:
		horizon.apply_time(p)


## What a car hits of `rects` (buildings_px first, then props and stacks): each footprint turned as MapBuilder draws it.
## A building over water or a cliff is not drawn, so it is not solid either.
func _footprints(rects: Array, yaws: Array) -> Array:
	var out: Array = []
	var blds: Array = map_def.buildings_px
	var turned: bool = map_def.get("building_yaw", []).size() == blds.size()
	var city := map_id in ["city", "midnight_bayline"]
	var shops := int(MapSet.of(map_id).get("storefronts", 0))
	for i in rects.size():
		var r: Array = rects[i]
		var at := Vector2(float(r[0]) + float(r[2]) * 0.5, float(r[1]) + float(r[3]) * 0.5)
		var half := Vector2(float(r[2]), float(r[3])) * 0.5
		var angle := 0.0
		if i >= blds.size():
			angle = deg_to_rad(float(yaws[i]))
		elif terrain.is_water(at.x, at.y) or terrain.is_cliff(at.x, at.y):
			continue
		elif turned and i >= shops and (city or int(blds[i][4]) <= 1):
			angle = deg_to_rad(float(yaws[i]))
			half = Vector2(maxf(half.x, half.y), minf(half.x, half.y))
		out.append([at, angle, half])
	return out


## The map's whole road network, built the same way whichever event is being loaded.
func _load_world_roads() -> void:
	world_roads.clear()
	world_turns.clear()
	world_exits.clear()
	surface = RoadSurface.load_map(map_def, road_width * 0.5)
	var m := MapPack.mpp(map_def)
	var to_m := func(q: Array) -> Array: return [float(q[0]) * m, float(q[1]) * m]
	var exit_lines: Array = map_def.get("exit_roads", []).map(func(e: Dictionary) -> Array: return e.px)
	for lists: Array in [[map_def.roads_px, world_roads], [map_def.turns_px, world_turns], [exit_lines, world_exits]]:
		for line: Array in lists[0]:
			if LoadPacer.due():
				await LoadPacer.frame()
			var path := PathSamples.new()
			path.build(line.map(to_m), 2.0, false)
			lists[1].append(path)
	var first: Dictionary = map_def.routes[0]
	ref_path = PathSamples.new()
	ref_path.build((first.points_px as Array).map(to_m), 2.0, bool(first.closed))


## True if the plane position is inside a wall. edge_ok = false near the ends of an open route (start grid, finish run-off). road_lat = distance to the nearest road. Roads are never walls
## (so a bridge over water is fine); beyond the guardrail offset the road edge is a wall on flagged maps.
func wall_at(p: Vector2, road_lat: float, edge_ok: bool = true) -> bool:
	if raised != null and raised.edge_normal(p) != Vector2.ZERO:
		return true
	if terrain == null:
		return false
	if closures != null and closures.barrier_at(p) >= 0:
		return true
	if surface != null and (surface.exit_at(p) >= 0 or surface.car_at(p) >= 0):
		return true
	road_lat = paved_lat(p, road_lat)
	var hw := road_width * 0.5
	if road_lat <= hw + 1.0:
		return false
	if at_railing(p):
		return _past_rail(p)
	if deck != null:
		return false   # nothing on the ground below reaches the road
	if not terrain.in_bounds(p.x, p.y):
		return true
	if terrain.is_cliff(p.x, p.y) or terrain.is_water(p.x, p.y) or terrain.wall_building(p.x, p.y):
		return true
	return (edge_ok or surface != null) and edge_walls and road_lat > hw + guardrail_offset - RAIL_HALF_M


## At a railing (at_railing), past the face of the drawn one.
func _past_rail(p: Vector2) -> bool:
	if deck != null:
		return true   # at_railing is the face itself
	for br in bridges:
		if br.at_railing(p):
			return absf(br.offset_of(p) - br.centre_at(br.s_of(p))) > br.deck_half - 0.15 - RAIL_HALF_M * 0.5
	return false


## MAP-09: `lat` (distance to the nearest road centre) corrected for paved ground no centre line covers: the rounded corners
## of a junction, parking lots and the open end of an exit road. Half the road width at the edge of the surface.
## ENV-16: metres from p to the edge of the paved road, inwards; negative beside it.
func edge_depth(p: Vector2, road_lat: float) -> float:
	return -surface.distance(p) if surface != null else road_width * 0.5 - road_lat


func paved_lat(p: Vector2, lat: float) -> float:
	if surface == null or lat <= road_width * 0.5 or lat > 45.0 or at_railing(p):
		return lat
	return minf(lat, road_width * 0.5 + surface.distance(p))


## Direction from the wall into free space at p (unit vector). road_pt = nearest point on the road.
func wall_normal(p: Vector2, road_pt: Vector2, road_lat: float, edge_ok: bool = true) -> Vector2:
	if raised != null:
		var edge := raised.edge_normal(p)
		if edge != Vector2.ZERO:
			return edge
	var hw := road_width * 0.5
	if at_railing(p) and _past_rail(p):
		var up := surface.inward(p) if deck != null else Vector2.ZERO
		return up if up != Vector2.ZERO else (road_pt - p).normalized()
	if closures != null:
		var b := closures.barrier_at(p)
		if b >= 0:
			return closures.normal(b, p)
	if surface != null:
		var x := surface.exit_at(p)
		if x >= 0:
			var d: Vector2 = surface.exits[x].dir
			return -d   # back to the map: nobody drives beyond the barrier
		var parked := surface.car_at(p)
		if parked >= 0:
			var q := Vector2(surface.cars[parked].x, surface.cars[parked].y)
			return (p - q).normalized() if p.distance_to(q) > 0.1 else (road_pt - p).normalized()
		road_lat = paved_lat(p, road_lat)
	if (edge_ok or surface != null) and edge_walls and road_lat > hw + guardrail_offset - RAIL_HALF_M and not (terrain.is_cliff(p.x, p.y) or terrain.is_water(p.x, p.y) or terrain.wall_building(p.x, p.y)):
		if surface != null:
			var back := surface.inward(p)
			if back != Vector2.ZERO:
				return back
		return (road_pt - p).normalized()
	var n := Vector2.ZERO
	for i in 8:
		var a := TAU * i / 8.0
		var d := Vector2(cos(a), sin(a))
		var q := p + d * 3.5
		if not (terrain.is_cliff(q.x, q.y) or terrain.is_water(q.x, q.y) or terrain.wall_building(q.x, q.y)) and terrain.in_bounds(q.x, q.y):
			n += d
	if n.length() < 0.01:
		n = (road_pt - p)
	return n.normalized() if n.length() > 0.001 else Vector2.UP


## Height (m) of what a car stands on: the deck on a bridge, else the ground. 0 on the flat test track.
func height_at(p: Vector2) -> float:
	var h := _ground_at(p)
	return h + raised.lift(p) if raised != null else h


## What the camera stays above: near a raised road, its deck height even just beside it (the stacks stand there).
func camera_floor(p: Vector2) -> float:
	return _ground_at(p) + raised.lift(p, 5.0) if raised != null else _ground_at(p)


func _ground_at(p: Vector2) -> float:
	if deck != null and on_deck(p):
		return deck.height(p)
	for br in bridges:
		if br.in_deck(p):
			return br.deck_y(br.s_of(p))
	return terrain.height_at(p.x, p.y) if terrain != null else 0.0


## The top of what stands at p (roof, cliff, deck or ground): what the camera must see over.
func solid_top(p: Vector2) -> float:
	var h := height_at(p)
	return maxf(h, terrain.solid_top(p.x, p.y)) if terrain != null and not on_deck(p) else h


## On or at the edge of a bridge (the Bayline's deck is the whole road and does not count).
func on_bridge(p: Vector2) -> bool:
	if deck != null:
		return false
	for br in bridges:
		if br.in_deck(p) or br.at_railing(p):
			return true
	return false


func on_deck(p: Vector2) -> bool:
	if deck != null:
		return surface.distance(p) <= DeckMap.REACH_M
	for br in bridges:
		if br.in_deck(p):
			return true
	return false


## On a deck or just beyond its edge.
func at_railing(p: Vector2) -> bool:
	if deck != null:
		return surface.distance(p) > DeckMap.WALL_M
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
func _quad(out: ChunkedSurface, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color, lat_a: float = 0.0, lat_b: float = 0.0) -> void:
	var st := out.at(a)
	var verts: Array[Vector3] = [a, b, c, b, d, c]
	var lats: Array[float] = [lat_a, lat_b, lat_a, lat_b, lat_b, lat_a]
	# Clockwise seen from above is the front. A strip drawn the other way round shows its back, which is lit from below:
	# that made the whole road black and the kerbs dark on one side.
	var order := PackedInt32Array([0, 1, 2, 3, 4, 5]) if (b - a).cross(c - a).y < 0.0 else PackedInt32Array([0, 2, 1, 3, 5, 4])
	for k in order:
		st.set_color(col)
		st.set_uv(Vector2(_role, lats[k]))
		st.set_normal(Vector3.UP)
		st.add_vertex(verts[k])


## shoulder = false keeps the lateral coordinate at 0 (junction paving has no edges of its own).
func _strip(out: ChunkedSurface, path: PathSamples, off_a: float, off_b: float, y: float, col: Color, dash: bool, shoulder: bool = true) -> void:
	var edges := path.count if path.closed else path.count - 1
	var k := 2.0 / road_width if shoulder else 0.0
	for i in edges:
		if dash and (i / 3) % 2 == 1:
			continue
		var j := path.wrap_i(i + 1)
		_quad(out, _pt(path, i, off_a, y), _pt(path, i, off_b, y), _pt(path, j, off_a, y), _pt(path, j, off_b, y), col, off_a * k, off_b * k)


## Painted line straight across the road at s: `rows` = 1 is a plain white line, more rows make a chequered band. It is
## built from one direction, so it stays square on a bend.
func _line(out: ChunkedSurface, path: PathSamples, s: float, rows: int, cell: float) -> void:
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
			_quad(out, at.call(x0, z0), at.call(x0 + w, z0), at.call(x0, z0 + cell), at.call(x0 + w, z0 + cell), col)


## Visible guardrail on both sides of every road (same place as the invisible wall, data/walls.json): a tall dark
## steel ribbon with a lighter top rail, one segment per 2 samples. Walls hurt (every contact slows the car), so the
## rail looks hard and unfriendly (ENV-02). Left out near dead ends (no wall there) and where another road runs.
func _rail_quad(out: ChunkedSurface, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	var st := out.at(a)
	var n := (b - a).cross(c - a)
	n.y = 0.0
	var normal := n.normalized() if n.length_squared() > 0.0001 else Vector3.RIGHT
	for v: Vector3 in [a, b, c, b, d, c]:
		st.set_color(col)
		st.set_uv(Vector2(_role, 0.0))
		st.set_normal(normal)
		st.add_vertex(v)


func _guardrails(out: ChunkedSurface) -> void:
	_role = ROLE_NEUTRAL
	var off := road_width * 0.5 + guardrail_offset
	var rail := Color(0.20, 0.21, 0.25)
	var top := Color(0.62, 0.65, 0.70)
	var step := 2
	var degree := _node_degrees()
	for k in world_roads.size() + world_turns.size():
		var path: PathSamples = world_roads[k] if k < world_roads.size() else world_turns[k - world_roads.size()]
		var first := 0
		var last := path.count if path.closed else path.count - 1
		if k < world_roads.size() and not path.closed and k < degree.size():
			first = 8 if degree[k][0] == 1 else 0
			last -= 8 if degree[k][1] == 1 else 0
		var i := first
		while i + step <= last:
			var j := path.wrap_i(i + step)
			for side in [-1.0, 1.0]:
				var o: float = off * side
				var a := _pt(path, i, o, 0.15)
				var b := _pt(path, j, o, 0.15)
				if road_index.distance(Vector2((a.x + b.x) * 0.5, (a.z + b.z) * 0.5), off) < off - 0.8:
					continue
				_rail_quad(out, a, _pt(path, i, o, 0.95), b, _pt(path, j, o, 0.95), rail)
				_quad(out, _pt(path, i, o - 0.14, 0.98), _pt(path, i, o + 0.14, 0.98), _pt(path, j, o - 0.14, 0.98), _pt(path, j, o + 0.14, 0.98), top)
			i += step


## [edges at the start node, edges at the end node] for each world road (empty on the flat test track).
func _node_degrees() -> Array:
	if not map_def.has("graph"):
		return []
	var count := {}
	for e: Array in map_def.graph.edges:
		for n in e:
			count[int(n)] = int(count.get(int(n), 0)) + 1
	return (map_def.graph.edges as Array).map(func(e: Array) -> Array: return [count[int(e[0])], count[int(e[1])]])


## Unmarked asphalt: the turns events drive, and a round patch wherever three or more roads meet.
func _junction_paving(out: ChunkedSurface, col: Color) -> void:
	var hw := road_width * 0.5
	_role = ROLE_JUNCTION
	for path in world_turns:
		for k in 6:
			_strip(out, path, -hw + hw * 2.0 * k / 6.0, -hw + hw * 2.0 * (k + 1) / 6.0, PAVE_Y, col, false, false)
	if not map_def.has("graph"):
		return
	var m := MapPack.mpp(map_def)
	var degree := {}
	for e: Array in map_def.graph.edges:
		for n in e:
			degree[int(n)] = int(degree.get(int(n), 0)) + 1
	for n: int in degree:
		if degree[n] < 3:
			continue
		var c := Vector2(map_def.graph.nodes[n][0], map_def.graph.nodes[n][1]) * m
		var ring: Array[Vector3] = []
		for a in 16:
			var q := c + Vector2(cos(TAU * a / 16.0), sin(TAU * a / 16.0)) * hw
			ring.append(Vector3(q.x, PAVE_Y + height_at(q), q.y))
		var mid := Vector3(c.x, PAVE_Y + height_at(c), c.y)
		for a in 16:
			_quad(out, mid, ring[a], ring[(a + 1) % 16], ring[(a + 1) % 16], col)


func _material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 1.0
	return m


func _road_material(asphalt: Color, line: Color) -> ShaderMaterial:
	road_mat = EnvMaterials.road(night, road_surface != "asphalt", asphalt, Color(0.36, 0.55, 0.30), road_width * 0.5)
	GutterMesh.style(road_mat, road_width * 0.5, line, road_surface == "asphalt")   # tools/build_roads.py paints no lines on dirt
	var variant := EnvPreset.variant_for(EnvPreset.load_config(), map_id, night)
	road_mat.set_shader_parameter("gutter_dark", GutterMesh.dark(Vector3(float(variant == "day"), float(variant == "dusk"), float(variant == "night"))))
	var edge: Dictionary = Season.of(season, map_id).road
	if edge.has("edge_m"):   # ENV-16: dust or snow along the edge
		road_mat.set_shader_parameter("edge_color", Color.html(str(edge.edge_color)))
		road_mat.set_shader_parameter("edge_amount", float(edge.edge_a))
		road_mat.set_shader_parameter("edge_from", 1.0 - float(edge.edge_m) / (road_width * 0.5))
	return road_mat


func _build_meshes() -> void:
	var hw := road_width * 0.5
	var dcfg := RoadDressing.load_settings(map_id)
	var road_col := RoadDressing.road_color(dcfg, road_surface)
	var line_col := Color.html(str(dcfg.line))
	var centre_col := Color.html(str(dcfg.centre_line))
	var mat := _road_material(road_col, line_col)
	dressing = RoadDressing.new()
	dressing.setup(self)
	# world: every road of the map
	var world := ChunkedSurface.new()
	if surface != null:
		var pal := MapBuilder.new()
		pal._def = map_def
		await surface.build(self, world_root, mat, dcfg, road_col, Season.ground(pal._palette().low, Season.of(season, map_id).look), ROAD_DRAW_M)
		if edge_walls:
			surface.build_rails(world, map_id)
		await dressing.build_world(world, LINE_Y)
		await world.commit_paced(world_root, mat, ROAD_LIFT, ROAD_DRAW_M)
		surface.build_furniture(world_root, dcfg)
		_build_event_marks(mat)
		return
	road_col = RoadTypes.tinted(road_col, road_type)
	_role = ROLE_BODY
	for path in world_roads:
		if LoadPacer.due():
			await LoadPacer.frame()
		for k in 6:   # six lateral bands: the road follows the terrain across its width, so lines and curbs never sink under it
			_strip(world, path, -hw + hw * 2.0 * k / 6.0, -hw + hw * 2.0 * (k + 1) / 6.0, ROAD_Y, road_col, false)
		_role = ROLE_PAINT
		_strip(world, path, hw - 0.9, hw - 0.5, LINE_Y, line_col, false)
		_strip(world, path, -hw + 0.5, -hw + 0.9, LINE_Y, line_col, false)
		_strip(world, path, -0.15, 0.15, LINE_Y, centre_col, true)
		_role = ROLE_BODY
	_junction_paving(world, road_col)
	if LoadPacer.due():
		await LoadPacer.frame()
	if edge_walls:
		_guardrails(world)
	if LoadPacer.due():
		await LoadPacer.frame()
	await dressing.build_world(world, LINE_Y)   # ENV-02: run-off, lanes, crossings, curbs, tyre walls
	if LoadPacer.due():
		await LoadPacer.frame()
	await world.commit_paced(world_root, mat, ROAD_LIFT, ROAD_DRAW_M if terrain != null else 0.0)   # the lift keeps the road clear of the terrain mesh
	_build_event_marks(mat)
	_build_flat_ground()


## What this race adds on top of the map's roads.
func _build_event_marks(mat: Material) -> void:
	var event := ChunkedSurface.new()
	_role = ROLE_PAINT
	for s in checkpoints_s:
		_line(event, main, s, 1, 0.5)
	_line(event, main, 0.0, 3, 0.875)
	if not closed:
		_line(event, main, main.length - 6.0, 3, 0.875)
	event.commit(event_root, mat, ROAD_LIFT, 0.0, "Marks")
	dressing_stats = dressing.build_event()   # chevrons, gates, cones


func _build_flat_ground() -> void:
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
			for v: Vector3 in [Vector3(x0, 0, z0), Vector3(x0 + cell, 0, z0), Vector3(x0, 0, z0 + cell), Vector3(x0 + cell, 0, z0), Vector3(x0 + cell, 0, z0 + cell), Vector3(x0, 0, z0 + cell)]:
				ground.set_color(col)
				ground.set_normal(Vector3.UP)
				ground.add_vertex(v)
	var ground_mi := MeshInstance3D.new()
	ground_mi.mesh = ground.commit()
	ground_mi.material_override = _material()
	world_root.add_child(ground_mi)
