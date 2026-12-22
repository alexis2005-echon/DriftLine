extends GutTest
## GDM-05 wall hit / graze slowdown, car-to-car collision, GDM-02 throttle ramp, SYS-03 rule 8 respawn. Pure logic.

var _cfg: Dictionary


func before_each() -> void:
	_cfg = JsonData.load_file("res://data/walls.json")


func test_wall_hit_loses_30_percent_speed() -> void:
	var r := Walls.resolve(Vector2(0, -20), Vector2(0, 1), false, _cfg)
	assert_eq(r.kind, "hit")
	assert_almost_eq(r.vel.length(), 20.0 * 0.7, 0.01)
	assert_gt(r.vel.y, 0.0, "bounces away from the wall")


func test_graze_slides_along_the_wall_but_still_slows_the_car() -> void:
	var shallow := Vector2(20, -3)   # sin angle ~0.15
	for drifting in [true, false]:
		var g := Walls.resolve(shallow, Vector2(0, 1), drifting, _cfg)
		assert_eq(g.kind, "hit", "no kiss any more: every contact is a hit")
		assert_true(g.graze)
		assert_almost_eq(g.vel.length(), shallow.length() * 0.85, 0.01, "graze loses 15% speed")
		assert_almost_eq(g.vel.y, 0.0, 0.01, "slides along the wall")
	var steep := Walls.resolve(Vector2(10, -20), Vector2(0, 1), true, _cfg)
	assert_eq(steep.kind, "hit")
	assert_false(steep.graze)


func test_car_contact_pushes_cars_apart_and_ignores_far_cars() -> void:
	var cc: Dictionary = _cfg.collision
	assert_false(CarCollision.contact(Vector2.ZERO, 0.0, Vector2(20, 0), 0.0, cc).hit)
	assert_false(CarCollision.contact(Vector2.ZERO, 0.0, Vector2(6, 0), 0.0, cc).hit, "side by side with a gap")
	var c := CarCollision.contact(Vector2.ZERO, 0.0, Vector2(1.5, 0), 0.0, cc)
	assert_true(c.hit)
	assert_lt(c.normal.x, 0.0, "normal points from b towards a")
	var bo := CarCollision.bounce(Vector2(10, 0), Vector2.ZERO, c.normal, c.depth, cc)
	assert_false(bo.is_empty())
	assert_lt(bo.impulse_a.x, 0.0, "the car that hits is pushed back")
	assert_gt(bo.impulse_b.x, 0.0, "the car that is hit is pushed forward")
	assert_true(CarCollision.bounce(Vector2(-10, 0), Vector2.ZERO, c.normal, c.depth, cc).is_empty(), "already moving apart")


func test_nose_to_tail_contact_is_detected() -> void:
	var cc: Dictionary = _cfg.collision
	# heading 0 faces -z: car b is 3.5 m behind car a (z +3.5)
	assert_true(CarCollision.contact(Vector2.ZERO, 0.0, Vector2(0, 3.5), 0.0, cc).hit)
	assert_false(CarCollision.contact(Vector2.ZERO, 0.0, Vector2(0, 6.5), 0.0, cc).hit)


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
