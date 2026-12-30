extends GutTest
## GDM-21: what the recording gives back.


func _rec(minutes: float = 1.0) -> RaceRecording:
	var r := RaceRecording.new()
	r.setup(2, 20.0, minutes, 8.0)
	return r


func _put(r: RaceRecording, t: float, p: Vector2, h: float = 0.0, f: int = 0, force: bool = false) -> bool:
	if not r.begin(t, force):
		return false
	r.set_car(0, p, h, 0.0, f)
	r.set_car(1, p + Vector2(5, 0), h, 0.0, f)
	return true


func test_interpolates_position_heading_and_speed() -> void:
	var r := _rec()
	_put(r, 0.0, Vector2.ZERO, deg_to_rad(170.0), RaceRecording.DRIFT)
	_put(r, 0.05, Vector2(0, -1), deg_to_rad(-170.0))
	r.read(1, 0.025)
	assert_almost_eq(r.pos.y, -0.5, 0.001)
	assert_almost_eq(r.pos.x, 5.0, 0.001)
	assert_almost_eq(absf(rad_to_deg(r.heading)), 180.0, 0.01, "the short way round")
	assert_almost_eq(r.vel.length(), 20.0, 0.01)
	assert_eq(r.flags, RaceRecording.DRIFT)


func test_samples_twenty_times_a_second() -> void:
	var r := _rec()
	for i in 601:
		_put(r, i / 60.0, Vector2(i, 0))
	assert_between(r.count, 200, 202)


func test_snaps_on_a_respawn() -> void:
	var r := _rec()
	_put(r, 0.0, Vector2.ZERO)
	_put(r, 0.05, Vector2(30, 0))
	r.read(0, 0.049)
	assert_eq(r.pos, Vector2.ZERO, "no slide across the gap")
	r.read(0, 0.05)
	assert_eq(r.pos, Vector2(30, 0))


func test_the_last_sample_is_at_the_finish() -> void:
	var r := _rec()
	_put(r, 0.0, Vector2.ZERO)
	_put(r, 0.05, Vector2(1, 0))
	assert_false(_put(r, 0.0666, Vector2(1.3, 0)), "not due yet")
	_put(r, 0.0666, Vector2(1.3, 0), 0.0, 0, true)
	assert_eq(r.end_time(), 0.0666)
	var n := r.count
	_put(r, 0.0666, Vector2(1.4, 0), 0.0, 0, true)
	assert_eq(r.count, n, "a second forced sample overwrites")


func test_ring_buffer_keeps_the_newest() -> void:
	var r := _rec(0.1)   # 6 s
	for i in 400:
		_put(r, i * 0.05, Vector2(i, 0))
	assert_almost_eq(r.end_time(), 399 * 0.05, 0.001)
	assert_almost_eq(r.end_time() - r.start_time(), 6.0, 0.06)
	r.read(0, r.end_time())
	assert_almost_eq(r.pos.x, 399.0, 0.001)
	r.read(0, 0.0)
	assert_almost_eq(r.pos.x, r.start_time() / 0.05, 0.001, "older footage is gone")


func test_events_keep_their_time_and_car() -> void:
	var r := _rec()
	r.note_counts(1.0, 0, 1, 0)
	r.note_counts(1.5, 1, 0, 1)
	r.note_counts(2.0, 0, 1, 0)
	assert_eq(r.events_in(0.0, 3.0), [Vector2i(0, RaceRecording.WALL), Vector2i(1, RaceRecording.BUMP)] as Array[Vector2i])
	assert_eq(r.events_in(1.0, 3.0).size(), 1)


func test_vehicle_knocks_log_and_replay_seek() -> void:
	var r := _rec()
	var vel := Vector2(0.0, -(110.0 / 3.6))
	r.add_vehicle_knock(10.0, 1, 0, vel, 1.0, Vector2(0.0, -50.0), 0.0)
	assert_true(r.latest_vehicle_knock(1, 0, 9.9).is_empty(), "upright before hit")
	var k := r.latest_vehicle_knock(1, 0, 10.2)
	assert_false(k.is_empty(), "found after hit")
	assert_almost_eq(float(k.t), 10.0, 0.001)
	var mid := SetHazards.tip_pose(10.2 - float(k.t), k.vel as Vector2, float(k.side))
	assert_gt(absf(float(mid.roll)), 0.1, "mid-roll during tip")
	assert_gt(float(mid.hop), 0.05, "hopped off ground")
	var done := SetHazards.tip_pose(14.0 - float(k.t), k.vel as Vector2, float(k.side))
	assert_almost_eq(absf(float(done.roll)), deg_to_rad(90.0), 0.02, "settled on its side")
	assert_almost_eq(float(done.lift), 0.7, 0.01, "lifted 0.7 m")
	# Seeking back before the hit clears it cleanly.
	assert_true(r.latest_vehicle_knock(1, 0, 5.0).is_empty())
	assert_true(r.latest_vehicle_knock(0, 0, 12.0).is_empty(), "kind isolation")
