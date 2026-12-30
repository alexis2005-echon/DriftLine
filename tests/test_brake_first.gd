extends GutTest
## Brake first: weight on the nose, trail braking, the handbrake that understeers when it comes too fast, the tail that steps
## out when it is held too long, and the throttle that keeps a slide going. The numbers live in data/physics.json.

const DT := 1.0 / 60.0

var _roster: Array[CarStats] = CarDb.load_file("res://data/cars.json").roster
var _physics: Dictionary = JsonData.load_physics()
var _surfaces: Dictionary = JsonData.load_file("res://data/surfaces.json").surfaces


func _car(frac: float = 1.0, car: CarStats = _roster[0]) -> CarModel:
	var m := CarModel.new()
	m.configure(car, _physics)
	m.reset(Vector2.ZERO, 0.0)
	m.vel = Vector2(0, -m.top_speed * frac)
	m.gearbox.follow(frac)
	return m


## Slip as the player sees it: + = nose right of travel.
func _slip(m: CarModel) -> float:
	return -m.slip_deg()


func _dir(m: CarModel) -> float:
	return atan2(m.vel.x, -m.vel.y)


## How far the direction of travel has turned since `from` (right = +), however many times round.
func _turned(m: CarModel, from: float) -> float:
	return wrapf(_dir(m) - from, -PI, PI)


func _tick(m: CarModel, arrow: float, hb: bool, throttle: float, brake: bool = false, surface: String = "asphalt") -> void:
	m.step(arrow, hb, throttle, m.brake_power if brake else 0.0, false, _surfaces[surface], DT)


func _brake_to(m: CarModel, share: float, arrow: float = 0.0) -> void:
	while m.speed() > m.top_speed * share:
		_tick(m, arrow, false, 0.0, true)


## Steer right with the handbrake for `pull` seconds, then keep steering on the throttle until the car's direction has turned
## `turn` rad. Returns the metres it took.
func _corner_path(m: CarModel, pull: float, turn: float) -> float:
	var a0 := _dir(m)
	var path := 0.0
	var t := 0.0
	while _dir(m) - a0 < turn and t < 12.0:
		var before := m.pos
		_tick(m, 1.0, t < pull, 1.0)
		path += (m.pos - before).length()
		t += DT
	return path


func test_the_nose_loads_while_braking_and_lets_go_in_under_half_a_second() -> void:
	var m := _car(0.8)
	for i in 12:
		_tick(m, 0.0, false, 0.0, true)
	assert_almost_eq(m.nose_load, 1.0, 0.01)
	for i in 12:
		_tick(m, 0.0, false, 1.0)
	assert_between(m.nose_load, 0.4, 0.7, "falling over nose_fall_s")
	for i in 20:
		_tick(m, 0.0, false, 1.0)
	assert_eq(m.nose_load, 0.0)


func test_a_loaded_nose_turns_in_harder_than_a_light_one() -> void:
	var m := _car(0.6)
	assert_gt(m.grip_rate(20.0, 1.0, 1.0), m.grip_rate(20.0, 1.0, 0.0) * 1.1)


func test_the_brake_needs_an_earlier_point_on_a_loose_road() -> void:
	var asphalt := _car(0.8)
	var dirt := _car(0.8)
	asphalt.accel = 0.0
	dirt.accel = 0.0
	for i in 60:
		_tick(asphalt, 0.0, false, 0.0, true)
		_tick(dirt, 0.0, false, 0.0, true, "dirt")
	var lost_asphalt := asphalt.top_speed * 0.8 - asphalt.speed()
	var lost_dirt := dirt.top_speed * 0.8 - dirt.speed()
	assert_between(lost_dirt / lost_asphalt, 0.7, 0.8, "mu 0.75, floor 0.7")


