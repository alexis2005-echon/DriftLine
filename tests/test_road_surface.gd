extends GutTest
## MAP-09: one clean road surface per map. Every route drives on it, every grid stands on it, exits and lots work.


func _track(id: String, with_meshes: bool = false) -> Track:
	var t := Track.new()
	add_child_autofree(t)
	t.load_from(Config.track_data(id), with_meshes, true)
	return t


func test_every_route_and_every_grid_slot_is_on_the_road() -> void:
	for rr in MapPack.all_routes():
		var id: String = rr.map + ":" + rr.route
		var t := _track(id)
		assert_not_null(t.surface, id)
		var off := 0
		for p in t.main.points:
			if t.surface.distance(p) > -5.5:
				off += 1
		assert_eq(off, 0, id + ": 5.5 m of road on both sides, all the way")
		for k in t.grid_slots.size():
			var pose := t.grid_pose(k)
			assert_lt(t.surface.distance(pose.pos), -1.2, "%s: grid slot %d stands on the road" % [id, k])
			assert_false(t.wall_at(pose.pos, t.road_index.distance(pose.pos, 60.0)), "%s: grid slot %d is free" % [id, k])
		for i in t.main.count:   # nothing solid on the racing road
			if t.wall_at(t.main.points[i], 0.0):
				fail_test("%s: a wall on the road at %s" % [id, str(t.main.points[i])])
				break


func test_the_surface_has_no_overlapping_triangles() -> void:
	var id := "coastal"
	var s := RoadSurface.load_map(MapPack.definition(id), 7.0)
	var area := 0.0
	var by_kind := {}
	var back := 0
	for ch: Dictionary in s.data.chunks:
		var raw := Marshalls.base64_to_raw(ch.v)
		var ib := Marshalls.base64_to_raw(ch.i)
		for q in range(0, ib.size() / 2, 3):
			var v: Array[Vector2] = []
			for k in 3:
				var at := ib.decode_u16((q + k) * 2) * 6
				v.append(Vector2(raw.decode_u16(at), raw.decode_u16(at + 2)) / 200.0)
			var kind := raw[ib.decode_u16(q * 2) * 6 + 4]
			var a := (v[1] - v[0]).cross(v[2] - v[0]) * 0.5
			if a < 0.0:
				back += 1
			by_kind[kind] = float(by_kind.get(kind, 0.0)) + a
	assert_eq(back, 0, "every triangle shows its front to the sky")
	area = by_kind[RoadSurface.BODY] + by_kind[RoadSurface.LOT]
	var cells := 0
	for y in range(0, int(s._h * s._step), 2):
		for x in range(0, int(s._w * s._step), 2):
			if s.distance(Vector2(x + 1.0, y + 1.0)) < 0.0:
				cells += 1
	assert_almost_eq(area / (cells * 4.0), 1.0, 0.02, "the drawn road covers its outline exactly once")


func test_every_old_dead_end_is_a_parking_lot_or_a_closed_road() -> void:
	for id: String in ["mountain_pass", "city", "suburban", "coastal", "dirt_rally"]:
		var def := MapPack.definition(id)
		assert_gt(def.dead_ends.size(), 0, id)
		for k: String in def.dead_ends:
			var e: Dictionary = def.dead_ends[k]
			assert_true(e.deadEndType in ["parking_lot", "closed_road"], "%s dead end %s" % [id, k])
			if e.deadEndType == "parking_lot":
				assert_has(def.parking_lots[int(e.lot)].dead_end_ids.map(func(n: float) -> int: return int(n)), int(k))


func test_lots_are_drivable_and_their_parked_cars_are_solid() -> void:
	for spec: String in ["coastal:coastal_run", "mountain_pass:summit_run", "city:pursuit"]:
		var t := _track(spec)
		assert_gt(t.surface.lots.size(), 0, spec)
		for l in t.surface.lots:
			for out: float in [8.0, 12.0]:
				var p: Vector2 = l.c + l.u * out
				var lat := t.road_index.distance(p, 60.0)
				assert_lte(t.paved_lat(p, lat), 7.0, "%s: lot is road at %.0f m" % [spec, out])
				assert_false(t.wall_at(p, lat), "%s: open lot" % spec)
		var c := t.surface.cars[0]
		assert_true(t.wall_at(Vector2(c.x, c.y), 20.0), spec + ": a parked car stops a car")


func test_exit_roads_are_closed_by_a_wall() -> void:
	for spec: String in ["coastal:coastal_run", "city:pursuit", "dirt_rally:quarry_loop"]:
		var t := _track(spec)
		assert_gt(t.surface.exits.size(), 0, spec)
		for e in t.surface.exits:
			var across := Vector2(-e.dir.y, e.dir.x)
			for o: float in [-6.0, 0.0, 6.0]:
				assert_true(t.wall_at(e.at + e.dir * 1.0 + across * o, 0.0), spec + ": barrier")
			assert_gt(t.wall_normal(e.at + e.dir * 0.5, e.at, 0.0).dot(-e.dir), 0.9, "pushes the car back")


func test_the_road_lies_on_the_ground() -> void:
	var t := _track("mountain_pass:summit_run", true)
	var worst := 0.0
	for i in range(0, t.main.count, 3):
		var p := t.main.points[i]
		worst = maxf(worst, absf(t.surface.ground_y(p.x, p.y) - t.height_at(p)))
	assert_lt(worst, 0.12, "cars and road agree on the height")
