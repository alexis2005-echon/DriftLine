extends GutTest
## MAP-05: one road graph per map; routes are connected edge paths lying on its roads. Data only.

const ON_ROAD_M := 1.0


func _line(road: Array, m: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for q: Array in road:
		out.append(Vector2(q[0], q[1]) * m)
	return out


func _off_road(p: Vector2, roads: Array) -> float:
	var best := INF
	for line: PackedVector2Array in roads:
		for i in line.size() - 1:
			best = minf(best, p.distance_to(Geometry2D.get_closest_point_to_segment(p, line[i], line[i + 1])))
			if best < 0.2:
				return best
	return best


func test_every_edge_joins_two_nodes() -> void:
	for id in MapPack.MAP_IDS:
		var def := MapPack.definition(id)
		var m := MapPack.mpp(def)
		var nodes: Array = def.graph.nodes
		assert_eq(def.graph.edges.size(), def.roads_px.size(), "%s: one road per edge" % id)
		for k in def.graph.edges.size():
			var e: Array = def.graph.edges[k]
			var road := _line(def.roads_px[k], m)
			for side in 2:
				var n := int(e[side])
				assert_true(n >= 0 and n < nodes.size(), "%s edge %d has node %d" % [id, k, n])
				var end := road[0] if side == 0 else road[road.size() - 1]
				assert_lt(end.distance_to(Vector2(nodes[n][0], nodes[n][1]) * m), 0.5, "%s edge %d ends on its node" % [id, k])


func test_every_route_is_a_connected_edge_path() -> void:
	for r in MapPack.all_routes():
		var spec: String = "%s:%s" % [r.map, r.route]
		var edges: Array = r.def.graph.edges
		var used: Array = r.rdef.edges
		assert_gt(used.size(), 0, "%s has an edge list" % spec)
		for i in used.size():
			if i == used.size() - 1 and not r.rdef.closed:
				break
			var a: Array = used[i]
			var b: Array = used[(i + 1) % used.size()]
			var leaves := int(edges[int(a[0])][1 if int(a[1]) > 0 else 0])
			var enters := int(edges[int(b[0])][0 if int(b[1]) > 0 else 1])
			assert_eq(leaves, enters, "%s: edge %d joins edge %d" % [spec, int(a[0]), int(b[0])])


func test_route_points_lie_on_roads_except_inside_junctions() -> void:
	for r in MapPack.all_routes():
		var spec: String = "%s:%s" % [r.map, r.route]
		var m := MapPack.mpp(r.def)
		var roads: Array = []
		for k: Array in r.rdef.edges:
			roads.append(_line(r.def.roads_px[int(k[0])], m))
		var worst := 0.0
		for p in _line(r.rdef.points_px, m):
			var inside := false
			for j: Dictionary in r.def.junctions:
				if p.distance_to(Vector2(j.px[0], j.px[1]) * m) <= float(j.radius_m):
					inside = true
					break
			if not inside:
				worst = maxf(worst, _off_road(p, roads))
		assert_lt(worst, ON_ROAD_M, "%s: furthest point from its road %.2f m" % [spec, worst])


func test_no_building_stands_on_a_road_or_junction() -> void:
	for id in MapPack.MAP_IDS:
		var def := MapPack.definition(id)
		var m := MapPack.mpp(def)
		var half := float(def.road_width_m) * 0.5
		var roads: Array = []
		for line: Array in (def.roads_px as Array) + (def.turns_px as Array):
			roads.append(_line(line, m))
		var bad := 0
		for b: Array in def.buildings_px:
			var rect := Rect2(float(b[0]) * m, float(b[1]) * m, float(b[2]) * m, float(b[3]) * m)
			var c := rect.get_center()
			for line: PackedVector2Array in roads:
				for i in line.size() - 1:
					if c.distance_squared_to(line[i]) > 900.0:
						continue
					var q := Geometry2D.get_closest_point_to_segment(c, line[i], line[i + 1])
					if q.distance_to(q.clamp(rect.position, rect.end)) < half:
						bad += 1
		assert_eq(bad, 0, "%s: buildings inside the road" % id)


# --- the complete map (world layer) ------------------------------------------------------------

func _built(spec: String) -> Track:
	var t := Track.new()
	add_child_autofree(t)
	t.load_from(Config.track_data(spec), true, true)
	return t


## A signature of everything under a node that does not depend on the order it was made in.
func _signature(node: Node) -> Array:
	var out: Array = []
	for c in node.get_children():
		var row := [c.get_class()]
		if c is MeshInstance3D and (c as MeshInstance3D).mesh is ArrayMesh:
			var mesh := (c as MeshInstance3D).mesh as ArrayMesh
			row.append(hash(mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]))
		if c is MultiMeshInstance3D:
			row.append((c as MultiMeshInstance3D).multimesh.instance_count)
		if c is Node3D:
			row.append((c as Node3D).position.snapped(Vector3.ONE * 0.01))
		row.append(_signature(c))
		out.append(str(row))
	out.sort()
	return out


func test_the_world_is_identical_for_two_events_on_the_same_map() -> void:
	for pair: Array in [["city:downtown_loop", "city:bridge_run"], ["closed_circuit:closed_circuit_lap", "closed_circuit:grand_circuit"]]:
		var a := _built(pair[0])
		var b := _built(pair[1])
		assert_eq(hash(_signature(a.world_root)), hash(_signature(b.world_root)), "%s and %s share one world" % pair)
		assert_eq(a.tree_points, b.tree_points, "%s: same trees" % pair[0])
		assert_eq(a.terrain.heights, b.terrain.heights, "%s: same ground" % pair[0])
		assert_ne(hash(_signature(a.event_root)), hash(_signature(b.event_root)), "%s: the event layer differs" % pair[0])