func test_trail_braking_with_the_wheel_over_opens_a_shallow_slide() -> void:
	var m := _car(0.9)
	for i in 80:
		_tick(m, 1.0, false, 0.0, true)
	assert_true(m.drifting)
	assert_between(_slip(m), 9.0, 20.0, "a shallow slide")
	var straight := _car(0.9)
	for i in 80:
		_tick(straight, 0.0, false, 0.0, true)
	assert_eq(straight.drifting, false)
	assert_almost_eq(straight.slip_deg(), 0.0, 0.1)
	var slow := _car(0.15)   # under trail_min: only a grip turn
	for i in 30:
		_tick(slow, 1.0, false, 0.0, true)
	assert_false(slow.drifting)


func test_the_brake_balance_slider_widens_the_trail_slide_but_stops_at_20_degrees() -> void:
	var stock := _car(0.9)
	var turn_in := _car(0.9)
	var straight_set := _car(0.9)
	CarSetup.apply(turn_in, {"grip": 0.0, "steering": 0.0, "angle": 38.0, "brake": 1.0})
	CarSetup.apply(straight_set, {"grip": 0.0, "steering": 0.0, "angle": 38.0, "brake": -1.0})
	for i in 90:
		for m: CarModel in [stock, turn_in, straight_set]:
			_tick(m, 1.0, false, 0.0, true)
	assert_gt(absf(_slip(turn_in)), absf(_slip(stock)))
	assert_gt(absf(_slip(stock)), absf(_slip(straight_set)))
	assert_lte(absf(_slip(turn_in)), 20.5)


func test_a_handbrake_at_top_speed_turns_the_car_less_than_one_in_the_sweet_spot() -> void:
	var raw := _car(1.0)
	var braked := _car(1.0)
	_brake_to(braked, 0.5)
	assert_lt(braked.speed(), braked.sweet_speed(1.0), "braked into the sweet spot")
	assert_gt(raw.speed(), raw.sweet_speed(1.0))
	for i in 30:
		_tick(raw, 1.0, true, 1.0)
		_tick(braked, 1.0, true, 1.0)
	assert_gt(raw.understeering, 0.3, "the car knows it is washing wide")
	assert_lt(braked.understeering, 0.05)
	var a0 := _dir(raw)
	var b0 := _dir(braked)
	var raw_path := 0.0
	var braked_path := 0.0
	for i in 60:
		var p1 := raw.pos
		var p2 := braked.pos
		_tick(raw, 1.0, false, 1.0)
		_tick(braked, 1.0, false, 1.0)
		raw_path += (raw.pos - p1).length()
		braked_path += (braked.pos - p2).length()
	var raw_radius := raw_path / maxf(_dir(raw) - a0, 0.01)
	var braked_radius := braked_path / maxf(_dir(braked) - b0, 0.01)
	assert_gt(raw_radius, braked_radius * 2.0, "much wider: the radius was %.0f m against %.0f m" % [raw_radius, braked_radius])


func test_braking_first_then_a_short_handbrake_turns_the_corner_in_less_road() -> void:
	var raw := _car(1.0)
	var braked := _car(1.0)
	_brake_to(braked, 0.5)
	var raw_path := _corner_path(raw, 0.5, PI * 0.5)
	var braked_path := _corner_path(braked, 0.5, PI * 0.5)
	assert_lt(braked_path, raw_path * 0.5, "%.0f m against %.0f m" % [braked_path, raw_path])


func test_a_clean_exit_straightens_and_pulls_away_faster_than_one_out_of_a_spin() -> void:
	var clean := _car(1.0)
	_brake_to(clean, 0.5)
	var spun := _car(1.0)
	_brake_to(spun, 0.5)
	for i in 30:
		_tick(clean, 1.0, true, 1.0)
	for i in 100:   # the other one keeps it on until the tail has gone
		_tick(spun, 1.0, true, 1.0)
	assert_true(spun._spun, "the over-held one spun")
	assert_false(clean._spun)
	var t_clean := 0.0
	var t_spun := 0.0
	for i in 240:
		if absf(clean.slip_deg()) > 3.5:
			t_clean += DT
		if absf(spun.slip_deg()) > 3.5:
			t_spun += DT
		_tick(clean, 0.0, false, 1.0)
		_tick(spun, 0.0, false, 1.0)
	assert_lt(t_clean, t_spun, "straight again sooner")
	assert_gt(clean.speed(), spun.speed() + 5.0, "and a lot more speed 4 s later")


