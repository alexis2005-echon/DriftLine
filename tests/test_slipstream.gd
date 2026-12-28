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
	assert_true(_tow(4.1))
	assert_true(_tow(11.9))
	assert_true(_tow(8.0, 1.1))
	assert_true(_tow(8.0, -1.1, 24.0))
	assert_false(_tow(3.5), "too close")
	assert_false(_tow(13.0), "too far")
	assert_false(_tow(-8.0), "in front of the lead")
	assert_false(_tow(8.0, 1.5), "beside")
	assert_false(_tow(8.0, 0.0, 30.0), "crossing")
	assert_false(_tow(8.0, 0.0, 0.0, 17.0), "player too slow")
	assert_false(_tow(8.0, 0.0, 0.0, 25.0, 11.0), "lead too slow")


## Seconds of ticks; returns how often the slingshot fired.
func _run(s: Slipstream, towed: bool, seconds: float, charging: bool = true) -> int:
	var fired := 0
	for i in roundi(seconds / DT):
		if s.tick(towed, DT, charging):
			fired += 1
	return fired


func test_it_charges_in_a_second_and_a_half_and_not_in_a_drift() -> void:
	var s := _slip()
	_run(s, true, 0.75)
	assert_almost_eq(s.strength, 0.5, 0.02)
	_run(s, true, 1.0, false)
	assert_almost_eq(s.strength, 0.5, 0.02, "a drift keeps the charge and adds none")
	assert_eq(_run(s, true, 5.0), 0, "following never fires it")
	assert_eq(s.strength, 1.0)


func test_pulling_out_with_a_full_charge_fires_one_slingshot() -> void:
	var s := _slip()
	_run(s, true, 2.0)
	assert_eq(_run(s, false, 0.8), 1)
	assert_gt(s.top_bonus(), 0.045)
	_run(s, false, 2.0)
	assert_eq(s.top_bonus(), 0.0, "over")
	_run(s, true, 0.5)
	assert_eq(s.strength, 0.0, "a wait before the next one")
	_run(s, true, 3.0)
	assert_gt(s.strength, 0.9)


func test_pulling_out_early_gives_nothing() -> void:
	var s := _slip()
	_run(s, true, 1.0)
	assert_eq(_run(s, false, 2.0), 0)
	assert_eq(s.strength, 0.0)


func test_the_slingshot_eases_in_and_out() -> void:
	var s := _slip()
	_run(s, true, 2.0)
	var last := s.eased()
	var biggest := 0.0
	for i in 180:
		s.tick(false, DT)
		biggest = maxf(biggest, absf(s.eased() - last))
		last = s.eased()
	assert_lt(biggest, 0.13, "no jump in speed or picture")


func test_reset_on_a_hit() -> void:
	var s := _slip()
	_run(s, true, 2.0)
	s.reset()
	assert_eq(s.strength, 0.0)
	assert_eq(_run(s, false, 0.5), 0, "no slingshot left over")


func _model() -> CarModel:
	var physics: Dictionary = JsonData.load_file("res://data/physics.json")
	var m := CarModel.new()
	m.configure(CarDb.load_file("res://data/cars.json").roster[0], physics)
	m.reset(Vector2.ZERO, 0.0)
	return m


func _drive(m: CarModel, bonus: float, throttle: float, brake: float, boosting: bool, seconds: float) -> CarModel:
	for i in roundi(seconds / DT):
		m.slip_top = bonus
		m.slip_push = bonus * 80.0
		m.step(0.0, false, throttle, brake, boosting, {}, DT)
	return m


func test_a_slingshot_raises_top_speed() -> void:
	var plain := _drive(_model(), 0.0, 1.0, 0.0, false, 40.0).speed()
	var towed := _drive(_model(), 0.05, 1.0, 0.0, false, 40.0).speed()
	assert_almost_eq(towed, _model().top_speed * 1.05, 0.3)
	assert_gt(towed, plain)


func test_does_not_stack_with_nitrous_top_speed() -> void:
	var fitted := _model()
	fitted.set_nitrous(4)
	var m := _drive(fitted, 0.05, 1.0, 0.0, true, 40.0)
	assert_lt(m.speed(), m.top_speed * m.boost_top_mult + 0.01, "higher of the two, never the product")


func test_zero_strength_is_the_old_car() -> void:
	var a := _model()
	var b := _model()
	for i in 300:
		a.step(0.4, false, 1.0, 0.0, i > 200, {}, DT)
		b.slip_top = 0.0
		b.step(0.4, false, 1.0, 0.0, i > 200, {}, DT)
	assert_eq(b.pos, a.pos)
	assert_eq(b.vel, a.vel)


func test_no_effect_while_braking() -> void:
	var a := _model()
	var b := _model()
	a.vel = AHEAD * a.top_speed * 1.08
	b.vel = a.vel
	_drive(a, 0.0, 0.0, 8.0, false, 1.0)
	_drive(b, 0.05, 0.0, 8.0, false, 1.0)
	assert_eq(b.vel, a.vel)
