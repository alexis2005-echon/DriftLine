extends GutTest
## GDM-04 auto-brake maths + GDM-03 steer curve. Pure logic only.


func test_v_safe_from_curvature_hairpin_and_dirt() -> void:
	# R = 15 m, mu 1.0: sqrt(9.81 * 15) * 1.15
	assert_almost_eq(AutoBrake.v_safe(1.0 / 15.0, 1.0, 0.15), sqrt(9.81 * 15.0) * 1.15, 0.01)
	var asphalt := AutoBrake.v_safe(1.0 / 30.0, 1.0, 0.15)
	var dirt := AutoBrake.v_safe(1.0 / 30.0, 0.75, 0.15)
	assert_almost_eq(dirt / asphalt, sqrt(0.75), 0.001)


func test_straight_never_brakes() -> void:
	var vs := AutoBrake.v_safe(0.0, 1.0, 0.15)
	assert_eq(vs, INF)
	assert_eq(AutoBrake.brake_decel(30.0, vs, 3.0, 18.0, false), 0.0)


func test_brake_proportional_capped_off_during_boost_and_window_wraps() -> void:
	assert_almost_eq(AutoBrake.brake_decel(20.0, 18.0, 3.0, 18.0, false), 6.0, 0.001)
	assert_eq(AutoBrake.brake_decel(40.0, 10.0, 3.0, 18.0, false), 18.0)
	assert_eq(AutoBrake.brake_decel(40.0, 10.0, 3.0, 18.0, true), 0.0)
	var k := PackedFloat32Array([0.0, 0.0, 0.0, -0.05, 0.0, 0.01])
	assert_almost_eq(AutoBrake.max_abs_curvature(k, 4, 2), 0.01, 0.0001)
	assert_almost_eq(AutoBrake.max_abs_curvature(k, 5, 5), 0.05, 0.0001)


func test_hairpin_at_top_speed_apex_within_5_percent_of_v_safe() -> void:
	var physics := JsonData.load_physics()
	var surfaces := JsonData.load_file("res://data/surfaces.json")
	var car: CarStats = CarDb.load_file("res://data/cars.json").roster[0]
	var track := Track.new()
	track.load_from({"closed": false, "road_width": 14.0, "sample_spacing_m": 2.0, "grid": {"slots": [[0.0, 0.0]]},
		"control_points": [[0, 0], [150, 0], [300, 0], [340, 0], [358, 18], [340, 36], [300, 36], [150, 36], [0, 36]]}, false)
	var path := track.main
	var apex_idx := 0
	for i in path.count:
		if absf(path.kappas[i]) > absf(path.kappas[apex_idx]):
			apex_idx = i
	var vs := AutoBrake.v_safe(path.kappas[apex_idx], 1.0, 0.15)
	var sim := VehicleSim.new()
	sim.configure(car, physics, surfaces)
	sim.attach(track)
	sim.place(Vector2(0, 0), PI * 0.5)
	sim.model.vel = Vector2(sim.model.top_speed, 0.0)   # arrive at top speed, no input but steering
	var ai := AIDriver.new()
	ai.configure({}, "F", 1, sim.model.top_speed)
	ai.drift_kappa = 99.0
	ai.set_route(path, sim.model.pos)
	var apex_speed := 0.0
	for i in 60 * 40:
		ai.drive(sim.model, 1.0, 9.81, 0.0, 1.0 / 60.0)   # steering only; the player auto-brake does the braking
		sim.drive_player(ai.steer, false, false, 1.0 / 60.0)
		if sim.main_idx >= apex_idx:
			apex_speed = sim.model.speed()
			break
	assert_gt(apex_speed, 1.0, "reached the apex")
	assert_lte(apex_speed, vs * 1.05)


func test_swipe_28_percent_is_full_lock_deadzone_zero_release_eases() -> void:
	assert_eq(SwipeSteer.steer_from_offset(0.28, 0.04, 0.28, 1.35), 1.0)
	assert_eq(SwipeSteer.steer_from_offset(-0.40, 0.04, 0.28, 1.35), -1.0)
	assert_eq(SwipeSteer.steer_from_offset(0.03, 0.04, 0.28, 1.35), 0.0)
	var s := 1.0
	for i in 8:   # 0.12 s at 60 Hz = 7.2 ticks
		s = SwipeSteer.ease_release(s, 1.0, 1.0 / 60.0, 0.12)
	assert_eq(s, 0.0)


func test_assist_calibrator_less_and_more() -> void:
	var cfg: Dictionary = JsonData.load_file("res://data/settings.json").assist
	var mid := AutoBrake.calibrate(0.0, 3.0, 0.15, cfg)
	assert_eq(mid.brake_pct, 100)
	assert_eq(mid.corner_pct, 100)
	var more := AutoBrake.calibrate(1.0, 3.0, 0.15, cfg)
	var less := AutoBrake.calibrate(-1.0, 3.0, 0.15, cfg)
	assert_gt(more.k_b, mid.k_b, "more assist brakes harder")
	assert_lt(more.allowance, mid.allowance, "more assist takes corners slower")
	assert_lt(less.k_b, mid.k_b)
	assert_gt(less.allowance, mid.allowance)
	assert_eq(AutoBrake.calibrate(5.0, 3.0, 0.15, cfg).k_b, more.k_b, "level is clamped")
