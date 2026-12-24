extends GutTest
## GDM-19: tow zone, timing, reset, and what the strength does to the car.

const DT := 1.0 / 60.0
const AHEAD := Vector2(0, -1)   # travel direction used below


func _slip() -> Slipstream:
	var s := Slipstream.new()
	s.configure(JsonData.load_file("res://data/physics.json").slipstream)
	return s


func _tow(behind: float, side: float = 0.0, deg: float = 0.0, spd: float = 25.0, lead_spd: float = 25.0) -> bool:
	return _slip().in_tow(Vector2.ZERO, AHEAD.rotated(deg_to_rad(deg)) * spd, AHEAD * behind + Vector2(side, 0), AHEAD * lead_spd)


func test_tow_zone() -> void:
	assert_true(_tow(5.1))
	assert_true(_tow(19.9))
	assert_true(_tow(10.0, 1.7))
	assert_true(_tow(10.0, -1.7, 24.0))
	assert_false(_tow(4.0), "too close")
	assert_false(_tow(21.0), "too far")
	assert_false(_tow(-10.0), "in front of the lead")
	assert_false(_tow(10.0, 2.0), "beside")
	assert_false(_tow(10.0, 0.0, 30.0), "crossing")
	assert_false(_tow(10.0, 0.0, 0.0, 14.0), "player too slow")
	assert_false(_tow(10.0, 0.0, 0.0, 25.0, 11.0), "lead too slow")


func _run(s: Slipstream, towed: bool, seconds: float) -> float:
	for i in roundi(seconds / DT):
		s.tick(towed, DT)
	return s.strength


func test_fill_hold_fade() -> void:
	var s := _slip()
	assert_almost_eq(_run(s, true, 0.3), 0.5, 0.02)
	assert_almost_eq(_run(s, true, 0.3), 1.0, 0.02)
	assert_almost_eq(_run(s, false, 0.5), 1.0, 0.03, "held")
	assert_almost_eq(_run(s, false, 0.4), 0.5, 0.04, "half faded")
	assert_almost_eq(_run(s, false, 0.45), 0.0, 0.001)


func test_reset_on_a_hit() -> void:
	var s := _slip()
	_run(s, true, 1.0)
	s.reset()
	assert_eq(s.strength, 0.0)
	assert_eq(_run(s, false, 0.1), 0.0, "no held strength left over")


func _model() -> CarModel:
	var physics: Dictionary = JsonData.load_file("res://data/physics.json")
	var m := CarModel.new()
	m.configure(CarDb.load_file("res://data/cars.json").roster[0], physics)
	m.reset(Vector2.ZERO, 0.0)
	return m


func _drive(m: CarModel, strength: float, throttle: float, brake: float, boosting: bool, seconds: float) -> CarModel:
	for i in roundi(seconds / DT):
		m.slip_strength = strength
		m.step(0.0, false, throttle, brake, boosting, {}, DT)
	return m


func test_full_tow_raises_top_speed() -> void:
	var plain := _drive(_model(), 0.0, 1.0, 0.0, false, 40.0).speed()
	var towed := _drive(_model(), 1.0, 1.0, 0.0, false, 40.0).speed()
	assert_almost_eq(towed, _model().top_speed * 1.08, 0.3)
	assert_gt(towed, plain)


func test_does_not_stack_with_turbo_top_speed() -> void:
	var m := _drive(_model(), 1.0, 1.0, 0.0, true, 40.0)
	assert_lt(m.speed(), m.top_speed * m.boost_top_mult + 0.01, "higher of the two, never the product")


func test_zero_strength_is_the_old_car() -> void:
	var a := _model()
	var b := _model()
	for i in 300:
		a.step(0.4, false, 1.0, 0.0, i > 200, {}, DT)
		b.slip_strength = 0.0
		b.step(0.4, false, 1.0, 0.0, i > 200, {}, DT)
	assert_eq(b.pos, a.pos)
	assert_eq(b.vel, a.vel)


func test_no_effect_while_braking() -> void:
	var a := _model()
	var b := _model()
	a.vel = AHEAD * a.top_speed * 1.08
	b.vel = a.vel
	_drive(a, 0.0, 0.0, 8.0, false, 1.0)
	_drive(b, 1.0, 0.0, 8.0, false, 1.0)
	assert_eq(b.vel, a.vel)
