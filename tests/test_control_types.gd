extends GutTest
## Controls and Parts page 2: arrows, wheel and tilt all end in one steering number in the ghost's 127 steps.

var input: RaceInput


func before_each() -> void:
	input = RaceInput.new()
	add_child_autofree(input)
	input.layout.fit(Vector2(2340, 1080), Vector4.ZERO, Config.feedback.controls)


func _touch(at: Vector2, down: bool, finger: int = 0) -> void:
	var e := InputEventScreenTouch.new()
	e.index = finger
	e.position = at
	e.pressed = down
	input._input(e)


func _drag(at: Vector2, finger: int = 0) -> void:
	var e := InputEventScreenDrag.new()
	e.index = finger
	e.position = at
	input._input(e)


func test_wheel_and_tilt_maths() -> void:
	assert_eq(Steering.from_angle(2.0, 110.0, 3.0), 0.0, "dead zone")
	assert_eq(Steering.from_angle(110.0, 110.0, 3.0), 1.0)
	assert_eq(Steering.from_angle(-200.0, 110.0, 3.0), -1.0)
	assert_almost_eq(Steering.from_angle(56.5, 110.0, 3.0), 0.5, 0.001)
	assert_almost_eq(Steering.roll_of(Vector3(0, -9.8, 0)), 0.0, 0.001)
	assert_almost_eq(Steering.roll_of(Vector3(6.93, -6.93, 0)), 45.0, 0.1)
	assert_true(is_nan(Steering.roll_of(Vector3(0, 0, -9.8))), "flat on a table: no down on the screen")
	assert_almost_eq(Steering.tilt_delta(10.0, 0.0), 10.0, 0.001)
	assert_almost_eq(Steering.tilt_delta(-170.0, 0.0), 10.0, 0.001, "the other landscape side")
	assert_almost_eq(Steering.tilt_delta(10.0, 180.0), 10.0, 0.001)


func test_the_response_curve_is_fine_at_the_start_and_quick_past_the_middle() -> void:
	assert_almost_eq(Steering.from_angle(0.05, 1.0, 0.0, 1.0), 0.05, 0.003, "1:1 near the middle")
	assert_almost_eq(Steering.from_angle(0.6, 1.0, 0.0, 1.0), 0.75, 0.01)
	assert_eq(Steering.from_angle(-1.0, 1.0, 0.0, 1.0), -1.0)


func test_a_wheel_at_full_lock_turns_as_hard_as_a_held_arrow() -> void:
	var cars: Array[CarModel] = [CarModel.new(), CarModel.new()]
	for i in 2:
		cars[i].configure(Config.car(1), Config.physics)
		cars[i].reset(Vector2.ZERO, 0.0)
		cars[i].vel = Vector2(0, -20)
	cars[1].steer_rate = 10.0
	for tick in 18:   # 0.3 s
		for m in cars:
			m.step(1.0, false, 1.0, 0.0, false, {}, 1.0 / 60.0)
		if tick == 5:
			assert_gt(cars[1].steer, cars[0].steer, "the wheel is there sooner")
	assert_eq(cars[1].steer, cars[0].steer)


func test_wheel_turns_stops_and_springs_back() -> void:
	input.layout.type = "wheel"
	input.layout.fit(Vector2(2340, 1080), Vector4.ZERO, Config.feedback.controls)
	input.wheel_full = 110.0   # a plain linear wheel for these angles
	input.wheel_dead = 3.0
	input.curve = 0.0
	var w := input.layout.wheel
	var c := w.get_center()
	var r := w.size.x * 0.4
	_touch(c + Vector2(0, -r), true)
	assert_eq(input.poll(), 0.0, "putting the thumb down does not steer")
	_drag(c + Vector2.from_angle(deg_to_rad(-90.0 + 56.5)) * r)
	assert_almost_eq(input.poll(), 0.5, 1.0 / 127.0)
	_drag(c + Vector2(r, 0))
	_drag(c + Vector2(0, r))
	assert_eq(input.poll(), 1.0, "stops at full lock")
	_touch(c + Vector2(0, r), false)
	for i in 10:   # 0.15 s
		input.poll(1.0 / 60.0)
	assert_eq(input.steer, 0.0)


func test_wheel_follows_the_thumb() -> void:
	input.layout.type = "wheel"
	input.layout.follow = true
	input.layout.fit(Vector2(2340, 1080), Vector4.ZERO, Config.feedback.controls)
	var at := Vector2(700, 800)
	_touch(at, true)
	assert_eq(input.poll(), 0.0)
	assert_gt(input.wheel_centre.y, at.y, "the thumb lands on the top of the wheel")
	_drag(at + Vector2(80, 10))
	assert_gt(input.poll(), 0.0)


func test_arrows_and_127_steps() -> void:
	_touch(input.layout.right.get_center(), true)
	assert_eq(input.poll(), 1.0)
	assert_eq(Steering.quantise(0.5), 64.0 / 127.0)


func test_tilt_has_no_arrows_and_a_brake_on_each_side() -> void:
	var l := input.layout
	l.type = "tilt"
	l.fit(Vector2(2340, 1080), Vector4.ZERO, Config.feedback.controls)
	for arrow: Rect2 in [l.left, l.right]:   # a Slide button or the brake stands there now, never an arrow
		assert_false(l.button_at(arrow.get_center()) in [ControlLayout.LEFT, ControlLayout.RIGHT])
	assert_gt(l.brake.get_center().x, 1170.0)
	assert_lt(l.brake2.get_center().x, 1170.0)
	for b: Rect2 in [l.brake, l.brake2]:
		assert_eq(l.button_at(b.get_center()), ControlLayout.BRAKE)


func test_settings_keep_only_known_types() -> void:
	var s := Settings.sanitize({"control_type": "gamepad", "wheel_angle": 500, "layouts": 3}, Config.settings)
	assert_eq(s.control_type, "tap")
	assert_eq(s.wheel_angle, 150.0)
	var old := Settings.sanitize({"wheel_angle": 110, "tilt_angle": 28}, Config.settings)
	assert_eq([old.wheel_angle, old.tilt_angle], [70.0, 28.0], "the old default moves, a chosen value stays")
	assert_eq(s.layouts, {})
