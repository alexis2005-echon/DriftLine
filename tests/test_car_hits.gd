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


func test_a_hard_hit_slows_hitter_by_closing_speed_and_shoves_victim() -> void:
	var sims := _pair(20.0)
	var v_riv := sims[1].model.speed()
	var bumped: Array[int] = []
	CarCollision.resolve_all(sims, Config.physics.walls.collision, bumped)
	assert_gte(sims[0].model.speed(), 30.0 * 0.70 - 0.8, "hitter keeps at least ~70% minus scrub")
	assert_lte(sims[1].model.speed(), v_riv + 0.001, "victim real speed never rises")
	assert_gt(sims[1]._shove.length(), 1.0, "victim receives a shove")
	assert_almost_eq(sims[1]._shove_dur, 0.6, 0.001)
	assert_eq(sims[0].stun_t, 0.0)
	assert_between(sims[1].stun_t, 0.2, 0.8)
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
	sim.model.vel = Vector2(sin(pose.heading), -cos(pose.heading)) * 20.0
	var vel_dir_before := sim.model.vel.normalized()
	var kick_before := sim._kick
	sim.drive_player(1.0, false, false, 1.0 / 60.0)
	assert_lt(absf(sim._kick), absf(kick_before), "kick decays")
	assert_almost_eq(sim.model.vel.normalized().angle_to(vel_dir_before), 0.0, 0.05, "kick turns body, not velocity")
	sim._kick = 0.0
	sim.model.vel = Vector2.ZERO
	var held := VehicleSim.new()
	held.configure(Config.car(1), Config.physics, Config.surfaces)
	held.attach(t)
	held.place(pose.pos, pose.heading)
	for tick in 20:
		sim.drive_player(1.0, true, false, 1.0 / 60.0)
		held.drive_player(1.0, false, false, 1.0 / 60.0)
	assert_lt(sim.model.speed(), held.model.speed(), "softer throttle")
	assert_lt(absf(sim.model.steer), absf(held.model.steer), "softer steering")
	assert_false(sim.model.drifting, "no handbrake")
	for tick in 60:
		sim.drive_player(0.0, false, false, 1.0 / 60.0)
	assert_lte(sim.stun_t, 0.0, "control comes back")
	assert_lte(sim._shove_t, 0.0, "shove faded to zero")


func test_per_pair_same_contact_cooldown_allows_third_car() -> void:
	var t := _straight_track()
	autofree(t)
	var a := VehicleSim.new()
	var b := VehicleSim.new()
	var c := VehicleSim.new()
	for sim in [a, b, c]:
		sim.configure(Config.car(1), Config.physics, Config.surfaces)
		sim.attach(t)
	a.place(Vector2(0, -100.0), 0.0)
	b.place(Vector2(0, -104.2), 0.0)
	c.place(Vector2(0, -200.0), 0.0)
	a.model.vel = Vector2(0, -30.0)
	b.model.vel = Vector2(0, -15.0)
	var bumped: Array[int] = []
	var ab: Array[VehicleSim] = [a, b]
	CarCollision.resolve_all(ab, Config.physics.walls.collision, bumped)
	assert_eq(bumped.size(), 2, "first hit counts")
	var bumps_after_first := a.car_bumps
	a.model.pos = Vector2(0, -100.0)
	b.model.pos = Vector2(0, -104.2)
	a.model.vel = Vector2(0, -30.0)
	b.model.vel = Vector2(0, -15.0)
	CarCollision.resolve_all(ab, Config.physics.walls.collision, bumped)
	assert_eq(bumped.size(), 0, "repeat hit with same rival suppressed")
	assert_eq(a.car_bumps, bumps_after_first)
	# A third rival within the same second MUST still react.
	a.model.pos = Vector2(0, -100.0)
	a.model.vel = Vector2(0, -30.0)
	c.place(Vector2(0, -104.2), 0.0)
	c.model.vel = Vector2(0, -15.0)
	var ac: Array[VehicleSim] = [a, c]
	CarCollision.resolve_all(ac, Config.physics.walls.collision, bumped)
	assert_eq(bumped.size(), 2, "hit with a different rival reacts")
	assert_eq(a.car_bumps, bumps_after_first + 1)


