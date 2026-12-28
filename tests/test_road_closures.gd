extends GutTest
## MAP-06 acceptance: barriers close every paved opening beside a circuit or sprint, except parking lots.


func _track(id: String, with_meshes: bool = false) -> Track:
	var t := Track.new()
	add_child_autofree(t)
	t.load_from(Config.track_data(id), with_meshes, true)
	return t


func _sim(t: Track) -> VehicleSim:
	var sim := VehicleSim.new()
	sim.configure(CarDb.load_file("res://data/cars.json").roster[0], JsonData.load_physics(), JsonData.load_file("res://data/surfaces.json"))
	sim.attach(t)
	return sim


func _path_distance(path: PathSamples, p: Vector2) -> float:
	var i := path.nearest_index(p, -1)
	var a := Geometry2D.get_closest_point_to_segment(p, path.points[i], path.points[path.wrap_i(i + 1)])
	var b := Geometry2D.get_closest_point_to_segment(p, path.points[i], path.points[path.wrap_i(i - 1)])
	return minf(p.distance_to(a), p.distance_to(b))


## Widest paved stretch beside the event road that no block closes (m), and where.
func _widest_opening(t: Track) -> Array:
	var c := t.closures
	var path := c.event_path
	var index := RoadIndex.new()
	index.add([path])
	var worst := 0.0
	var where := Vector2.ZERO
	for side: float in [-1.0, 1.0]:
		var run := 0.0
		for i in (path.count if path.closed else path.count - 1):
			var a := path.points[i] + path.right_of(i) * side * (RoadClosures.LINE_M + 0.3)
			var j := path.wrap_i(i + 1)
			var b := path.points[j] + path.right_of(j) * side * (RoadClosures.LINE_M + 0.3)
			var n := maxi(ceili(a.distance_to(b) / 0.2), 1)
			for k in n:
				var p := a.lerp(b, float(k) / n)
				var on := (b - a).orthogonal().normalized() * -0.7 * side   # a block may stand a little farther out
				if t.surface.distance(p) < 0.0 and c.barrier_at(p) < 0 and c.barrier_at(p + on) < 0 and c.barrier_at(p - on) < 0 and not RoadClosures.in_lot(t.surface, p) and index.distance(p, 9.0) >= 8.0 and t.surface.exit_at(p) < 0:
					run += a.distance_to(b) / n
					if run > worst:
						worst = run
						where = p
				else:
					run = 0.0
	return [worst, where]


const GRID_M := 0.5   # finer than a barrier is deep (0.6 m), or the flood steps over one


## A car is 1.8 m wide at least: a slit between two blocks narrower than that lets nothing through.
func _car_meets_block(c: RoadClosures, p: Vector2) -> bool:
	for off: Vector2 in [Vector2.ZERO, Vector2(0.9, 0), Vector2(-0.9, 0), Vector2(0, 0.9), Vector2(0, -0.9)]:
		if c.barrier_at(p + off) >= 0:
			return true
	return false


## Paved ground a car can reach from the event road without passing a wall or a lot, farther out than the barrier line.
func _way_out(t: Track) -> Vector2:
	var c := t.closures
	var index := RoadIndex.new()
	index.add([c.event_path])
	var seen := {}
	var queue: Array[Vector2i] = []
	for p in c.event_path.points:
		var q := Vector2i((p / GRID_M).round())
		if not seen.has(q):
			seen[q] = true
			queue.append(q)
	while not queue.is_empty():
		var at: Vector2i = queue.pop_back()
		for step: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var q := at + step
			if seen.has(q):
				continue
			seen[q] = true
			var p := Vector2(q) * GRID_M
			if t.surface.distance(p) > -0.7 or _car_meets_block(c, p) or t.surface.exit_at(p) >= 0 or RoadClosures.in_lot(t.surface, p):
				continue
			if index.distance(p, 14.0) > 13.0:
				return p
			queue.append(q)
	return Vector2.INF


func test_every_event_is_closed_except_for_its_parking_lots() -> void:
	for rr in MapPack.all_routes():
		var id: String = rr.map + ":" + rr.route
		var t := _track(id)
		assert_not_null(t.closures, id)
		var gap := _widest_opening(t)
		assert_lte(gap[0], 1.0, "%s: opening of %.1f m at %s" % [id, gap[0], gap[1]])
		assert_eq(_way_out(t), Vector2.INF, "%s: a car can leave the event" % id)


func test_no_barrier_on_the_race_road_the_grid_or_a_lot() -> void:
	for rr in MapPack.all_routes():
		var id: String = rr.map + ":" + rr.route
		var t := _track(id)
		var c := t.closures
		for b in c.faces.size():
			var across := c.dirs[b].orthogonal() * c.halves[b]
			for q: Vector2 in [c.faces[b] + across, c.faces[b] - across, c.faces[b] + c.dirs[b] * c.depths[b] + across, c.faces[b] + c.dirs[b] * c.depths[b] - across]:
				assert_gt(_path_distance(t.main, q), t.road_width * 0.5, "%s: block %d" % [id, b])
			assert_between(c.halves[b] * 2.0, 0.5, 3.0, "%s: block %d is about 2 m wide" % [id, b])
		for i in t.main.count:
			assert_lt(c.barrier_at(t.main.points[i]), 0, "%s: sample %d" % [id, i])
		for slot in t.grid_slots.size():
			assert_lt(c.barrier_at(t.grid_pose(slot).pos), 0, "%s: grid slot %d" % [id, slot])


