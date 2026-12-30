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


func test_speedbreaker_button_hidden_unless_enabled_and_no_overlap() -> void:
	var l := ControlLayout.new()
	for mode: String in ["tap", "wheel", "tilt"]:
		for mirrored: bool in [false, true]:
			l.type = mode
			l.fit(Vector2(2340, 1080), Vector4.ZERO, Config.feedback.controls, mirrored)
			l.speedbreaker_shown = false
			assert_eq(l.button_at(l.speedbreaker.get_center()), ControlLayout.NONE, "hidden button ignores touches")
			l.speedbreaker_shown = true
			assert_eq(l.button_at(l.speedbreaker.get_center()), ControlLayout.SPEEDBREAKER)
			for other: Rect2 in [l.nitro, l.handbrake, l.handbrake2, l.brake, l.brake2, l.lights, l.gauge]:
				assert_false(l.speedbreaker.grow(-1.0).intersects(other), "no overlap in %s mirrored=%s" % [mode, mirrored])
