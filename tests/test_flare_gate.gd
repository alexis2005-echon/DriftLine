extends GutTest
## ENV-09: flares replace the overhead arches at checkpoints and the start / finish line.


func _track(spec: String) -> Track:
	var t := Track.new()
	add_child_autofree(t)
	t.load_from(Config.track_data(spec), true, true)
	return t


func test_every_gate_has_flares_on_both_sides_and_nothing_overhead() -> void:
	var t := _track("city:bridge_run")
	for old in ["GatePosts", "GateBars", "GantryPosts", "GantryBars"]:
		assert_null(t.get_node_or_null(old), old)
	var hw := t.road_width * 0.5
	for s: float in Array(t.checkpoints_s) + [0.0, t.main.length - 6.0]:
		var i := t.main.index_at_s(s)
		var sides := {}
		for xf in t.flares._stands:
			var d := Vector2(xf.origin.x, xf.origin.z) - t.main.points[i]
			if d.length() < hw + 5.0:
				var lat := d.dot(t.main.tangents[i].orthogonal())
				assert_gt(absf(lat), hw, "stand is off the road")
				sides[signf(lat)] = true
		assert_eq(sides.size(), 2, "flares on both sides at %.0f m" % s)


func test_two_draw_calls_for_all_gates() -> void:
	assert_eq(_track("closed_circuit:closed_circuit_lap").flares.get_child_count(), 2)


func test_burst_picks_the_passed_gate_and_ends() -> void:
	var t := _track("closed_circuit:closed_circuit_lap")
	var f := t.flares
	var was := UiTheme.reduced_motion
	UiTheme.reduced_motion = false
	f.burst(t.main.length - 1.0)   # just before the line on a loop: the start / finish gate
	assert_eq(f._gate_s[f._burst_gate], 0.0)
	f._process(99.0)
	assert_eq(f._burst_gate, -1)
	UiTheme.reduced_motion = true
	f.burst(0.0)
	assert_eq(f._burst_gate, -1, "no burst with Reduced motion")
	UiTheme.reduced_motion = was
