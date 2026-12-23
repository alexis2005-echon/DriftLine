extends GutTest
## GDM-05 continuous drifting: medium steering drifts and holds, small corrections grip, small angles score little.

const DT := 1.0 / 60.0

var _car: CarStats = CarDb.load_file("res://data/cars.json").roster[0]
var _physics: Dictionary = JsonData.load_physics()
var _asphalt: Dictionary = JsonData.load_file("res://data/surfaces.json").surfaces.asphalt


func _at_top_speed() -> CarModel:
	var m := CarModel.new()
	m.configure(_car, _physics)
	m.reset(Vector2.ZERO, 0.0)
	m.vel = Vector2(0, -m.top_speed)
	return m


func _drive(m: CarModel, steer: float, seconds: float) -> void:
	for i in roundi(seconds / DT):
		m.step(steer, 1.0, 0.0, false, _asphalt, DT)


func test_small_steering_grips() -> void:
	var m := _at_top_speed()
	for i in 180:
		m.step(0.25, 1.0, 0.0, false, _asphalt, DT)
		assert_false(m.drifting, "tick %d" % i)
		if m.drifting:
			return


func test_medium_steering_drifts_holds_and_releases() -> void:
	var m := _at_top_speed()
	_drive(m, 0.45, 0.5)
	assert_true(m.drifting, "drift started")
	for i in 150:
		m.step(0.45, 1.0, 0.0, false, _asphalt, DT)
		assert_true(m.drifting, "drift held, tick %d" % i)
		if not m.drifting:
			return
	assert_between(absf(m.slip_deg()), 11.0, 15.0, "medium angle")
	assert_gt(m.speed(), m.top_speed * 0.86, "limited speed loss")
	_drive(m, 0.0, 0.55)
	assert_false(m.drifting, "straight again")
	for i in 60:
		m.step(0.0, 1.0, 0.0, false, _asphalt, DT)
		assert_false(m.drifting, "no flicker back")


func test_full_lock_is_a_big_angle() -> void:
	var m := _at_top_speed()
	_drive(m, 1.0, 1.5)
	assert_between(absf(m.slip_deg()), 30.0, 58.0)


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
