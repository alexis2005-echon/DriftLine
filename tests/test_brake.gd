extends GutTest
## The player's brake: it slows the car at the set rate, and held at a standstill it reverses, up to 18 km/h.

const DT := 1.0 / 60.0
const ROAD := {"mu": 1.0}


func _car() -> CarModel:
	var m := CarModel.new()
	var br: Dictionary = Config.physics.brake
	m.brake_power = float(br.decel_mps2)
	m.reverse_speed = float(br.reverse_mps)
	m.reverse_accel = float(br.reverse_accel_mps2)
	m.reset(Vector2.ZERO, 0.0)   # heading 0 points along -y
	return m


func _brake(m: CarModel, seconds: float, steer: float = 0.0) -> void:
	for i in int(seconds / DT):
		m.step(steer, false, 0.0, m.brake_power, false, ROAD, DT, true)


func test_the_brake_takes_15_metres_per_second_each_second() -> void:
	var m := _car()
	m.accel = 0.0   # no drag: the brake alone
	m.vel = Vector2(0, -24)
	_brake(m, 1.0)
	assert_almost_eq(m.speed(), 9.0, 0.1)


func test_held_at_a_standstill_the_car_reverses_at_18_kmh_at_most() -> void:
	var m := _car()
	_brake(m, 4.0)
	assert_almost_eq(m.speed() * 3.6, 18.0, 0.1)
	assert_gt(m.pos.y, 5.0, "backwards")
	assert_almost_eq(m.heading, 0.0, 0.001, "straight back")


func test_an_arrow_turns_the_car_while_it_reverses() -> void:
	var m := _car()
	_brake(m, 2.0, 1.0)
	assert_lt(m.heading, -0.2, "like a real wheel: the nose swings the other way")


func test_releasing_the_brake_drives_forward_again() -> void:
	var m := _car()
	_brake(m, 3.0)
	for i in 180:
		m.step(0.0, false, 1.0, 0.0, false, ROAD, DT)
	assert_lt(m.vel.y, -5.0)


func test_a_recorded_run_keeps_the_brake() -> void:
	var one := GhostCodec.pack_input(0.0, false, false, true)
	assert_eq(one[1] & GhostCodec.BRAKE, GhostCodec.BRAKE)
	assert_eq(GhostCodec.pack_input(0.0, true, true)[1] & GhostCodec.BRAKE, 0)
