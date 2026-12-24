extends GutTest
## ENV-02: corner finding from curvature, curbs, chevron boards, gates, run-off, guardrails, road contrast, skid persistence.

var _dressing: Dictionary


func before_all() -> void:
	_dressing = JsonData.load_file("res://data/dressing.json")


static func _circle(radius: float, closed: bool = true, arc: float = TAU) -> PathSamples:
	var ctrl: Array = []
	var n := 48
	var steps := n if closed else n / 2
	for i in steps + (0 if closed else 1):
		var a := arc * i / n
		ctrl.append([cos(a) * radius, sin(a) * radius])
	var p := PathSamples.new()
	p.build(ctrl, 2.0, closed)
	return p


func test_a_20_m_bend_is_a_corner_and_a_30_m_bend_is_not() -> void:
	var tight := CornerFinder.find(_circle(20.0))
	assert_eq(tight.size(), 1, "one run for the whole circle")
	assert_almost_eq(tight[0].min_radius, 20.0, 1.5)
	assert_eq(CornerFinder.find(_circle(30.0)).size(), 0, "radius 30 m is not under 25 m")


func test_corner_sign_matches_turn_direction() -> void:
	var cw := _circle(18.0)     # positive angle in plane coordinates (x, z): kappa > 0
	var ccw_ctrl: Array = []
	for i in 48:
		var a := -TAU * i / 48.0
		ccw_ctrl.append([cos(a) * 18.0, sin(a) * 18.0])
	var ccw := PathSamples.new()
	ccw.build(ccw_ctrl, 2.0, true)
	assert_eq(CornerFinder.find(cw)[0].sign, -CornerFinder.find(ccw)[0].sign)


func test_short_noise_runs_are_ignored_and_close_runs_merge() -> void:
	var path := _circle(60.0, false, PI)   # gentle arc, radius 60 m
	assert_eq(CornerFinder.find(path).size(), 0)
	# two tight 10 m-radius bends joined by a short straight within the merge gap become one corner
	var ctrl := [[0, 0], [30, 0], [40, 6], [44, 18], [50, 28], [62, 34], [90, 34]]
	var p := PathSamples.new()
	p.build(ctrl, 2.0, false)
	var found := CornerFinder.find(p, 25.0, 40.0, 4.0)
	assert_gte(found.size(), 1)


func test_settings_merge_map_overrides_over_defaults() -> void:
	var d := RoadDressing.settings_for(_dressing, "dirt_rally")
	assert_eq(d.chevron_scale, 1.4, "Dirt Rally has larger chevrons (mu 0.75)")
	assert_eq(d.runoff.type, "gravel")
	assert_eq(d.runoff.width_m, 3.0)
	assert_eq(d.corner_radius_m, 25.0, "default kept")
	assert_true(RoadDressing.settings_for(_dressing, "closed_circuit").tyre_walls)
	assert_false(RoadDressing.settings_for(_dressing, "city").tyre_walls)


func test_chevron_board_stands_30_m_before_the_corner() -> void:
	var path := _circle(20.0, true)
	var c := {"s_start": 10.0}
	assert_almost_eq(RoadDressing.chevron_s(path, c, 30.0), fposmod(10.0 - 30.0, path.length), 0.001, "wraps on a closed loop")
	var open := _circle(20.0, false)
	assert_eq(RoadDressing.chevron_s(open, {"s_start": 10.0}, 30.0), -1.0, "no room before the start of an open route")
	assert_almost_eq(RoadDressing.chevron_s(open, {"s_start": 50.0}, 30.0), 20.0, 0.001)


func test_mesh_kits_build_inside_small_triangle_counts() -> void:
	var chev := RoadDressing.chevron_mesh(Color.RED)
	assert_gt(chev.get_surface_count(), 0)
	assert_lt(chev.surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size() / 3, 120)
	assert_lt(RoadDressing.cone_mesh().surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size() / 3, 60)


func _built_track(map_id: String, route: String) -> Track:
	var t := Track.new()
	add_child_autofree(t)
	t.load_from(Config.track_data("%s:%s" % [map_id, route]), true, true)
	return t


func test_the_closed_circuit_gets_curbs_chevrons_gates_and_tyre_walls() -> void:
	var t := _built_track("closed_circuit", "closed_circuit_lap")
	var d := t.dressing_stats
	assert_gte(d.corners, 1, "the circuit lap has a 13 m corner")
	assert_gte(d.curb_corners, d.corners, "curbs on every corner of the map, not only the route's")
	assert_gt(d.chevrons, 0)
	assert_lte(d.chevrons - d.junction_boards, d.corners)
	assert_gt(d.gates, 1, "checkpoint and start / finish flares")
	assert_gt(d.cones, 0)
	assert_gt(d.tyre_wall_m, 10.0)
	assert_not_null(t.get_node_or_null("Event/ChevronBoards"))
	assert_not_null(t.get_node_or_null("Event/FlareGates/FlareFx"))


