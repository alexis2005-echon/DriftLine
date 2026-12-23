extends GutTest
## ENV-12 visual body motion. +roll leans left, +pitch lifts the nose, +steer turns the wheels right.

const DT := 1.0 / 60.0
const R := 0.3

var _cfg: Dictionary = JsonData.load_file("res://data/feedback.json").get("body_motion", {})


func _motion() -> BodyMotion:
	var b := BodyMotion.new()
	b.configure(_cfg)
	return b


func _run(b: BodyMotion, seconds: float, yaw_rate: float, accel: float, dt: float = DT) -> void:
	for i in roundi(seconds / dt):
		b.tick(20.0, yaw_rate, accel, signf(yaw_rate), false, R, dt)


func test_right_turn_leans_left_and_braking_dips_the_nose() -> void:
	var b := _motion()
	_run(b, 1.0, 1.0, 0.0)
	assert_gt(b.roll, deg_to_rad(1.0))
	assert_lte(b.roll, deg_to_rad(6.1))
	assert_gt(b.steer, 0.0)
	_run(b, 1.0, 0.0, -12.0)
	assert_lt(b.pitch, deg_to_rad(-1.0))
	_run(b, 1.0, 0.0, 12.0)
	assert_gt(b.pitch, deg_to_rad(1.0))


func test_a_hit_wobbles_more_than_a_graze_and_settles() -> void:
	var hit := _motion()
	var graze := _motion()
	hit.kick(Vector2.RIGHT, 12.0)
	graze.kick(Vector2.RIGHT, 2.0)
	var peak_hit := 0.0
	var peak_graze := 0.0
	for i in 20:
		hit.tick(0.0, 0.0, 0.0, 0.0, false, R, DT)
		graze.tick(0.0, 0.0, 0.0, 0.0, false, R, DT)
		peak_hit = maxf(peak_hit, -hit.roll)
		peak_graze = maxf(peak_graze, -graze.roll)
	assert_gt(peak_graze, 0.0, "leans into a hit on the right")
	assert_gt(peak_hit, peak_graze * 2.0)
	for i in 180:
		hit.tick(0.0, 0.0, 0.0, 0.0, false, R, DT)
	assert_almost_eq(hit.roll, 0.0, 0.002)
	assert_almost_eq(hit.pitch, 0.0, 0.002)


func test_reduced_motion_keeps_only_the_wheels() -> void:
	var b := _motion()
	b.reduced = true
	b.kick(Vector2.RIGHT, 12.0)
	_run(b, 0.5, 1.5, -15.0)
	assert_eq(b.roll, 0.0)
	assert_eq(b.pitch, 0.0)
	assert_gt(b.steer, 0.0)
	assert_ne(b.spin, 0.0)


func test_stable_at_any_dt_and_spin_is_capped() -> void:
	var b := _motion()
	b.kick(Vector2.ONE, 30.0)
	for i in 40:
		b.tick(60.0, 3.0, 40.0, 1.0, true, R, 0.5)
		assert_lt(absf(b.roll), 0.3)
		assert_lt(absf(b.pitch), 0.3)
	b.reset()
	b.tick(60.0, 0.0, 0.0, 0.0, false, R, DT)
	assert_between(b.spin, 0.01, float(_cfg.get("spin_max_rad", 0.0)) + 0.001)


func test_front_wheels_counter_steer_in_a_drift() -> void:
	var b := _motion()
	var settle := func(steer: float, slip_deg: float) -> float:
		b.reset()
		for i in 30:
			b.tick(20.0, 1.0, 0.0, steer, false, R, DT, deg_to_rad(slip_deg))
		return rad_to_deg(b.steer)
	# +slip = the car moves to the right of its nose, so a right-hand drift has negative slip
	assert_gt(settle.call(0.5, -3.0), 10.0, "small slip: wheels follow the steering")
	assert_almost_eq(settle.call(0.5, -15.0), -15.0, 0.5, "right drift: wheels point left, along the travel")
	assert_almost_eq(settle.call(-0.5, 15.0), 15.0, 0.5, "left drift: mirrored")
	assert_almost_eq(settle.call(1.0, -40.0), -28.0, 0.5, "never past full lock")
