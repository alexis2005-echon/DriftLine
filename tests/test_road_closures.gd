extends GutTest
## MAP-06 acceptance: barriers close the side roads of circuits and sprints.


func _track(id: String, with_meshes: bool = false) -> Track:
	var t := Track.new()
	add_child_autofree(t)
	t.load_from(Config.track_data(id), with_meshes, true)
	return t


func _main_distance(t: Track, p: Vector2) -> float:
	var i := t.main.nearest_index(p, -1)
	var a := Geometry2D.get_closest_point_to_segment(p, t.main.points[i], t.main.points[t.main.wrap_i(i + 1)])
	var b := Geometry2D.get_closest_point_to_segment(p, t.main.points[i], t.main.points[t.main.wrap_i(i - 1)])
	return minf(p.distance_to(a), p.distance_to(b))


func test_every_side_road_is_closed_and_no_barrier_stands_on_the_route() -> void:
	for rr in MapPack.all_routes():
		var id: String = rr.map + ":" + rr.route
		var t := _track(id)
		var c := t.closures
		assert_not_null(c, id)
		var route_edges := {}
		for step: Array in rr.rdef.edges:
			route_edges[int(step[0])] = true
		var closed := {}
		for o in c.origins:
			closed[o] = true
		for o in c.open_sides:   # only a short dead end, or a road that never leaves the event road's width, has none
			if route_edges.has(o.y):   # the road past a sprint end that stops mid-way
				closed[o] = true
				continue
			var m := MapPack.mpp(rr.def)
			var line: Array = rr.def.roads_px[o.y]
			var length := 0.0
			var widest := 0.0
			for i in line.size():
				var q := Vector2(line[i][0], line[i][1]) * m
				widest = maxf(widest, _main_distance(t, q))
				if i > 0:
					length += q.distance_to(Vector2(line[i - 1][0], line[i - 1][1]) * m)
			assert_true(widest <= c.half_width + 1.0 or length < RoadClosures.BARRIER_M, "%s: side road %d is part of the event road" % [id, o.y])
			closed[o] = true
		var nodes := RoadClosures.route_nodes(rr.def, rr.rdef)
		for k in nodes.size():
			var node := nodes[k]
			var at := Vector2(rr.def.graph.nodes[node][0], rr.def.graph.nodes[node][1]) * MapPack.mpp(rr.def)
			var sprint_end := not t.main.closed and (k == 0 or k == nodes.size() - 1)
			if sprint_end and at.distance_to(t.main.points[0 if k == 0 else t.main.count - 1]) > RoadClosures.END_AT_NODE_M:
				assert_true((c.origins + c.open_sides).any(func(o: Vector2i) -> bool: return o.x == node), "%s: the road at the end by node %d is closed" % [id, node])
				continue
			for e in rr.def.graph.edges.size():
				var ends: Array = rr.def.graph.edges[e]
				if route_edges.has(e) or (int(ends[0]) != node and int(ends[1]) != node):
					continue
				assert_true(closed.has(Vector2i(node, e)), "%s: side road %d at node %d has a barrier" % [id, e, node])
		for b in c.faces.size():
			var across := Vector2(-c.dirs[b].y, c.dirs[b].x) * c.half_width
			for q in [c.faces[b], c.faces[b] + across, c.faces[b] - across]:
				assert_gt(_main_distance(t, q), c.half_width, "%s: barrier %d stands clear of the event road" % [id, b])


func test_a_barrier_is_a_wall_and_the_road_up_to_it_is_road() -> void:
	var t := _track("city:downtown_loop")
	var c := t.closures
	var car: CarStats = CarDb.load_file("res://data/cars.json").roster[0]
	var sim := VehicleSim.new()
	sim.configure(car, JsonData.load_physics(), JsonData.load_file("res://data/surfaces.json"))
	sim.attach(t)
	var d := c.dirs[0]
	sim.place(c.faces[0] - d * 2.0, atan2(d.x, -d.y))
	assert_eq(sim.surface_name, t.road_surface, "the side road before the barrier is not dirt")
	sim.model.vel = d * 15.0
	var furthest := 0.0
	for i in 60:
		sim.drive_player(0.0, false, 1.0 / 60.0)
		furthest = maxf(furthest, (sim.model.pos - c.faces[0]).dot(d))
	assert_gt(sim.wall_hits, 0, "contact counts as a wall hit")
	assert_lt(furthest, 0.6, "the car does not pass the barrier")


func test_respawn_from_a_side_road_returns_to_the_event_road() -> void:
	var t := _track("city:downtown_loop")
	var c := t.closures
	var car: CarStats = CarDb.load_file("res://data/cars.json").roster[0]
	var sim := VehicleSim.new()
	sim.configure(car, JsonData.load_physics(), JsonData.load_file("res://data/surfaces.json"))
	sim.attach(t)
	sim.place(c.faces[0] - c.dirs[0] * 1.0, 0.0)
	sim.respawn_to_road()
	assert_lt(_main_distance(t, sim.model.pos), 1.0)


func test_pursuit_has_no_barriers() -> void:
	for m in ["city", "suburban"]:
		assert_null(_track(m + ":pursuit").closures, m)


func test_boards_and_barriers_are_built_off_the_event_road() -> void:
	var t := _track("city:downtown_loop", true)
	assert_eq(int(t.dressing_stats.barriers), t.closures.faces.size())
	assert_gt(t.dressing.junction_turns().size(), 0, "the route turns at junctions")
	for nm in ["ChevronBoards", "SideBarriersRed", "SideBarriersWhite"]:
		var mmi := t.event_root.get_node(nm) as MultiMeshInstance3D
		for i in mmi.multimesh.instance_count:
			var p := mmi.multimesh.get_instance_transform(i).origin
			assert_gt(_main_distance(t, Vector2(p.x, p.z)), t.road_width * 0.5, "%s %d" % [nm, i])
