extends GutTest
## SYS-03 corner speed and braking maths of AI cars, and the player's car, which never brakes by itself.


func test_v_safe_from_curvature_hairpin_and_dirt() -> void:
	# R = 15 m, mu 1.0: sqrt(9.81 * 15) * 1.15
	assert_almost_eq(CornerSpeed.v_safe(1.0 / 15.0, 1.0, 0.15), sqrt(9.81 * 15.0) * 1.15, 0.01)
	var asphalt := CornerSpeed.v_safe(1.0 / 30.0, 1.0, 0.15)
	var dirt := CornerSpeed.v_safe(1.0 / 30.0, 0.75, 0.15)
	assert_almost_eq(dirt / asphalt, sqrt(0.75), 0.001)


func test_straight_never_brakes() -> void:
	var vs := CornerSpeed.v_safe(0.0, 1.0, 0.15)
	assert_eq(vs, INF)
	assert_eq(CornerSpeed.brake_decel(30.0, vs, 3.0, 18.0, false), 0.0)


func test_brake_proportional_capped_off_during_boost_and_window_wraps() -> void:
	assert_almost_eq(CornerSpeed.brake_decel(20.0, 18.0, 3.0, 18.0, false), 6.0, 0.001)
	assert_eq(CornerSpeed.brake_decel(40.0, 10.0, 3.0, 18.0, false), 18.0)
	assert_eq(CornerSpeed.brake_decel(40.0, 10.0, 3.0, 18.0, true), 0.0)
	var k := PackedFloat32Array([0.0, 0.0, 0.0, -0.05, 0.0, 0.01])
	assert_almost_eq(CornerSpeed.max_abs_curvature(k, 4, 2), 0.01, 0.0001)
	assert_almost_eq(CornerSpeed.max_abs_curvature(k, 5, 5), 0.05, 0.0001)


func _hairpin() -> Track:
	var track := Track.new()
	track.load_from({"closed": false, "road_width": 14.0, "sample_spacing_m": 2.0, "grid": {"slots": [[0.0, 0.0]]},
		"control_points": [[0, 0], [150, 0], [300, 0], [340, 0], [358, 18], [340, 36], [300, 36], [150, 36], [0, 36]]}, false)
	return track


func _sim(track: Track) -> VehicleSim:
	var sim := VehicleSim.new()
	sim.configure(CarDb.load_file("res://data/cars.json").roster[0], JsonData.load_physics(), JsonData.load_file("res://data/surfaces.json"))
	sim.attach(track)
	sim.place(Vector2(0, 0), PI * 0.5)
	sim.model.vel = Vector2(sim.model.top_speed * 0.8, 0.0)
	return sim


func test_the_player_never_brakes_without_input() -> void:
	var track := _hairpin()
	var sim := _sim(track)
	var last := sim.model.speed()
	for i in 60 * 20:   # down the straight and off through the hairpin
		sim.drive_player(0.0, false, false, 1.0 / 60.0)
		if sim.brake_decel != 0.0 or sim.braking or sim.model.speed() < last - 0.0001:
			fail_test("slowed at tick %d" % i)
			return
		last = sim.model.speed()
	assert_almost_eq(last, sim.model.top_speed, 0.5)
	track.free()


func test_a_rival_brakes_for_a_hairpin_and_stays_on_the_road() -> void:
	var track := _hairpin()
	var sim := _sim(track)
	var ai := AIDriver.new()
	ai.configure(JsonData.load_file("res://data/ai.json"), "F", 1, sim.model.top_speed)
	ai.mistake_per_s = 0.0
	ai.set_route(track.main, sim.model.pos)
	var slowest := INF
	var widest := 0.0
	var braked := false
	for i in 60 * 60:
		sim.drive_ai(ai, 0.0, 1.0 / 60.0)
		braked = braked or sim.brake_decel > 0.0
		slowest = minf(slowest, sim.model.speed())
		widest = maxf(widest, sim.main_lat)
		if sim.main_idx > track.main.count - 10:
			break
	assert_true(braked)
	assert_lt(slowest, sim.model.top_speed * 0.75)
	assert_lt(widest, 6.0, "on the road")
	track.free()


func test_a_rival_pulls_the_handbrake_only_where_grip_is_not_enough() -> void:
	var track := _hairpin()
	var sim := _sim(track)
	var ai := AIDriver.new()
	ai.configure(JsonData.load_file("res://data/ai.json"), "S", 1, sim.model.top_speed)
	ai.mistake_per_s = 0.0
	ai.speed_scale = 1.15   # faster than the tyres can turn
	ai.set_route(track.main, sim.model.pos)
	var pulled := 0
	for i in 60 * 60:
		sim.drive_ai(ai, 0.0, 1.0 / 60.0)
		if ai.handbrake:
			pulled += 1
			assert_gt(track.main.peak_curvature_ahead(maxi(ai.idx - 20, 0), 80.0), 0.01, "near the hairpin only")
		if sim.main_idx > track.main.count - 10:
			break
	assert_between(pulled, 10, 60 * 5)
	assert_false(ai.handbrake, "let go")
	track.free()


func test_swipe_28_percent_is_full_lock_deadzone_zero_release_eases() -> void:
	assert_eq(SwipeSteer.steer_from_offset(0.28, 0.04, 0.28, 1.35), 1.0)
	assert_eq(SwipeSteer.steer_from_offset(-0.40, 0.04, 0.28, 1.35), -1.0)
	assert_eq(SwipeSteer.steer_from_offset(0.03, 0.04, 0.28, 1.35), 0.0)
	var s := 1.0
	for i in 8:   # 0.12 s at 60 Hz = 7.2 ticks
		s = SwipeSteer.ease_release(s, 1.0, 1.0 / 60.0, 0.12)
	assert_eq(s, 0.0)
