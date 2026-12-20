extends GutTest
## GDM-05 wall hit / wall kiss, GDM-02 throttle ramp, SYS-03 rule 8 respawn. Pure logic.

var _cfg: Dictionary


func before_each() -> void:
	_cfg = JsonData.load_file("res://data/walls.json")


func test_wall_hit_loses_30_percent_speed() -> void:
	var r := Walls.resolve(Vector2(0, -20), Vector2(0, 1), false, _cfg)
	assert_eq(r.kind, "hit")
	assert_almost_eq(r.vel.length(), 20.0 * 0.7, 0.01)
	assert_gt(r.vel.y, 0.0, "bounces away from the wall")


func test_wall_kiss_needs_drift_and_shallow_angle() -> void:
	var shallow := Vector2(20, -3)   # sin angle ~0.15
	assert_eq(Walls.resolve(shallow, Vector2(0, 1), true, _cfg).kind, "kiss")
	assert_eq(Walls.resolve(shallow, Vector2(0, 1), false, _cfg).kind, "hit", "not drifting = hit")
	assert_eq(Walls.resolve(Vector2(10, -20), Vector2(0, 1), true, _cfg).kind, "hit", "steep angle = hit")
	var k := Walls.resolve(shallow, Vector2(0, 1), true, _cfg)
	assert_almost_eq(k.vel.length(), 20.0 * 0.97, 0.3)


func test_throttle_ramps_over_0_4_s() -> void:
	assert_eq(Walls.throttle_ramp(0.0, _cfg), 0.0)
	assert_almost_eq(Walls.throttle_ramp(0.2, _cfg), 0.5, 0.001)
	assert_eq(Walls.throttle_ramp(1.0, _cfg), 1.0)


func test_respawn_conditions() -> void:
	var rc: Dictionary = _cfg.respawn
	assert_eq(Respawn.reason(5.0, false, false, 0.0, rc), "")
	assert_eq(Respawn.reason(60.0, false, false, 0.0, rc), "off_track")
	assert_eq(Respawn.reason(5.0, true, false, 0.0, rc), "off_track")
	assert_eq(Respawn.reason(5.0, false, true, 0.0, rc), "flipped")
	assert_eq(Respawn.reason(5.0, false, false, 4.9, rc), "")
	assert_eq(Respawn.reason(5.0, false, false, 5.0, rc), "stuck")


func test_respawn_pose_faces_forward() -> void:
	var p := PathSamples.new()
	p.build([[0.0, 0.0], [0.0, -100.0], [0.0, -200.0]], 2.0, false)
	var pose := Respawn.pose_on_path(p, 10, 0.0, true)
	assert_almost_eq(pose.heading, 0.0, 0.05)
	var back := Respawn.pose_on_path(p, 10, PI, false)
	assert_almost_eq(absf(back.heading), PI, 0.05, "undirected road: keeps the way the car pointed")
