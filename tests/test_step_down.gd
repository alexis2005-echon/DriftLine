extends GutTest
## REWORK Part 2: automatic step-down order, restore and the 30 fps offer.

const RULES := {"window_s": 0.5, "late": 0.9, "smooth": 0.97, "restore_s": 10.0, "scale_step": 0.05, "min_scale": 0.5, "offer_s": 5.0}


## Feeds `secs` of frames at `fps`; returns how often something changed.
func _run(s: StepDown, fps: float, secs: float) -> int:
	var changes := 0
	for i in int(round(secs * fps)):
		if s.tick(1.0 / fps):
			changes += 1
	return changes


func test_smooth_frames_change_nothing() -> void:
	var s := StepDown.new(RULES, 0.75, 60)
	assert_eq(_run(s, 60.0, 30.0), 0)
	assert_eq(s.level, 0)
	assert_almost_eq(s.scale, 0.75, 0.001)


func test_scale_goes_down_first_and_stops_at_half() -> void:
	var s := StepDown.new(RULES, 0.6, 60)
	_run(s, 40.0, 0.55)
	assert_eq(s.level, 1)
	assert_almost_eq(s.scale, 0.55, 0.001)
	_run(s, 40.0, 0.55)
	assert_eq(s.level, 1)
	assert_almost_eq(s.scale, 0.5, 0.001)
	_run(s, 40.0, 0.55)
	assert_eq(s.level, StepDown.EFFECTS)
	assert_almost_eq(s.scale, 0.5, 0.001)


func test_every_step_is_reached_in_order() -> void:
	var s := StepDown.new(RULES, 0.6, 60)
	var seen: Array[int] = []
	for i in 40:
		if _run(s, 40.0, 0.5) > 0 and not seen.has(s.level):
			seen.append(s.level)
	assert_eq(seen, [1, StepDown.EFFECTS, StepDown.SCENERY, StepDown.EXTRAS] as Array[int])


func test_ten_smooth_seconds_give_one_step_back() -> void:
	var s := StepDown.new(RULES, 0.6, 60)
	_run(s, 40.0, 10.0)
	assert_eq(s.level, StepDown.EXTRAS)
	_run(s, 60.0, 9.0)
	assert_eq(s.level, StepDown.EXTRAS)
	_run(s, 60.0, 1.6)
	assert_eq(s.level, StepDown.SCENERY)


func test_full_restore_returns_to_the_preset() -> void:
	var s := StepDown.new(RULES, 0.75, 60)
	_run(s, 40.0, 10.0)
	_run(s, 60.0, 200.0)   # one small step per 10 smooth seconds
	assert_eq(s.level, 0)
	assert_almost_eq(s.scale, 0.75, 0.001)


func test_30_fps_is_offered_once_and_only_when_stuck() -> void:
	var s := StepDown.new(RULES, 0.6, 60)
	_run(s, 40.0, 3.0)
	assert_false(s.wants_30())
	_run(s, 40.0, 10.0)
	assert_true(s.wants_30())
	assert_false(s.wants_30(), "asked once")
	assert_eq(s.cap, 60, "never switched by itself")


func test_no_offer_on_a_30_cap() -> void:
	var s := StepDown.new(RULES, 0.6, 30)
	_run(s, 20.0, 20.0)
	assert_false(s.wants_30())