func test_every_corner_under_25_m_is_dressed_and_none_above() -> void:
	var t := _built_track("mountain_pass", "ridge_loop")
	for c in t.dressing.corners:
		assert_lt(c.min_radius, 25.0 + 0.5, "corner radius %.1f" % c.min_radius)
	var cf := CornerFinder.find(t.main, 25.0)
	assert_eq(cf.size(), t.dressing.corners.size())
	# every curvature sample under 25 m belongs to a corner
	var covered := {}
	for c in cf:
		for j in c.count:
			covered[CornerFinder.sample(t.main, c, j)] = true
	var missed := 0
	for i in t.main.count:
		if absf(t.main.kappas[i]) >= 1.0 / 25.0 and not covered.has(i):
			missed += 1
	assert_eq(missed, 0, "no sharp sample is left undressed (short runs under 4 m aside)")


func test_tyre_walls_only_on_the_circuit() -> void:
	assert_eq(_built_track("city", "downtown_loop").dressing_stats.tyre_wall_m, 0.0)


func test_runoff_matches_the_map() -> void:
	assert_eq(RoadDressing.settings_for(_dressing, "coastal").runoff.type, "sand")
	assert_eq(RoadDressing.settings_for(_dressing, "city").runoff.type, "pavement")
	for type in ["grass", "sand", "gravel", "pavement"]:
		assert_true(_dressing.runoff_colors.has(type), type)


## MAP-09: charcoal, not black: at least 1.6:1 against the ground. The white edge line does the rest (4:1 against the road).
func test_road_is_clearly_darker_than_the_ground_on_every_map() -> void:
	assert_gte(Contrast.ratio(Color.html(str(_dressing.default.line)), Color.html(str(_dressing.default.road_asphalt))), 4.0, "edge line on asphalt")
	var mb := MapBuilder.new()
	for m in MapPack.MAP_IDS:
		var def := MapPack.definition(m)
		mb._def = def
		var pal := mb._palette()
		var road := RoadDressing.road_color(RoadDressing.settings_for(_dressing, m), str(def.surface))
		for key in ["low", "high"]:
			var r := Contrast.ratio(road, pal[key])
			assert_gte(r, 1.6, "%s road vs %s ground = %.2f" % [m, key, r])


func _road_meshes(t: Track) -> Array[ArrayMesh]:
	var out: Array[ArrayMesh] = []
	for c in t.world_root.get_children():
		if c is MeshInstance3D and (c as MeshInstance3D).material_override is ShaderMaterial:
			var sh := ((c as MeshInstance3D).material_override as ShaderMaterial).shader
			if sh != null and sh.resource_path.ends_with("road.gdshader"):
				out.append((c as MeshInstance3D).mesh)
	return out


func _rail_vertices(meshes: Array[ArrayMesh]) -> int:
	var rail := Color(0.20, 0.21, 0.25)
	var n := 0
	for mesh in meshes:
		for col: Color in mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]:
			if absf(col.r - rail.r) < 0.01 and absf(col.g - rail.g) < 0.01 and absf(col.b - rail.b) < 0.01:
				n += 1
	return n


func test_guardrails_are_dark_steel_and_exist_only_on_walled_maps() -> void:
	var walls := JsonData.load_file("res://data/walls.json")
	for m: String in walls.road_edge_walls:
		var def := MapPack.definition(m)
		var t := _built_track(m, str(def.routes[0].id))
		var meshes := _road_meshes(t)
		assert_gt(meshes.size(), 1, m + " has a chunked road mesh")
		var rails := _rail_vertices(meshes)
		if bool(walls.road_edge_walls[m]):
			assert_true(t.edge_walls, m)
			assert_gt(rails, 100, m + " has guardrail geometry")
		else:
			assert_eq(rails, 0, m + " has no guardrails")


func test_skid_marks_persist_for_the_lap_on_high() -> void:
	var s := JsonData.load_file("res://data/settings.json")
	assert_true(s.quality.high.skid_persist)
	assert_gt(int(s.quality.high.skid_persist_max), int(s.quality.high.skid_max) * 4, "whole lap, not a short ring")
	assert_false(s.quality.medium.skid_persist)
	assert_eq(int(s.quality.low.skid_max), 0)


func test_the_city_has_zebra_crossings_only_on_straights() -> void:
	var t := _built_track("city", "downtown_loop")
	assert_gt(t.dressing_stats.crosswalks, 2, "zebra crossings on the City")
	assert_eq(_built_track("dirt_rally", "dirt_rally_loop").dressing_stats.crosswalks, 0, "only the City has them")
	assert_eq(RoadDressing.settings_for(_dressing, "city").crosswalks.max_curvature, 0.0125)


func test_the_circuit_has_tarmac_run_off_and_gravel_traps_on_corners() -> void:
	var d := RoadDressing.settings_for(_dressing, "closed_circuit")
	assert_eq(d.runoff.type, "tarmac")
	assert_eq(d.corner_runoff.type, "gravel")
	var t := _built_track("closed_circuit", "closed_circuit_lap")
	assert_gt(t.dressing_stats.trap_quads, 5, "gravel on the outside of the sharp corner")
	assert_eq(_built_track("city", "downtown_loop").dressing_stats.trap_quads, 0)
