extends GutTest
## GDM-07 rule 4 ghost lap recorder.


func _lap(g: GhostLap, seconds: float, speed: float) -> bool:
	g.begin_lap()
	var t := 0.0
	while t < seconds:
		g.tick(1.0 / 60.0, Vector2(t * speed, 0.0), 0.0)
		t += 1.0 / 60.0
	return g.finish_lap(seconds)


func test_keeps_only_the_fastest_lap() -> void:
	var g := GhostLap.new()
	assert_true(_lap(g, 5.0, 10.0))
	assert_false(_lap(g, 6.0, 8.0), "slower lap is not kept")
	assert_eq(g.best_time, 5.0)
	assert_true(_lap(g, 4.0, 12.0))
	assert_eq(g.best_time, 4.0)


func test_pose_interpolates_and_holds_at_the_end() -> void:
	var g := GhostLap.new()
	_lap(g, 4.0, 10.0)
	assert_almost_eq(g.pose_at(2.0).pos.x, 20.0, 1.0)
	assert_almost_eq(g.pose_at(99.0).pos.x, 40.0, 1.5)


func test_no_ghost_before_a_lap_is_done() -> void:
	assert_true(GhostLap.new().pose_at(1.0).is_empty())