func test_no_tree_or_prop_stands_within_the_road() -> void:
	var cfg := JsonData.load_file("res://data/props.json")
	for id in MapPack.MAP_IDS:
		var t := _built("%s:%s" % [id, MapPack.definition(id).routes[0].id])
		var half := t.road_width * 0.5
		var trees := 0
		for p in t.tree_points:
			if t.road_index.distance(p, half + 2.0) < half:
				trees += 1
		var props := 0
		for q: Dictionary in PropPlacer.place(t, cfg, 1.0):
			if not q.has("works") and t.road_index.distance(q.pos, half + 2.0) < half:
				props += 1
		if id != "ironhook_port":   # a port: containers and cranes, no trees
			assert_gt(t.tree_points.size(), 0, id + " has trees")
		assert_eq(trees, 0, id + ": trees in the road")
		assert_eq(props, 0, id + ": props in the road")


func test_the_new_roads_are_gentle_dry_and_free_of_cliffs() -> void:
	for m in ["coastal", "closed_circuit"]:
		var def := MapPack.definition(m)
		var added: Array = def.get("new_edges", [])
		assert_gt(added.size(), 2, "%s: new roads" % m)
		var t := Track.new()
		add_child_autofree(t)
		t.load_from(Config.track_data("%s:%s" % [m, def.routes[0].id]), false, true)
		for e in added:
			var road: PathSamples = t.world_roads[int(e)]
			var steepest := 0.0
			var bad := 0
			var span := 6   # 12 m
			for i in road.count:
				var p := road.points[i]
				if t.terrain.is_water(p.x, p.y) or t.terrain.is_cliff(p.x, p.y):
					bad += 1
				if i >= span:
					var run := road.points[i].distance_to(road.points[i - span])
					if run > 6.0:
						steepest = maxf(steepest, absf(t.height_at(p) - t.height_at(road.points[i - span])) / run)
			assert_eq(bad, 0, "%s edge %d: on water or a cliff" % [m, e])
			assert_lte(steepest, 0.12, "%s edge %d: slope" % [m, e])


func test_coastal_houses_stand_at_least_8_m_from_any_road() -> void:
	var def := MapPack.definition("coastal")
	var m := MapPack.mpp(def)
	assert_gt(def.buildings_px.size(), 0, "a few houses")
	var t := Track.new()
	add_child_autofree(t)
	t.load_from(Config.track_data("coastal:coastal_run"), false, true)
	for b: Array in def.buildings_px:
		var box := Rect2(float(b[0]) * m, float(b[1]) * m, float(b[2]) * m, float(b[3]) * m)
		for q in [box.position, box.end, Vector2(box.end.x, box.position.y), Vector2(box.position.x, box.end.y)]:
			assert_gte(t.road_index.distance(q, 30.0), t.road_width * 0.5 + 8.0, "house at %s" % str(box.position))


func test_new_events_follow_the_event_rules() -> void:
	var existing := ["summit_run", "ridge_loop", "downtown_loop", "riverside_loop", "bridge_run", "hilltop_loop", "cul_de_sac_sprint", "pond_run", "closed_circuit_lap", "grand_circuit", "coastal_run", "dirt_rally_loop"]
	var added := 0
	for rr in MapPack.all_routes():
		if existing.has(rr.route):
			continue
		added += 1
		var id: String = rr.map + ":" + rr.route
		var m := MapPack.mpp(rr.def)
		var used := {}
		for step: Array in rr.rdef.edges:
			assert_false(used.has(int(step[0])), "%s: road %d used twice" % [id, step[0]])
			used[int(step[0])] = true
		assert_gte(float(rr.rdef.min_radius_m), 12.95, id + ": tightest turn")
		var degree := {}
		for e: Array in rr.def.graph.edges:
			for n in e:
				degree[int(n)] = int(degree.get(int(n), 0)) + 1
		var pts: Array = rr.rdef.points_px
		var at := func(i: int) -> Vector2: return Vector2(pts[posmod(i, pts.size())][0], pts[posmod(i, pts.size())][1]) * m
		if rr.rdef.closed:
			assert_eq(int(rr.rdef.laps), 1 if float(rr.rdef.length_m) > 2500.0 else 2 if float(rr.rdef.length_m) > 1600.0 else 3, id + ": laps")
			# the line stands on a straight: 36 m behind it to 20 m ahead stay within 2 m of one chord
			var a: Vector2 = at.call(-9)
			var b: Vector2 = at.call(5)
			for i in range(-9, 6):
				var p: Vector2 = at.call(i)
				assert_lt(p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b)), 2.0, id + ": start line on a straight")
		else:
			for n: int in degree:
				if degree[n] >= 3:
					var node := Vector2(rr.def.graph.nodes[n][0], rr.def.graph.nodes[n][1]) * m
					assert_gte(at.call(0).distance_to(node), 30.0, id + ": start clear of junctions")
					assert_gte(at.call(pts.size() - 1).distance_to(node), 30.0, id + ": finish clear of junctions")
		assert_eq(rr.rdef.tiers, ["F", "S"], id + ": tiers")   # dirt events are open to every car
	assert_eq(added, 42, "every planned event is in")
