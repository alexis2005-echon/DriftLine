extends GutTest
## Cars sit on the road: the ground under a road is a smooth ramp, not steps, and the car pitches and rolls with it.


## A 3 m grid rising 1 in 10 along x, with one straight road up it.
func _ramp() -> TerrainMap:
	var t := TerrainMap.new()
	t.cols = 100
	t.rows = 20
	t.cell_m = 3.0
	t.size_m = Vector2(t.cols, t.rows) * t.cell_m
	t.water_level = -10.0
	t.water.resize(t.cols * t.rows)
	t.heights.resize(t.cols * t.rows)
	for r in t.rows:
		for c in t.cols:
			t.heights[r * t.cols + c] = (c + 0.5) * t.cell_m * 0.1
	return t


func test_the_ground_under_a_road_up_a_slope_has_no_steps() -> void:
	var t := _ramp()
	var road := PathSamples.new()
	road.build([[20.0, 30.0], [100.0, 30.0], [190.0, 30.0], [280.0, 30.0]], 2.0, false)
	await t.flatten_under([road], 14.0)
	var worst := 0.0
	for x in range(80, 220):
		var before := t.height_at(x - 1.0, 30.0)
		var at := t.height_at(x, 30.0)
		var after := t.height_at(x + 1.0, 30.0)
		worst = maxf(worst, absf((after - at) - (at - before)))
	assert_lt(worst, 0.02, "the grade stays even from metre to metre")


func test_real_hill_roads_are_smooth() -> void:
	for spec: String in ["suburban:hilltop_loop", "coastal:bay_circuit"]:
		var track := Track.new()
		add_child_autofree(track)
		await track.load_from(Config.track_data(spec), false, true)
		var rough := 0
		var n := int(track.main.length) - 2
		for s in n:
			var a := track.height_at(track.main.pos_at_s(s))
			var b := track.height_at(track.main.pos_at_s(s + 1.0))
			var c := track.height_at(track.main.pos_at_s(s + 2.0))
			if absf((c - b) - (b - a)) > 0.04:
				rough += 1
		assert_lt(float(rough) / n, 0.02, "%s: share of metres where the grade jumps" % spec)


func test_a_car_takes_the_pitch_and_roll_of_the_ground() -> void:
	# rises 10% towards -z (ahead at heading 0) and 5% towards +x (the right side)
	var ground := func(p: Vector2) -> float: return -p.y * 0.1 + p.x * 0.05
	var pose := CarController.ground_pose(ground, Vector2.ZERO, 0.0, 1.4, 0.8)
	assert_almost_eq(pose.x, 0.0, 0.001, "height under the middle")
	assert_almost_eq(pose.y, atan(0.1), 0.001, "nose up")
	assert_almost_eq(pose.z, atan(0.05), 0.001, "right side up")
	var back := CarController.ground_pose(ground, Vector2.ZERO, PI, 1.4, 0.8)
	assert_almost_eq(back.y, -atan(0.1), 0.001, "nose down going the other way")
	assert_almost_eq(back.z, -atan(0.05), 0.001)


func test_a_step_beside_the_road_does_not_tip_the_car_over() -> void:
	var cliff := func(p: Vector2) -> float: return 20.0 if p.x > 0.5 else 0.0
	var pose := CarController.ground_pose(cliff, Vector2.ZERO, 0.0, 1.4, 0.8)
	assert_lte(absf(pose.z), deg_to_rad(15.0) + 0.001)


func test_a_car_on_a_hill_road_points_up_it() -> void:
	var track := Track.new()
	add_child_autofree(track)
	await track.load_from(Config.track_data("suburban:hilltop_loop"), false, true)
	var steep := 0.0
	var best := 0.0
	for s in range(5, int(track.main.length) - 5, 5):
		var rise := track.height_at(track.main.pos_at_s(s + 2.0)) - track.height_at(track.main.pos_at_s(s - 2.0))
		if absf(rise) > absf(best):
			best = rise
			steep = s
	var c := CarController.new()
	add_child_autofree(c)
	c.setup(track, 1, true)
	c.place({"pos": track.main.pos_at_s(steep), "heading": track.main.heading_at_s(steep)})
	assert_almost_eq(c.rotation.x, atan(best / 4.0), deg_to_rad(1.5), "pitched with the road")
	assert_almost_eq(c.position.y, track.height_at(c.model.pos) + Track.ROAD_Y + Track.ROAD_LIFT, 0.1, "on the road surface, not under it")
	for e: Variant in get_errors():
		if e.contains_text("begun"):   # the headlight pool mesh, as in test_chase_camera
			e.handled = true
