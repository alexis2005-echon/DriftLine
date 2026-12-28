extends GutTest
## Car-to-car hits: the hitter loses its speed, the car run into loses control for a while.


func _pair(closing: float) -> Array[VehicleSim]:
	var out: Array[VehicleSim] = []
	for i in 2:
		var sim := VehicleSim.new()
		sim.configure(Config.car(1), Config.physics, Config.surfaces)
		sim.model.reset(Vector2(0, 0 if i == 0 else -4.2), 0.0)   # the second is just ahead, both facing -y
		out.append(sim)
	out[0].model.vel = Vector2(0, -(10.0 + closing))
	out[1].model.vel = Vector2(0, -10.0)
	return out


func test_a_hard_hit_slows_the_hitter_and_takes_the_other_s_control() -> void:
	var sims := _pair(20.0)
	var bumped: Array[int] = []
	CarCollision.resolve_all(sims, Config.physics.walls.collision, bumped)
	assert_almost_eq(sims[0].model.speed(), 30.0 * 0.25, 0.01, "keeps a quarter")
	assert_eq(sims[0].stun_t, 0.0)
	assert_almost_eq(sims[1].stun_t, 2.0, 0.001)
	assert_eq(sims[1].wall_event, "stun")
	var h: Dictionary = Config.physics.walls.collision.hit
	assert_lte(absf(sims[1]._kick), deg_to_rad(float(h.kick_deg)) + 0.001)
	var t := Track.new()
	autofree(t)
	t.load_from(Config.track_data("closed_circuit:closed_circuit_lap"), false, true)
	var sim := sims[1]
	sim.attach(t)
	var pose := t.grid_pose(t.player_slot)
	sim.model.pos = pose.pos
	sim.model.heading = pose.heading
	sim.model.vel = Vector2.ZERO
	var held := VehicleSim.new()   # the same car with its control, for the same input
	held.configure(Config.car(1), Config.physics, Config.surfaces)
	held.attach(t)
	held.place(pose.pos, pose.heading)
	sim._kick = 0.0
	for tick in 30:
		sim.drive_player(1.0, true, false, 1.0 / 60.0)
		held.drive_player(1.0, false, false, 1.0 / 60.0)
	assert_lt(sim.model.speed(), held.model.speed(), "half throttle")
	assert_lt(absf(sim.model.steer), absf(held.model.steer), "a quarter of the steering")
	assert_false(sim.model.drifting, "no handbrake")
	for tick in 100:
		sim.drive_player(0.0, false, false, 1.0 / 60.0)
	assert_lte(sim.stun_t, 0.0, "control comes back")


func test_a_light_rub_does_neither() -> void:
	var sims := _pair(1.5)
	var bumped: Array[int] = []
	CarCollision.resolve_all(sims, Config.physics.walls.collision, bumped)
	assert_eq([sims[0].stun_t, sims[1].stun_t], [0.0, 0.0])
	assert_gt(sims[0].model.speed(), 11.5 * 0.7, "only the light bump")
