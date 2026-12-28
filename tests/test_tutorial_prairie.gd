extends GutTest
## Three new maps, part 3: the tutorial on Prairie Junction, step by step along County Road Run.


func test_the_steps_match_the_map_set() -> void:
	var t: Dictionary = Config.tutorial
	assert_eq(t.track, "prairie_junction:county_road_run")
	var want: Array = MapSet.of("prairie_junction").tutorial
	assert_eq(t.steps.size(), want.size())
	var worst := float(Config.modes.countdown_s)
	for i in want.size():
		var s: Dictionary = t.steps[i]
		assert_eq([s.id, float(s.from_m), float(s.to_m)], [want[i].step, float(want[i].from), float(want[i].to)])
		worst += float(s.timeout_s)
	assert_lt(worst, 180.0)
	assert_string_contains(t.steps[3].text.to_lower(), "sharp corner")
	assert_string_contains(t.steps[4].text, "highway into town")
	assert_string_contains(t.steps[5].text, "Turn onto Main Street and reach the courthouse")


func test_a_step_waits_for_its_stretch_of_road_and_never_stalls() -> void:
	var steps: Array = Config.tutorial.steps
	var w := TutorialRule.window(steps, 2)
	assert_eq([w.from_m, w.to_m], [1038.0, 1624.0])
	assert_eq([w.begin_by_s, w.end_by_s], [float(steps[0].timeout_s) + float(steps[1].timeout_s),
		float(steps[0].timeout_s) + float(steps[1].timeout_s) + float(steps[2].timeout_s)])
	assert_false(TutorialRule.begins(w, 900.0, 10.0), "not on the stretch yet")
	assert_true(TutorialRule.begins(w, 1040.0, 10.0))
	assert_true(TutorialRule.begins(w, 200.0, w.begin_by_s), "a slow car still gets the lesson")
	assert_true(TutorialRule.ends(w, false, 1630.0, 10.0), "the stretch is behind the car")
	assert_true(TutorialRule.ends(w, true, 1100.0, 10.0))
	assert_true(TutorialRule.ends(w, false, 1100.0, w.end_by_s))
	assert_false(TutorialRule.ends(w, false, 1100.0, 10.0))


func test_the_road_has_the_sharp_corners_the_lesson_asks_for() -> void:
	var t := Track.new()
	autofree(t)
	t.load_from(TrackGen.track_data(str(Config.tutorial.track)), false, false)
	var s: Dictionary = Config.tutorial.steps[3]
	var tight := 0.0
	for i in t.main.count:
		var at := t.main.s_of(i)
		if at >= float(s.from_m) and at <= float(s.to_m) and absf(t.main.kappas[i]) >= float(s.need):
			tight += t.main.ds
	assert_gt(tight, 40.0, "metres of sharp corner inside the corner step")
