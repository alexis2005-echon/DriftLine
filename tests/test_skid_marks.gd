extends GutTest
## SYS-05 skid marks for several cars sharing one buffer (the rivals).

var _marks: SkidMarks
var _dt := float(Config.feedback.vfx.skid.interval_s)


func before_each() -> void:
	_marks = add_child_autofree(SkidMarks.new())
	_marks.set_cap(64)


func _car(slip_deg: float) -> CarController:
	var c: CarController = autofree(CarController.new())
	c.model = CarModel.new()
	c.model.vel = Vector2(0.0, -20.0)
	c.model.drifting = slip_deg > 0.0
	c.model.beta = deg_to_rad(slip_deg)
	return c


func _add(car: CarController, dt: float) -> int:
	var before := _marks.marks()
	_marks.update(car, dt)
	return _marks.marks() - before


func test_every_drifting_car_leaves_marks() -> void:
	var a := _car(20.0)
	var b := _car(20.0)
	var got := Vector2i.ZERO
	for i in 2:   # two ticks pass the mark interval once
		got.x += _add(a, _dt * 0.6)
		got.y += _add(b, _dt * 0.6)
	assert_eq(got, Vector2i(2, 2), "two wheel marks each")


func test_the_first_mark_of_a_drift_is_short() -> void:
	var c := _car(0.0)
	for i in 200:   # a long straight first
		_marks.update(c, _dt)
	c.model.drifting = true
	c.model.beta = deg_to_rad(20.0)
	assert_eq(_add(c, _dt), 2)
	assert_lt(_marks.last_length, 20.0 * _dt * 3.0, "not a streak back to the last mark")
