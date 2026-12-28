extends GutTest
## The freight train of Prairie Junction and the jump record of The Steps.

var _port: Track


func before_all() -> void:
	_port = Track.new()
	_port.load_from(Config.track_data("ironhook_port:steps_loop"), false, true)


func after_all() -> void:
	_port.free()


func _train(route: String) -> Array:
	var t := Track.new()
	add_child_autofree(t)
	t.load_from(Config.track_data("prairie_junction:" + route), false, true)
	var train := SetTrain.new()
	add_child_autofree(train)
	train.setup(t, route)
	return [t, train]


func test_the_finish_train_crosses_as_the_player_arrives() -> void:
	var train: SetTrain = _train("county_road_run")[1]
	assert_eq(train.arrive, INF)
	train.tick(20.0, 900.0, 25.0, [])
	assert_eq(train.arrive, INF, "far from the finish: not started")
	train.tick(30.0, 250.0, 25.0, [])
	assert_almost_eq(train.arrive, 40.0, 0.001, "due when the player is")
	train.tick(31.0, 200.0, 10.0, [])
	assert_almost_eq(train.arrive, 40.0, 0.001, "and it does not wait")
	var cfg := SetTrain.config()
	assert_true(SetTrain.closed(40.0, 40.0 - 5.0, cfg), "gates down before")
	assert_false(SetTrain.closed(40.0, 40.0 - 7.0, cfg))
	assert_eq(SetTrain.head_x(420.0, 40.0, 40.0, cfg), 420.0)


func test_other_routes_get_it_now_and_then() -> void:
	var cfg := SetTrain.config()
	assert_eq(SetTrain.next_pass(0.0, cfg), float(cfg.first_s))
	var later := SetTrain.next_pass(float(cfg.first_s) + 60.0, cfg)
	assert_eq(later, float(cfg.first_s) + float(cfg.every_s))


func test_no_route_crosses_the_rails() -> void:
	var line := float(MapSet.of("prairie_junction").railway.line[0][1])
	for def: Dictionary in MapPack.definition("prairie_junction").routes:
		var t := Track.new()
		t.load_from(Config.track_data("prairie_junction:%s" % def.id), false, true)
		var near := 0
		for i in t.main.count:
			if absf(t.main.points[i].y - line) < 12.0:
				near += 1
		assert_eq(near, 0, str(def.id))
		t.free()


func test_the_train_is_a_wall() -> void:
	var made := _train("harvest_run")
	var train: SetTrain = made[1]
	var sim := VehicleSim.new()
	sim.configure(Config.car(1), Config.physics, Config.surfaces)
	sim.attach(made[0])
	sim.place(Vector2(train.cross.x, 1323.0), PI)
	sim.model.vel = Vector2(0, 15)
	train.tick(train.arrive + 2.0, INF, 0.0, [sim])
	assert_lt(sim.model.pos.y, 1323.0, "pushed back off the rails")


func _jump_sim() -> VehicleSim:
	var sim := VehicleSim.new()
	sim.configure(Config.car(1), Config.physics, Config.surfaces)
	sim.attach(_port)
	var steps: Dictionary = _port.raised.roads[1]
	sim.air.takeoff_pos = RaisedRoads.point_at(steps, 269.0)
	sim.place(RaisedRoads.point_at(steps, 290.0), 0.0)
	sim.air.takeoff_pos = RaisedRoads.point_at(steps, 269.0)
	sim.landed_m = 21.0
	return sim


func test_only_the_drops_of_the_steps_count_and_only_on_the_road() -> void:
	var jump := JumpRecord.make(_port, 0.0)
	var steps: Dictionary = _port.raised.roads[1]
	var from := RaisedRoads.point_at(steps, 269.0)
	var to := RaisedRoads.point_at(steps, 290.0)
	assert_true(jump.counts(from, to, 1.0, 7.0))
	assert_false(jump.counts(from, to, 9.0, 7.0), "landed off the road")
	assert_false(jump.counts(RaisedRoads.point_at(steps, 150.0), to, 1.0, 7.0), "not a drop")
	var sky: Dictionary = _port.raised.roads[0]
	assert_false(jump.counts(RaisedRoads.point_at(sky, 566.0), RaisedRoads.point_at(sky, 590.0), 1.0, 7.0), "the Skyway")
	assert_true(JumpRecord.on_route("ironhook_port", "steps_loop"))
	assert_false(JumpRecord.on_route("ironhook_port", "night_shift"))
	assert_false(JumpRecord.on_route("coastal", "steps_loop"))


func test_a_record_stands_after_two_seconds_without_a_reset() -> void:
	var jump := JumpRecord.make(_port, 18.0)
	var sim := _jump_sim()
	assert_eq(jump.landed(sim), 21.0)
	assert_eq(jump.tick(sim, 1.0), 0.0, "still waiting")
	assert_eq(jump.tick(sim, 1.1), 21.0)
	assert_eq(jump.best, 21.0)
	sim.landed_m = 25.0
	jump.landed(sim)
	sim.respawns += 1
	assert_eq(jump.tick(sim, 3.0), 0.0, "reset: it does not count")
	assert_eq(jump.best, 21.0)


func test_the_record_is_saved_and_old_saves_load() -> void:
	var p := Profile.new_game(1)
	p.jumps["F"] = 21.4
	assert_almost_eq(float(Profile.from_dict(p.to_dict()).jumps.F), 21.4, 0.001)
	var old := p.to_dict()
	old.erase("jumps")
	assert_eq(Profile.from_dict(old).jumps, {})