func test_head_on_splits_equally_and_light_mode_unchanged() -> void:
	var t := _straight_track()
	autofree(t)
	var a := VehicleSim.new()
	var b := VehicleSim.new()
	for sim in [a, b]:
		sim.configure(Config.car(1), Config.physics, Config.surfaces)
		sim.attach(t)
	a.place(Vector2(0, -100.0), 0.0)
	b.place(Vector2(0, -104.0), PI)
	a.model.vel = Vector2(0, -30.0)
	b.model.vel = Vector2(0, 30.0)
	var bumped: Array[int] = []
	var pair: Array[VehicleSim] = [a, b]
	CarCollision.resolve_all(pair, Config.physics.walls.collision, bumped)
	assert_almost_eq(a.model.speed(), b.model.speed(), 0.01, "true head-on splits equally")
	assert_lt(a.model.speed(), 5.0, "no 30% cap on true head-on")

	var la := VehicleSim.new()
	var lb := VehicleSim.new()
	for sim in [la, lb]:
		sim.configure(Config.car(1), Config.physics, Config.surfaces)
	la.model.reset(Vector2(0, 0), 0.0)
	lb.model.reset(Vector2(0, -4.2), 0.0)
	la.model.vel = Vector2(0, -30.0)
	lb.model.vel = Vector2(0, -10.0)
	var lpair: Array[VehicleSim] = [la, lb]
	CarCollision.resolve_all(lpair, Config.physics.walls.collision, bumped, 0.0, false)
	assert_eq([la.stun_t, lb.stun_t], [0.0, 0.0], "hard=false has no stun")
	assert_gt(lb.model.speed(), 10.0, "hard=false keeps old bounce path")


func test_a_light_rub_does_neither() -> void:
	var sims := _pair(1.5)
	var bumped: Array[int] = []
	CarCollision.resolve_all(sims, Config.physics.walls.collision, bumped)
	assert_eq([sims[0].stun_t, sims[1].stun_t], [0.0, 0.0])
	assert_gt(sims[0].model.speed(), 11.5 * 0.7, "only the light bump")


func _straight_track() -> Track:
	var t := Track.new()
	var p := PathSamples.new()
	p.from_points(PackedVector2Array([Vector2(0, 0), Vector2(0, -200), Vector2(0, -400)]), false)
	t.main = p
	t.roads = [p]
	t.road_width = 14.0
	return t


func test_rear_hit_keeps_speed_and_never_boosts_rival() -> void:
	var t := _straight_track()
	autofree(t)
	var v_hit := 110.0 / 3.6
	var v_riv := 86.0 / 3.6
	var sims: Array[VehicleSim] = []
	for i in 2:
		var sim := VehicleSim.new()
		sim.configure(Config.car(1), Config.physics, Config.surfaces)
		sim.attach(t)
		sim.place(Vector2(0, -100.0 if i == 0 else -104.2), 0.0)
		sim.model.vel = Vector2(0, -(v_hit if i == 0 else v_riv))
		sim.update_roads()
		sims.append(sim)
	var bumped: Array[int] = []
	CarCollision.resolve_all(sims, Config.physics.walls.collision, bumped)
	assert_lte(sims[1].model.speed(), v_riv + 0.01, "rival speed never rises")
	assert_gte(sims[0].model.speed(), v_hit * (2.0 / 3.0), "hitter keeps at least two thirds of its speed")


func test_side_contact_at_15_offsets_neither_loses_over_10_pct() -> void:
	var t := _straight_track()
	autofree(t)
	var base := 110.0 / 3.6
	for k in 15:
		var dz := -3.0 + k * 0.3
		var a := VehicleSim.new()
		a.configure(Config.car(1), Config.physics, Config.surfaces)
		a.attach(t)
		a.place(Vector2(-1.7, -150.0 + dz), 0.0)
		a.model.vel = Vector2(1.2, -base)
		a.update_roads()
		var b := VehicleSim.new()
		b.configure(Config.car(1), Config.physics, Config.surfaces)
		b.attach(t)
		b.place(Vector2(0.0, -150.0), 0.0)
		b.model.vel = Vector2(0.0, -base)
		b.update_roads()
		var v0 := a.model.speed()
		var v1 := b.model.speed()
		var bumped: Array[int] = []
		var pair: Array[VehicleSim] = [a, b]
		CarCollision.resolve_all(pair, Config.physics.walls.collision, bumped)
		assert_gte(a.model.speed(), v0 * 0.90, "offset %.1f m: car A keeps >= 90%%" % dz)
		assert_gte(b.model.speed(), v1 * 0.90, "offset %.1f m: car B keeps >= 90%%" % dz)