func test_a_handbrake_held_too_long_into_the_slide_oversteers_past_the_drift_angle() -> void:
	var m := _car(0.55)
	var peak := 0.0
	var warned := false
	for i in 120:   # 2 s
		_tick(m, 1.0, true, 1.0)
		peak = maxf(peak, absf(_slip(m)))
		if m.oversteer_warn > 0.2 and not m._spun:
			warned = true
	assert_gt(peak, rad_to_deg(m.drift_rad) + 10.0, "the slip goes past the drift angle")
	assert_true(m._spun)
	assert_true(warned, "and the warning came before the spin")
	assert_almost_eq(m.oversteer_warn, 1.0, 0.001)


func test_a_short_pull_never_oversteers() -> void:
	var m := _car(0.55)
	for i in 36:   # 0.6 s
		_tick(m, 1.0, true, 1.0)
	assert_lte(absf(_slip(m)), rad_to_deg(m.drift_rad) + 0.5)
	assert_eq(m.oversteer_warn, 0.0)


func test_letting_go_before_the_spin_catches_it_and_after_it_does_not() -> void:
	var early := _car(0.55)
	var late := _car(0.55)
	for i in 66:   # 1.1 s: warning, not yet a spin
		_tick(early, 1.0, true, 1.0)
	for i in 110:   # 1.8 s
		_tick(late, 1.0, true, 1.0)
	assert_false(early._spun)
	assert_true(late._spun)
	for i in 36:   # half a second of letting go, wheel straight
		_tick(early, 0.0, false, 1.0)
		_tick(late, 0.0, false, 1.0)
	assert_lt(absf(_slip(early)), absf(_slip(late)) - 5.0, "the one that let go in time is far more straight")
	for i in 180:
		_tick(early, 0.0, false, 1.0)
	assert_lt(absf(early.slip_deg()), 3.5)


func test_counter_steering_pulls_the_slide_straight_faster() -> void:
	var counter := _car(0.55)
	var wheel_off := _car(0.55)
	for i in 66:
		_tick(counter, 1.0, true, 1.0)
		_tick(wheel_off, 1.0, true, 1.0)
	for i in 24:
		_tick(counter, -1.0, false, 1.0)
		_tick(wheel_off, 0.0, false, 1.0)
	assert_lt(absf(_slip(counter)), absf(_slip(wheel_off)) - 5.0)
	assert_false(counter._spun)


func test_a_short_pull_then_the_throttle_and_the_wheel_hold_a_slide_through_a_sweeper() -> void:
	var held := _car(0.55)
	var lifted := _car(0.55)
	for i in 24:   # 0.4 s
		_tick(held, 1.0, true, 1.0)
		_tick(lifted, 1.0, true, 1.0)
	var turned := 0.0
	var last := _dir(held)
	for i in 240:   # 4 s
		_tick(held, 1.0, false, 1.0)
		_tick(lifted, 1.0, false, 0.0)
		turned += wrapf(_dir(held) - last, -PI, PI)
		last = _dir(held)
		if i > 30 and not held.drifting:
			fail_test("the slide broke at tick %d" % i)
			return
	assert_gt(_slip(held), 12.0, "still sliding after 4 s")
	assert_lt(_slip(lifted), 5.0, "off the throttle it grips again")
	assert_gt(turned, 1.5, "and it kept turning: a sweeper")
	assert_gt(held.speed(), held.handbrake_min, "without stopping")


func test_the_flick_opens_the_slide_faster_than_the_same_turn_without_it() -> void:
	var flick := _car(0.9)
	var plain := _car(0.9)
	plain.flick_bonus = 0.0
	for i in 30:   # braking, wheel left
		_tick(flick, -1.0, false, 0.0, true)
		_tick(plain, -1.0, false, 0.0, true)
	for i in 15:   # then snapped right, the handbrake with it
		_tick(flick, 1.0, true, 0.0, true)
		_tick(plain, 1.0, true, 0.0, true)
	assert_gt(flick._flick, 0.0)
	assert_gt(_slip(flick), _slip(plain) + 0.5, "the nose is already further round")
