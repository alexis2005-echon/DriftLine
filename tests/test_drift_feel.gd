extends GutTest
## GDM-05 handbrake drift: steering alone only grips, the handbrake drifts for as long as it is held, and it lets go fast.

const DT := 1.0 / 60.0

var _roster: Array[CarStats] = CarDb.load_file("res://data/cars.json").roster
var _physics: Dictionary = JsonData.load_physics()
var _surfaces: Dictionary = JsonData.load_file("res://data/surfaces.json").surfaces


func _at_top_speed(car: CarStats = _roster[0]) -> CarModel:
	var m := CarModel.new()
	m.configure(car, _physics)
	m.reset(Vector2.ZERO, 0.0)
	m.vel = Vector2(0, -m.top_speed)
	m.gearbox.follow(1.0)
	return m


## Slip as the player sees it: + = nose right of travel.
func _slip(m: CarModel) -> float:
	return -m.slip_deg()


func _drive(m: CarModel, arrow: float, handbrake: bool, seconds: float, surface: String = "asphalt") -> void:
	for i in roundi(seconds / DT):
		m.step(arrow, handbrake, 1.0, 0.0, false, _surfaces[surface], DT)


func test_steering_alone_never_drifts_at_any_speed_or_car() -> void:
	for car in _roster:
		for surface: String in ["asphalt", "dirt"]:
			var m := _at_top_speed(car)
			for i in 300:
				m.step(1.0 if i < 150 else -1.0, false, 1.0, 0.0, false, _surfaces[surface], DT)
				if m.drifting or absf(m.slip_deg()) > 0.5:
					fail_test("%s drifts on %s at tick %d" % [car.display_name, surface, i])
					return
	pass_test("no drift")


func test_handbrake_and_an_arrow_hold_one_drift() -> void:
	for car in _roster:
		var m := _at_top_speed(car)
		_drive(m, 1.0, true, 0.3)
		for i in 12:   # up to the 0.5 s a pull may last before the tail steps out
			m.step(1.0, true, 1.0, 0.0, false, _surfaces.asphalt, DT)
			if not m.drifting:
				fail_test("%s: the drift broke at tick %d, %.1f m/s" % [car.display_name, i, m.speed()])
				return
		assert_between(_slip(m), 24.0, 42.0, car.display_name)
		assert_gt(m.speed(), m.handbrake_min, "%s still moves" % car.display_name)


func test_a_drift_held_past_the_limit_oversteers_on_dirt_too() -> void:
	var m := _at_top_speed()
	_drive(m, -1.0, true, 3.0, "dirt")
	assert_true(m.drifting)
	assert_lt(_slip(m), -45.0)


func test_straight_again_within_a_second_of_letting_go() -> void:
	for car in _roster:
		var m := _at_top_speed(car)
		_drive(m, 1.0, true, 0.5)
		_drive(m, 0.0, false, 1.0)
		assert_false(m.drifting, car.display_name)
		assert_lt(absf(m.slip_deg()), 3.5, car.display_name)


func test_the_other_arrow_swings_the_car_over_without_ending_the_drift() -> void:
	var m := _at_top_speed()
	_drive(m, 1.0, true, 1.0)
	assert_gt(_slip(m), 25.0)
	for i in 90:
		m.step(-1.0, true, 1.0, 0.0, false, _surfaces.asphalt, DT)
		if not m.drifting:
			fail_test("the drift broke at tick %d" % i)
			return
	assert_lt(_slip(m), -25.0)


func test_no_arrow_holds_a_small_angle_on_the_last_side() -> void:
	var m := _at_top_speed()
	_drive(m, -1.0, true, 1.0)
	_drive(m, 0.0, true, 1.5)
	assert_true(m.drifting)
	assert_almost_eq(_slip(m), -11.0, 1.0)


func test_the_handbrake_on_a_straight_only_slows() -> void:
	var m := _at_top_speed()
	for i in 60:
		m.step(0.0, true, 0.0, 0.0, false, _surfaces.asphalt, DT)
	assert_false(m.drifting)
	assert_between(m.speed(), m.top_speed - 7.0, m.top_speed - 4.0, "the handbrake, and the air once off the gas")


func test_a_drift_turns_tighter_than_grip() -> void:
	var grip := _at_top_speed()
	var slide := _at_top_speed()
	_drive(grip, 1.0, false, 1.5)
	_drive(slide, 1.0, true, 1.5)
	var swing := atan2(slide.vel.x, -slide.vel.y)
	assert_gt(swing, atan2(grip.vel.x, -grip.vel.y) * 1.05, "still more than grip, but no longer 3 times: at top speed it understeers")
	var slow := _at_top_speed()
	var slow_grip := _at_top_speed()
	slow.vel = Vector2(0, -slow.top_speed * 0.5)
	slow_grip.vel = slow.vel
	_drive(slow_grip, 1.0, false, 1.5)
	_drive(slow, 1.0, true, 0.5)
	_drive(slow, 1.0, false, 1.0)
	assert_gt(atan2(slow.vel.x, -slow.vel.y), atan2(slow_grip.vel.x, -slow_grip.vel.y) * 1.5, "in the sweet spot the handbrake turns the car much more")


func test_loose_cars_slide_wider_and_surfaces_and_handling_scale_the_turn() -> void:
	var stats := {"acceleration": 50, "top_speed": 50, "handling": 50, "grip": 34, "boost": 50}
	var tight := _at_top_speed(CarStats.from_entry({"id": 900, "category": "Import", "stats": stats}))
	var loose := _at_top_speed(CarStats.from_entry({"id": 901, "category": "Powerhouse", "stats": stats}))
	assert_gt(loose.drift_rad, tight.drift_rad)
	assert_lt(loose.slip_out, tight.slip_out)
	assert_lt(loose.handling, tight.handling)
	var dry := _at_top_speed()
	var dirt := _at_top_speed()
	_drive(dry, 1.0, false, 1.0)
	_drive(dirt, 1.0, false, 1.0, "dirt")
	assert_lt(dirt.heading, dry.heading)


func test_a_hit_backwards_does_not_spin_the_car() -> void:
	var m := _at_top_speed()
	m.vel = Vector2(2, 9)
	_drive(m, 0.0, false, 2.0)
	assert_almost_eq(m.heading, 0.0, 0.6)
	assert_gt(m.speed(), 2.0)
	assert_lt(m.vel.y, 0.0, "driving forward again")


func test_small_angles_score_less_and_build_combo_slowly() -> void:
	var small := DriftScorer.new()
	var big := DriftScorer.new()
	small.configure(_physics.scoring)
	big.configure(_physics.scoring)
	for i in 180:
		small.tick(8.0, 20.0, true, DT)
		big.tick(25.0, 20.0, true, DT)
	assert_lt(small.pending / 8.0, big.pending / 25.0 * 0.3, "points per degree")
	assert_eq(small.combo, 1, "no cheap combo")
	assert_eq(big.combo, 3)
