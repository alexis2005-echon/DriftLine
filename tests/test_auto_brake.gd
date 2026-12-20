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


func test_swipe_28_percent_is_full_lock_deadzone_zero_release_eases() -> void:
	assert_eq(SwipeSteer.steer_from_offset(0.28, 0.04, 0.28, 1.35), 1.0)
	assert_eq(SwipeSteer.steer_from_offset(-0.40, 0.04, 0.28, 1.35), -1.0)
	assert_eq(SwipeSteer.steer_from_offset(0.03, 0.04, 0.28, 1.35), 0.0)
	var s := 1.0
	for i in 8:   # 0.12 s at 60 Hz = 7.2 ticks
		s = SwipeSteer.ease_release(s, 1.0, 1.0 / 60.0, 0.12)
	assert_eq(s, 0.0)
