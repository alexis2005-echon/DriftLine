extends GutTest
## The car's body, not only its centre, stops at rails and barriers.

const MAP := "midnight_bayline"


func _sim(t: Track) -> VehicleSim:
	var sim := VehicleSim.new()
	sim.configure(Config.car(1), Config.physics, Config.surfaces)
	sim.attach(t)
	return sim


func _track() -> Track:
	var t := Track.new()
	autofree(t)
	t.load_from(Config.track_data(MAP + ":" + str(MapPack.definition(MAP).routes[0].id)), false, true)
	return t


func test_a_sliding_car_stays_fully_inside_the_rail() -> void:
	var t := _track()
	var sim := _sim(t)
	var out := Vector2.ZERO
	var from := Vector2.ZERO
	for i in range(20, t.main.count - 20, 4):   # a plain stretch with a parapet on the right
		var right := t.main.right_of(i)
		var edge := t.main.points[i] + right * (t.road_width * 0.5 + 2.6)
		if t.surface.distance(edge) > 2.4 and t.closures.barrier_at(edge) < 0 and t.surface.exit_at(edge) < 0:
			out = right
			from = t.main.points[i]
			break
	assert_ne(out, Vector2.ZERO)
	sim.place(from, atan2(out.x, -out.y) + PI * 0.5)   # sideways to the rail
	sim.model.vel = out * 20.0
	for tick in 90:
		sim.model.vel = out * 12.0
		sim.drive_player(0.0, true, false, 1.0 / 60.0)
		sim.model.heading = atan2(out.x, -out.y) + PI * 0.5
		for k in 6:
			var q := sim._body_point(k)
			assert_lte(t.surface.distance(q), DeckMap.WALL_M + 0.15, "tick %d point %d" % [tick, k])
		if is_failing():
			return


func test_a_fast_car_does_not_pass_a_thin_barrier() -> void:
	var t := _track()
	var sim := _sim(t)
	var face := t.closures.faces[0]
	var dir := t.closures.dirs[0]
	t.closures.depths[0] = 0.6
	sim.place(face - dir * 12.0, atan2(dir.x, -dir.y))
	for tick in 30:
		sim.model.vel = dir * 100.0 if tick < 10 else sim.model.vel
		sim.drive_player(0.0, false, false, 1.0 / 60.0)
		assert_lt((sim.model.pos - face).dot(dir), 0.0, "tick %d" % tick)
		if is_failing():
			return
	assert_gt(sim.wall_hits, 0)
