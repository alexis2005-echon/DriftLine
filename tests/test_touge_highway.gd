extends GutTest
## GDM-30 touge duel scoring, GDM-29 highway clock, combo and traffic rows, UI-26 photo camera and crop.


func test_the_better_total_of_two_runs_wins() -> void:
	var c: Dictionary = Config.modes.touge
	assert_false(Touge.player_leads([]), "first you chase")
	assert_true(Touge.player_leads([-20.0]), "then you lead")
	assert_false(Touge.outcome([-20.0], c).done)
	assert_true(Touge.outcome([-20.0, 30.0], c).won)
	assert_false(Touge.outcome([-20.0, 10.0], c).won)
	assert_true(Touge.outcome([6.0, -2.0], c).won, "passing in run 1 counts for you, being passed in run 2 against you")


func test_a_big_gap_ends_it_and_a_tie_needs_one_more_run() -> void:
	var c: Dictionary = Config.modes.touge
	var lost := Touge.outcome([-80.0], c)
	assert_true(lost.done and not lost.won and lost.why == "gap")
	assert_true(Touge.outcome([-20.0, 95.0], c).won)
	assert_false(Touge.outcome([-20.0, 22.0], c).done, "2 m apart")
	assert_true(Touge.outcome([-20.0, 22.0, 14.0], c).won, "led by more than the 13 m start")
	assert_false(Touge.outcome([-20.0, 22.0, 9.0], c).won, "the rival closed in")
	assert_true(Touge.outcome([-22.0, 20.0, -9.0], c).won, "closed in from 13 m behind")


func test_near_misses_build_a_combo_and_contact_ends_it() -> void:
	var c: Dictionary = Config.modes.highway
	assert_true(HighwayScore.is_near_miss(-3.0, 10.0, c))
	assert_false(HighwayScore.is_near_miss(3.8, 10.0, c), "a lane apart")
	assert_false(HighwayScore.is_near_miss(3.0, 4.0, c), "too slow to be brave")
	var s := HighwayScore.new()
	s.setup(c, "F")
	var got: Array = range(6).map(func(_i: int) -> int: return s.near_miss())
	assert_eq(got, [100, 200, 300, 400, 500, 500])
	s.touch()
	assert_eq(s.combo, 0)
	assert_almost_eq(s.clock, 27.0, 0.001)
	s.near_miss()
	for i in 60 * 4 + 2:
		s.advance(0.0, 1.0 / 60.0)
	assert_eq(s.combo, 0, "4 s without a near miss")


func test_gates_give_time_and_a_little_less_each() -> void:
	var s := HighwayScore.new()
	s.setup(Config.modes.highway, "F")
	assert_eq(s.advance(299.0, 1.0), 0.0)
	var one := s.advance(2.0, 1.0)
	var two := s.advance(300.0, 1.0)
	assert_almost_eq(one, 300.0 / (25.0 * 0.82), 0.01)
	assert_almost_eq(two, one * 0.97, 0.01)
	s.advance(0.0, 500.0)
	assert_true(s.done())


func test_every_row_leaves_a_lane_and_never_asks_for_two_at_once() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var free: Array = [0, 1, 2]
	for i in 500:
		var next := LaneRows.free_of(LaneRows.next_blocked(free, rng, 0.45))
		assert_true(next.size() >= 1 and LaneRows.reachable(free, next), "row %d: %s after %s" % [i, next, free])
		free = next


func test_traffic_comes_back_far_ahead_and_never_from_behind() -> void:
	var c: Dictionary = Config.modes.highway
	var rows := LaneRows.new()
	rows.setup(c, "F", 0.0, 3)
	var s := 0.0
	var before := rows.cars.map(func(r: Dictionary) -> int: return r.row)
	for i in 60 * 60:
		var v := 25.0 if i < 60 * 40 else 0.0   # then the player stands still
		s += v / 60.0
		for e: Dictionary in rows.tick(1.0 / 60.0, s, 50.0, v):
			assert_ne(e.kind, "touch")
		for k in rows.cars.size():
			if rows.cars[k].live and rows.cars[k].row != before[k]:
				before[k] = rows.cars[k].row
				assert_gt(rows.cars[k].s - s, 150.0, "it appears out of sight")
			if rows.cars[k].live and rows.cars[k].passed:
				assert_lt(rows.cars[k].s - s, 0.1, "nobody drives into a stopped player")


func test_both_events_are_on_their_maps() -> void:
	for spec: String in ["maple_switchbacks:touge", "midnight_bayline:highway"]:
		var def := MapPack.definition(spec.get_slice(":", 0))
		assert_true(EventSelect.routes_of(def).any(func(r: Dictionary) -> bool: return r.id == spec.get_slice(":", 1)), spec)
		assert_ne(EventSelect.track_of(spec), spec)
	assert_eq(EventSelect.track_of("city:bridge_run"), "city:bridge_run")


func test_the_photo_camera_stays_out_of_the_ground_and_of_buildings() -> void:
	var hill := func(p: Vector2) -> float: return maxf(p.x, 0.0)            # rises to the right
	var house := func(p: Vector2) -> bool: return p.y < -5.0                # starts 5 m in front
	for yaw: float in [0.0, 1.0, 1.57, 3.14, 4.5, 6.0]:
		var at := PhotoStore.camera_at(Vector3(0, 0.5, 0), yaw, 0.05, 14.0, 3.0, 0.4, hill, house)
		assert_gte(at.y, float(hill.call(Vector2(at.x, at.z))) + 0.399, "yaw %.1f" % yaw)
		assert_false(house.call(Vector2(at.x, at.z)), "yaw %.1f" % yaw)


func test_a_picture_is_cropped_and_saved_or_goes_to_the_album() -> void:
	assert_eq(PhotoStore.crop_rect(Vector2i(1080, 2400), 1, 1), Rect2i(0, 660, 1080, 1080))
	assert_eq(PhotoStore.crop_rect(Vector2i(1080, 2400), 9, 16).size, Vector2i(1080, 1920))
	var img := Image.create(8, 8, false, Image.FORMAT_RGB8)
	var r := PhotoStore.save(img, "", "user://test_photos")
	assert_true(r.ok and r.in_game)
	assert_eq(PhotoStore.album("user://test_photos").size(), 1)
	DirAccess.remove_absolute(r.path)
