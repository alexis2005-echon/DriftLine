extends GutTest
## Rework part 1: the calculation fixes.

const DT := 1.0 / 60.0


func _track(map: String) -> Track:
	var t := Track.new()
	autofree(t)
	t.load_from(Config.track_data(map + ":" + str(MapPack.definition(map).routes[0].id)), false, true)
	return t


func _sim(t: Track) -> VehicleSim:
	var sim := VehicleSim.new()
	sim.configure(Config.car(1), Config.physics, Config.surfaces)
	sim.attach(t)
	return sim


func test_the_road_wear_numbers_are_read_once() -> void:
	assert_true(is_same(RoadWear.config(), RoadWear.config()))


func test_a_car_in_the_middle_of_the_road_skips_the_body_sweep() -> void:
	var t := _track("midnight_bayline")
	var sim := _sim(t)
	var skipped := 0
	for i in range(20, t.main.count - 20, 10):
		sim.place(t.main.points[i], t.main.heading_of(i))
		sim.update_roads()
		skipped += int(sim.clear_of_walls(sim.model.pos))
	assert_gt(skipped, 0)


## The skip is only safe if it never says "clear" about a place where the full sweep finds a wall.
func test_the_skip_never_hides_a_wall() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for map: String in ["midnight_bayline", "ironhook_port", "city"]:
		var t := _track(map)
		var sim := _sim(t)
		var clear := 0
		var wrong := 0
		for n in 3000:
			var i := rng.randi_range(0, t.main.count - 1)
			var from := t.main.points[i] + t.main.right_of(i) * rng.randf_range(-12.0, 12.0)
			sim.place(from, rng.randf_range(-PI, PI))
			sim.update_roads()
			sim.model.pos = from + Vector2.from_angle(rng.randf_range(-PI, PI)) * rng.randf_range(0.0, 1.0)
			if not sim.clear_of_walls(from):
				continue
			clear += 1
			var to := sim.model.pos
			for k in 5:
				sim.model.pos = from.lerp(to, k / 4.0)
				wrong += int(sim._contact())
		assert_gt(clear, 100, map + " skips some")
		assert_eq(wrong, 0, map)


func test_a_barrier_or_a_parked_car_near_the_car_stops_the_skip() -> void:
	var t := _track("midnight_bayline")
	assert_true(t.closures.near(t.closures.faces[0], 3.0))
	assert_false(t.closures.near(Vector2(-5000, -5000), 3.0))
	var port := _track("ironhook_port")
	for c in port.surface.cars.slice(0, 20):
		assert_true(port.surface.solid_near(Vector2(c.x, c.y), 1.0))
	assert_false(port.surface.solid_near(Vector2(-5000, -5000), 3.0))


func test_a_rival_decides_at_20_hz_and_loses_no_time() -> void:
	var a := AIDriver.new()
	a.think_every = 3
	a.think_phase = 1
	var got := 0.0
	var times := 0
	for tick in 60:
		var step := a.due(DT)
		got += step
		times += int(step > 0.0)
	assert_between(times, 20, 21)
	assert_almost_eq(got, 1.0, 3.0 * DT)


func test_two_rivals_do_not_decide_on_the_same_tick() -> void:
	var a := AIDriver.new()
	var b := AIDriver.new()
	for d: AIDriver in [a, b]:
		d.think_every = 3
	b.think_phase = 1
	a.due(DT)   # the first tick after a placement always decides
	b.due(DT)
	for tick in 30:
		var first := a.due(DT)
		var second := b.due(DT)   # both are asked every tick
		assert_false(first > 0.0 and second > 0.0, "tick %d" % tick)


func test_a_prebuilt_strip_moves_to_where_a_new_one_would_be() -> void:
	var t := _track("suburban")
	for kind: String in [RoadHazard.SPIKES, RoadHazard.BLOCK]:
		var fresh := RoadHazard.new()
		var pooled := RoadHazard.new()
		add_child_autofree(fresh)
		add_child_autofree(pooled)
		fresh.setup(t, t.main, kind, 220.0, -1)
		pooled.setup(t, t.main, kind, 0.0, 1)
		pooled.stow()
		assert_false(pooled.visible)
		pooled.lay(t, t.main, 220.0, -1)
		assert_true(pooled.visible)
		assert_eq(pooled.get_child_count(), fresh.get_child_count(), kind)
		for i in fresh.get_child_count():
			var p := fresh.get_child(i) as Node3D
			var q := pooled.get_child(i) as Node3D
			assert_almost_eq(q.position, p.position, Vector3.ONE * 0.01, "%s child %d" % [kind, i])
			assert_almost_eq(q.rotation.y, p.rotation.y, 0.001, "%s child %d" % [kind, i])


func test_the_catch_up_steps_are_limited() -> void:
	Prefs.apply_config()
	assert_eq(Engine.max_physics_steps_per_frame, int(Config.settings.max_physics_steps))
	assert_lte(Engine.max_physics_steps_per_frame, 3)


func test_a_far_car_is_one_piece() -> void:
	var node := CarModels.instance_for(1, Config.car_models)
	add_child_autofree(node)
	var far := CarFar.fit(node, 60.0)
	assert_not_null(far)
	assert_lte(far.mesh.get_surface_count(), 2)
	assert_eq(far.visibility_range_begin, 60.0)
	for mi: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		if mi != far:
			assert_eq(mi.visibility_range_end, 60.0, str(mi.name))


func test_an_unseen_car_does_not_lean() -> void:
	var t := _track("suburban")
	var c := CarController.new()
	add_child_autofree(c)
	c.setup(t, 1, false)
	c.place({"pos": t.main.points[30], "heading": t.main.heading_of(30)})
	c.set_seen(false)
	c.model.vel = Vector2.from_angle(c.model.heading - PI * 0.5) * 20.0
	for i in 10:
		c.model.heading += 0.04
		c._apply_transform(DT)
	assert_eq(c.motion.roll, 0.0)
	c.set_seen(true)
	for i in 10:
		c.model.heading += 0.04
		c._apply_transform(DT)
	assert_ne(c.motion.roll, 0.0)


func test_clock_and_traffic_files_are_read_once() -> void:
	assert_true(is_same(WorldClock.load_config(), WorldClock.load_config()))
	assert_true(is_same(RoadTraffic.config(), RoadTraffic.config()))