func test_sprints_are_closed_behind_the_start_and_past_the_finish() -> void:
	var capped := 0
	for rr in MapPack.all_routes():
		if bool(rr.rdef.closed):
			continue
		var id: String = rr.map + ":" + rr.route
		var t := _track(id)
		capped += t.closures.caps.size()
		for q in t.closures.caps:
			var d0 := q.distance_to(t.main.points[0])
			var d1 := q.distance_to(t.main.points[t.main.count - 1])
			assert_true(d0 >= 17.0 and d1 >= 24.0, "%s: end barrier at %.0f / %.0f m" % [id, d0, d1])
	assert_gt(capped, 8)


func test_a_barrier_is_a_wall_and_the_road_up_to_it_is_road() -> void:
	var t := _track("city:downtown_loop")
	var c := t.closures
	var sim := _sim(t)
	var tried := 0
	for b in range(0, c.faces.size(), 7):
		if t.surface.distance(c.faces[b]) > -2.0:
			continue
		tried += 1
		var d := c.dirs[b]
		sim.place(c.faces[b] - d * 4.0, atan2(d.x, -d.y))   # the nose is 2.5 m ahead of the middle
		assert_eq(sim.surface_name, t.road_surface, "the ground before the barrier is not dirt")
		var hits := sim.wall_hits
		sim.model.vel = d * 15.0
		var furthest := 0.0
		for i in 40:
			sim.drive_player(0.0, false, false, 1.0 / 60.0)
			furthest = maxf(furthest, (sim.model.pos - c.faces[b]).dot(d))
		assert_gt(sim.wall_hits, hits, "contact counts as a wall hit")
		assert_lt(furthest, 0.6, "the car does not pass block %d" % b)
	assert_gt(tried, 3)


func test_respawn_beside_a_barrier_returns_to_the_event_road() -> void:
	var t := _track("city:downtown_loop")
	var c := t.closures
	var sim := _sim(t)
	sim.place(c.faces[0] - c.dirs[0] * 0.5, 0.0)
	sim.respawn_to_road()
	assert_lt(_path_distance(t.main, sim.model.pos), 1.0)


func test_pursuit_has_no_barriers() -> void:
	for m in ["city", "suburban"]:
		assert_null(_track(m + ":pursuit").closures, m)


func test_the_drawn_blocks_are_the_wall_and_furniture_stands_clear() -> void:
	for id in ["city:downtown_loop", "closed_circuit:grand_circuit"]:
		var t := _track(id, true)
		var c := t.closures
		assert_eq(int(t.dressing_stats.barriers), c.faces.size())
		assert_gt(t.dressing.junction_turns().size() + 1, 0)
		var drawn := 0
		for nm in ["SideBarriersRed", "SideBarriersWhite"]:
			var items: Array = t.dressing.placed[nm]
			drawn += items.size()
			for i in items.size():
				var p: Vector3 = items[i].origin
				assert_gte(c.barrier_at(Vector2(p.x, p.z)), 0, "a drawn block is solid")
		assert_eq(drawn, c.faces.size())
		for nm in ["ChevronBoards", "Cones"]:
			var items: Array = t.dressing.placed.get(nm, [])
			for i in items.size():
				var p: Vector3 = items[i].origin
				assert_false(c.hides(Vector2(p.x, p.z), 0.2), "%s %d of %s is clear of the barriers" % [nm, i, id])
				assert_gt(_path_distance(t.main, Vector2(p.x, p.z)), t.road_width * 0.5, "%s %d" % [nm, i])
		for xf: Transform3D in t.flares._stands:
			assert_false(c.hides(Vector2(xf.origin.x, xf.origin.z), 0.3), "flare stand of %s is clear of the barriers" % id)


## A car held in one spot while its speed says it is driving: what happens when a block pushes it back the wrong way.
func test_no_block_pins_a_moving_car() -> void:
	var bad: Array[String] = []
	for id: String in ["dirt_rally:dirt_rally_loop", "city:downtown_loop"]:
		var t := _track(id)
		var sim := _sim(t)
		var c := t.closures
		for i in c.faces.size():
			var mid: Vector2 = c.faces[i] + c.dirs[i] * c.depths[i] * 0.5
			for turn in 8:
				var way := Vector2.from_angle(TAU * turn / 8.0)
				var from := mid - way * (c.halves[i] + c.depths[i] + 1.5)
				if t.wall_at(from, t.paved_lat(from, _path_distance(c.event_path, from))):
					continue
				sim.place(from, atan2(way.x, -way.y))
				sim.model.vel = way * 15.0
				var still := 0
				for k in 120:
					var was := sim.model.pos
					sim.drive_player(0.0, false, false, 1.0 / 60.0)
					still = still + 1 if sim.model.speed() > 8.0 and was.distance_to(sim.model.pos) < 0.02 else 0
					if still >= 45:
						bad.append("%s block %d turn %d at %s" % [id, i, turn, sim.model.pos])
						break
	assert_eq(bad.size(), 0, "\n".join(bad.slice(0, 12)))
