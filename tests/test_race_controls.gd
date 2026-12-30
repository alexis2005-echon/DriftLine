extends GutTest
## GDM-03 race buttons: where they sit, several at once, finger ownership, release on pause and focus loss, old saves.

const VIEW := Vector2(2340, 1080)
const INSET := Vector4(30, 90, 10, 60)


func _controls() -> RaceInput:
	var c := RaceInput.new()
	add_child_autofree(c)
	c.layout.fit(VIEW, Vector4.ZERO, Config.feedback.controls)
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
	return c.layout.left.get_center()


func _right(c: RaceInput) -> Vector2:
	return c.layout.right.get_center()


func _boxes(l: ControlLayout) -> Array[Rect2]:
	var out: Array[Rect2] = [l.left, l.right, l.handbrake, l.handbrake2, l.brake, l.brake2, l.nitro, l.lights, l.gauge]
	out.append_array(l.tools)
	return out


func test_the_landscape_layout_fits_and_nothing_covers_anything() -> void:
	for view: Vector2 in [Vector2(2340, 1316), VIEW, Vector2(2520, 1080)]:
		var safe := Rect2(INSET.x, INSET.y, view.x - INSET.x - INSET.z, view.y - INSET.y - INSET.w)
		var l := ControlLayout.new()
		l.fit(view, INSET, Config.feedback.controls)
		var mid := safe.get_center().x
		assert_lt(l.left.end.x, l.handbrake2.position.x, "an arrow in the left corner, a Slide button inside it")
		assert_lt(l.handbrake.end.x, l.right.position.x, "and the same on the right")
		assert_lt(l.handbrake2.end.x, mid)
		assert_gt(l.handbrake.position.x, mid)
		assert_gt(l.brake.position.x, mid, "brake on the right")
		assert_lt(l.brake.end.y, l.handbrake.position.y, "above the Slide button")
		assert_lt(l.brake2.end.y, l.handbrake2.position.y, "and one more over the left one")
		assert_almost_eq(l.brake.get_center().x + l.brake2.get_center().x, mid * 2.0, 0.1, "at the same distance from the middle")
		assert_gt(l.handbrake.size.x, l.brake.size.x, "the Slide button is the large one")
		assert_lt(l.nitro.end.y, l.gauge.position.y, "nitro over the speed")
		assert_lt(l.lights.get_center().x, mid, "headlights on the steering side")
		for t: Rect2 in l.tools:
			assert_lt(t.end.y, l.left.position.y, "tools in a row above the steering")
			assert_almost_eq(t.position.y, l.tools[0].position.y, 0.1)
		assert_almost_eq(l.gauge.get_center().x, mid, 0.1, "speed bottom centre")
		var boxes := _boxes(l)
		for i in boxes.size():
			assert_true(safe.encloses(boxes[i]), "%s %d %s" % [view, i, boxes[i]])
			for j in range(i + 1, boxes.size()):
				assert_false(boxes[i].intersects(boxes[j]), "%s: %d covers %d" % [view, i, j])
		assert_gte(l.right.position.x - l.left.end.x, float(Config.feedback.controls.touch_slop) * safe.size.y * 2.0, "the arrows' touch areas do not meet")


func test_left_handed_players_get_the_mirror_image() -> void:
	var a := ControlLayout.new()
	var b := ControlLayout.new()
	a.fit(VIEW, Vector4.ZERO, Config.feedback.controls)
	b.fit(VIEW, Vector4.ZERO, Config.feedback.controls, true)
	for pair: Array in [[a.handbrake, b.handbrake2], [a.handbrake2, b.handbrake], [a.brake, b.brake2], [a.brake2, b.brake], [a.nitro, b.nitro], [a.lights, b.lights], [a.left, b.right], [a.right, b.left]]:
		assert_almost_eq(pair[0].get_center().x + pair[1].get_center().x, VIEW.x, 0.1)
		assert_almost_eq(pair[0].get_center().y, pair[1].get_center().y, 0.1)
	assert_lt(b.left.end.x, b.right.position.x, "the left arrow stays on the left")


func test_steering_with_one_thumb_and_drifting_with_the_other() -> void:
	for turn: float in [-1.0, 1.0]:
		var c := _controls()
		_touch(c, 0, _left(c) if turn < 0.0 else _right(c))
		_touch(c, 1, c.layout.handbrake.get_center())
		_touch(c, 2, c.layout.nitro.get_center())
		assert_eq(c.poll(), turn)
		assert_true(c.handbrake)
		assert_false(c.brake)
		assert_true(c.consume_boost())
		assert_false(c.consume_boost(), "one tap fires once")
		_touch(c, 2, c.layout.nitro.get_center(), false)
		_touch(c, 1, Vector2.ZERO, false)
		assert_eq(c.poll(), turn, "lifting the others leaves steering alone")
		assert_false(c.handbrake)


func test_either_brake_button_brakes() -> void:
	for right: bool in [true, false]:
		var c := _controls()
		_touch(c, 0, c.layout.brake.get_center() if right else c.layout.brake2.get_center())
		c.poll()
		assert_true(c.brake)
		assert_false(c.handbrake)
		_touch(c, 0, Vector2.ZERO, false)
		c.poll()
		assert_false(c.brake)


func test_the_brake_holds_until_both_thumbs_are_off_it() -> void:
	var c := _controls()
	_touch(c, 0, c.layout.brake.get_center())
	_touch(c, 1, c.layout.brake2.get_center())
	_touch(c, 0, Vector2.ZERO, false)
	c.poll()
	assert_true(c.brake)


func test_a_finger_keeps_its_button_until_it_lifts() -> void:
	var c := _controls()
	_touch(c, 0, _left(c))
	_drag(c, 0, c.layout.handbrake.get_center())
	assert_eq(c.poll(), -1.0, "still the left arrow")
	assert_false(c.handbrake)
	_touch(c, 1, c.layout.handbrake.get_center())
	_drag(c, 1, _right(c))
	assert_eq(c.poll(), -1.0, "the handbrake finger never steers")
	assert_true(c.handbrake)


func test_with_both_arrows_held_the_last_one_steers() -> void:
	var c := _controls()
	_touch(c, 0, _left(c))
	_touch(c, 1, _right(c))
	assert_eq(c.poll(), 1.0)
	_touch(c, 1, _right(c), false)
	assert_eq(c.poll(), -1.0, "back to the thumb that is still down")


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
	_touch(c, 0, Vector2(1170, 400))
	_touch(c, 1, c.layout.nitro.get_center())
	assert_eq(c.poll(), 0.0)
	assert_false(c.handbrake)
	assert_false(c.consume_boost())


func test_an_old_save_starts_at_the_new_defaults() -> void:
	var s := Settings.sanitize({"controls_swapped": true, "steer_sensitivity": 1.5, "steer_control": "fixed", "touch_guide": false}, Config.settings)
	assert_eq(s.steer_strength, 0.85)
	assert_true(s.curve_arrow)
	for key: String in ["steer_sensitivity", "steer_control", "touch_guide", "autobrake", "autobrake_assist", "controls_swapped"]:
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
