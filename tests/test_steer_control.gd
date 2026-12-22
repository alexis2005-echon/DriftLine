extends GutTest
## GDM-03 floating and fixed steering: ring size, where the offset is measured from, the grab area, boost, old saves.

var _cfg: Dictionary = Config.physics.steering
var _ring: Dictionary = Config.feedback.steering_ring


func _input_node(fixed: bool) -> SwipeInput:
	var s := SwipeInput.new()
	s.cfg = _cfg
	s.ring = _ring
	s.fixed = fixed
	add_child_autofree(s)
	return s


func _touch(s: SwipeInput, index: int, at: Vector2, down: bool = true) -> void:
	var e := InputEventScreenTouch.new()
	e.index = index
	e.position = at
	e.pressed = down
	s._input(e)


func _drag(s: SwipeInput, index: int, at: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = index
	e.position = at
	s._input(e)


func _steer_of(s: SwipeInput, from_x: float) -> float:
	return SwipeSteer.steer_from_offset((s.touch_pos.x - from_x) / s.get_viewport().get_visible_rect().size.x,
		float(_cfg.dead_zone), float(_cfg.full_lock), float(_cfg.curve_exp), float(_cfg.sensitivity))


func test_the_ring_is_40_percent_of_the_full_lock_travel() -> void:
	var old := float(_cfg.full_lock) * 1080.0
	assert_almost_eq(SwipeSteer.ring_radius(1080.0, float(_cfg.full_lock), float(_ring.scale)), old * 0.4, 0.01)
	assert_eq(SwipeSteer.ring_centre(Vector2(1080, 1920), 40.0, 460.0), Vector2(540, 1420))
	assert_eq(SwipeSteer.ring_centre(Vector2(540, 960), 0.0, 460.0), Vector2(270, 730), "scales with the width")


func test_floating_steers_from_where_the_finger_landed() -> void:
	var s := _input_node(false)
	var from := Vector2(200, 500)
	_touch(s, 0, from)
	_drag(s, 0, from + Vector2(150, 0))
	assert_almost_eq(s.poll(0.016), _steer_of(s, from.x), 0.0001)
	assert_gt(s.steer, 0.0)


func test_fixed_steers_from_the_ring_centre_wherever_the_finger_goes() -> void:
	var s := _input_node(true)
	var c := s.ring_centre()
	_touch(s, 0, c + Vector2(s.ring_radius(), 0))
	assert_almost_eq(s.poll(0.016), _steer_of(s, c.x), 0.0001, "steering at once, from the centre")
	assert_gt(s.steer, 0.0)
	_drag(s, 0, Vector2(0, 100))   # far outside the grab area
	assert_almost_eq(s.poll(0.016), _steer_of(s, c.x), 0.0001)
	assert_lt(s.steer, 0.0)
	_touch(s, 1, Vector2(20, 20))
	assert_true(s.consume_boost(), "a second finger anywhere boosts")


func test_fixed_ignores_a_touch_outside_the_grab_area_but_not_a_later_one_on_the_ring() -> void:
	var s := _input_node(true)
	var c := s.ring_centre()
	_touch(s, 0, c + Vector2(s.ring_radius() * 2.0, 0))
	assert_false(s.touching)
	assert_eq(s.poll(0.016), 0.0)
	assert_false(s.consume_boost())
	_touch(s, 1, c + Vector2(-s.ring_radius(), 0))
	assert_lt(s.poll(0.016), 0.0, "the finger on the ring steers")


func test_an_old_save_loads_as_floating() -> void:
	assert_eq(Settings.sanitize({"touch_guide": false}, Config.settings).steer_control, "floating")
	assert_eq(Settings.sanitize({"steer_control": "fixed"}, Config.settings).steer_control, "fixed")
	assert_eq(Settings.sanitize({"steer_control": "sideways"}, Config.settings).steer_control, "floating")
