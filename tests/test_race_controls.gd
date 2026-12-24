extends GutTest
## GDM-03 race buttons: where they sit, several at once, finger ownership, release on pause and focus loss, old saves.

const VIEW := Vector2(1080, 1920)
const INSET := Vector4(30, 90, 10, 60)


func _controls(swapped: bool = false) -> RaceInput:
	var c := RaceInput.new()
	add_child_autofree(c)
	c.layout.fit(VIEW, Vector4.ZERO, Config.feedback.controls, swapped)
	c.layout.nitro_shown = true
	return c


func _touch(c: RaceInput, index: int, at: Vector2, down: bool = true) -> void:
	var e := InputEventScreenTouch.new()
	e.index = index
	e.position = at
	e.pressed = down
	c._input(e)


func _drag(c: RaceInput, index: int, at: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = index
	e.position = at
	c._input(e)


func _left(c: RaceInput) -> Vector2:
	return c.layout.steer.position + c.layout.steer.size * Vector2(0.25, 0.5)


func _right(c: RaceInput) -> Vector2:
	return c.layout.steer.position + c.layout.steer.size * Vector2(0.75, 0.5)


func test_sizes_are_shares_of_the_safe_area_and_nothing_leaves_it() -> void:
	var safe := Rect2(INSET.x, INSET.y, VIEW.x - INSET.x - INSET.z, VIEW.y - INSET.y - INSET.w)
	for swapped: bool in [false, true]:
		var l := ControlLayout.new()
		l.fit(VIEW, INSET, Config.feedback.controls, swapped)
		assert_almost_eq(l.steer.size, safe.size * Vector2(0.47, 0.135), Vector2(0.1, 0.1))
		assert_almost_eq(l.handbrake.size.x, safe.size.x * 0.27, 0.1)
		assert_almost_eq(l.nitro.size.x, safe.size.x * 0.195, 0.1)
		var boxes: Array[Rect2] = [l.steer, l.handbrake, l.nitro, l.lights]
		for i in boxes.size():
			assert_true(safe.encloses(boxes[i]), "%d swapped=%s %s" % [i, swapped, boxes[i]])
			for j in range(i + 1, boxes.size()):
				assert_false(boxes[i].intersects(boxes[j]), "%d covers %d" % [i, j])
		assert_lt(l.nitro.end.y, l.handbrake.position.y, "nitro above the handbrake")
		assert_eq(l.steer.get_center().x < safe.get_center().x, not swapped, "arrows on the left unless swapped")
		assert_eq(l.handbrake.get_center().x > safe.get_center().x, not swapped)


func test_steering_handbrake_and_nitro_all_register_together() -> void:
	for swapped: bool in [false, true]:
		var c := _controls(swapped)
		_touch(c, 0, _right(c))
		_touch(c, 1, c.layout.handbrake.get_center())
		_touch(c, 2, c.layout.nitro.get_center())
		assert_eq(c.poll(), 1.0)
		assert_true(c.handbrake)
		assert_true(c.consume_boost())
		assert_false(c.consume_boost(), "one tap fires once")
		_touch(c, 2, c.layout.nitro.get_center(), false)
		_touch(c, 1, c.layout.handbrake.get_center(), false)
		assert_eq(c.poll(), 1.0, "lifting the others leaves steering alone")
		assert_false(c.handbrake)


func test_a_thumb_slides_between_the_arrows_but_never_onto_another_button() -> void:
	var c := _controls()
	_touch(c, 0, _left(c))
	assert_eq(c.poll(), -1.0)
	_drag(c, 0, _right(c))
	assert_eq(c.poll(), 1.0)
	_drag(c, 0, c.layout.handbrake.get_center())
	assert_eq(c.poll(), 1.0, "still the right arrow")
	assert_false(c.handbrake)
	_touch(c, 0, c.layout.handbrake.get_center(), false)
	assert_eq(c.poll(), 0.0)
	_touch(c, 1, c.layout.handbrake.get_center())
	_drag(c, 1, _left(c))
	assert_eq(c.poll(), 0.0, "the handbrake finger never steers")
	assert_true(c.handbrake)


func test_the_last_thumb_on_the_pad_steers() -> void:
	var c := _controls()
	_touch(c, 0, _left(c))
	_touch(c, 1, _right(c))
	assert_eq(c.poll(), 1.0)
	_touch(c, 1, _right(c), false)
	assert_eq(c.poll(), -1.0, "back to the thumb that still rests there")


func test_pause_resume_and_focus_loss_release_everything() -> void:
	for what: int in [Node.NOTIFICATION_PAUSED, Node.NOTIFICATION_UNPAUSED, Node.NOTIFICATION_APPLICATION_FOCUS_OUT, Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
		var c := _controls()
		_touch(c, 0, _left(c))
		_touch(c, 1, c.layout.handbrake.get_center())
		_touch(c, 2, c.layout.nitro.get_center())
		c.poll()
		c.notification(what)
		assert_false(c.handbrake)
		assert_false(c.consume_boost())
		_drag(c, 0, _right(c))
		assert_eq(c.poll(), 0.0, "a finger held through it (%d) does nothing until it touches again" % what)
		assert_false(c.handbrake)


func test_a_touch_beside_the_buttons_or_without_a_turbo_does_nothing() -> void:
	var c := _controls()
	c.layout.nitro_shown = false
	_touch(c, 0, Vector2(540, 700))
	_touch(c, 1, c.layout.nitro.get_center())
	assert_eq(c.poll(), 0.0)
	assert_false(c.handbrake)
	assert_false(c.consume_boost())


func test_an_old_save_starts_at_the_new_defaults() -> void:
	var s := Settings.sanitize({"steer_sensitivity": 1.5, "steer_control": "fixed", "touch_guide": false}, Config.settings)
	assert_eq(s.steer_strength, 0.85)
	assert_false(s.controls_swapped)
	for key: String in ["steer_sensitivity", "steer_control", "touch_guide", "autobrake", "autobrake_assist"]:
		assert_false(s.has(key), key)
	assert_eq(Settings.sanitize({"steer_strength": 9.0}, Config.settings).steer_strength, 1.3)


func test_steering_strength_changes_the_player_only() -> void:
	var was: float = Prefs.get_s("steer_strength")
	Prefs.set_s("steer_strength", 1.2, false)
	for player: bool in [true, false]:
		var car := CarController.new()
		autofree(car)
		car.is_player = player
		car.model = car.sim.model
		car.apply_config()
		assert_almost_eq(car.model.steer_strength, 1.2 if player else float(Config.physics.drift.steer_strength), 0.001)
	Prefs.set_s("steer_strength", was, false)
