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
