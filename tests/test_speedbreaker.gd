extends GutTest
## Verifies Item 7: Speedbreaker slow-mo meter, drain/refill, button layout, and strict visibility flag.


func test_speedbreaker_meter_drain_and_refill() -> void:
	var sb := Speedbreaker.new()
	assert_eq(sb.meter, 1.0)
	assert_eq(sb.time_scale(), 1.0)
	assert_true(sb.toggle())
	assert_lt(sb.time_scale(), 0.5, "slow-motion engages")
	sb.tick(3.0, 20.0, 50.0, false)
	assert_lt(sb.meter, 0.5, "meter drains while active")
	sb.tick(10.0, 20.0, 50.0, false)
	assert_eq(sb.meter, 0.0)
	assert_false(sb.active, "auto-deactivates at empty")
	assert_eq(sb.time_scale(), 1.0)
	# Refills faster while drifting than cruising
	var sb2 := Speedbreaker.new()
	sb2.meter = 0.0
	sb.tick(2.0, 30.0, 60.0, false)
	sb2.tick(2.0, 30.0, 60.0, true)
	assert_gt(sb.meter, 0.0)
	assert_gt(sb2.meter, sb.meter, "drifting refills faster")


func _layout(view: Vector2, mode: String, mirrored: bool, tools: bool) -> ControlLayout:
	var l := ControlLayout.new()
	l.type = mode
	l.fit(view, Vector4.ZERO, Config.feedback.controls, mirrored)
	l.tools_shown = tools
	return l


func test_both_slow_buttons_work_only_when_shown() -> void:
	var l := _layout(Vector2(2340, 1080), "tap", false, false)
	for box: Rect2 in l.speedbreakers:
		assert_eq(l.button_at(box.get_center()), ControlLayout.NONE, "hidden button ignores touches")
	l.speedbreaker_shown = true
	for box: Rect2 in l.speedbreakers:
		assert_eq(l.button_at(box.get_center()), ControlLayout.SPEEDBREAKER)
	assert_almost_eq(l.speedbreakers[0].get_center().x, l.left.get_center().x, 0.5, "over the left arrow")
	assert_almost_eq(l.speedbreakers[1].get_center().x, l.right.get_center().x, 0.5, "over the right arrow")


func _tap(input: RaceInput, finger: int, at: Vector2) -> void:
	var t := InputEventScreenTouch.new()
	t.index = finger
	t.position = at
	t.pressed = true
	input._input(t)


func test_one_meter_and_two_thumbs_together_are_one_tap() -> void:
	var input: RaceInput = autofree(RaceInput.new())
	input.configure(Prefs.get_s, Config.feedback.controls)
	input.layout = _layout(Vector2(2340, 1080), "tap", false, false)
	input.layout.speedbreaker_shown = true
	for i in 2:   # either button asks the one Speedbreaker
		input.release_all()
		_tap(input, i, input.layout.speedbreakers[i].get_center())
		assert_true(input.consume_speedbreaker(), "button %d" % i)
	input.release_all()
	_tap(input, 0, input.layout.speedbreakers[0].get_center())
	_tap(input, 1, input.layout.speedbreakers[1].get_center())
	assert_true(input.consume_speedbreaker())
	assert_false(input.consume_speedbreaker())
	_tap(input, 1, input.layout.speedbreakers[1].get_center())
	assert_false(input.consume_speedbreaker(), "nor in the next frame")


func test_the_slow_buttons_overlap_nothing() -> void:
	for view: Vector2 in [Vector2(1920, 1080), Vector2(2400, 1080)]:
		for mode: String in ["tap", "wheel", "tilt"]:
			for mirrored: bool in [false, true]:
				for tools: bool in [false, true]:
					var l := _layout(view, mode, mirrored, tools)
					var others: Array[Rect2] = [l.nitro, l.handbrake, l.handbrake2, l.brake, l.brake2, l.lights, l.gauge, l.map]
					if mode == "tap":
						others.append_array([l.left, l.right])
					elif mode == "wheel":
						others.append(l.wheel)
					if tools:
						others.append_array(l.tools)
					var tag := "%s %s mirrored=%s tools=%s" % [view, mode, mirrored, tools]
					for box: Rect2 in l.speedbreakers:
						assert_true(l.safe.encloses(box), tag)
						for other: Rect2 in others:
							assert_false(box.grow(-1.0).intersects(other), tag)
					assert_false(l.speedbreakers[0].intersects(l.speedbreakers[1]), tag)
	var tap := _layout(Vector2(2340, 1080), "tap", false, true)
	assert_lt(tap.speedbreakers[0].end.y, tap.tools[0].position.y, "the left one over the pursuit tools")


func test_a_saved_layout_stays_when_a_slow_button_is_in_its_way() -> void:
	var l := _layout(Vector2(2340, 1080), "tap", false, false)
	var spot := l.speedbreakers[0]
	var moved := l.lights
	moved.position = Vector2(spot.position.x, l.left.position.y - moved.size.y - 20.0)   # between the arrow and the pursuit tools
	l.set_rect("lights", moved)
	var saved := l.encode()
	var again := ControlLayout.new()
	again.custom = saved
	again.fit(Vector2(2340, 1080), Vector4.ZERO, Config.feedback.controls)
	assert_true(again.using_custom)
	assert_eq(again.encode(), saved)
	assert_false(again.speedbreakers[0].intersects(again.lights), "the button moved, not the layout")
