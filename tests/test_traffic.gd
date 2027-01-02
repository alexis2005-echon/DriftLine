extends GutTest
## Big Rework page 4: one traffic system: lanes, both directions, behaviours, eight models. Also GDM-09 rule 5 (contact).

const KINDS := ["hatch", "sedan", "suv", "pickup", "van", "jeepney", "truck", "bus"]


func _straight() -> PathSamples:
	var p := PathSamples.new()
	p.from_points(PackedVector2Array([Vector2(0, 0), Vector2(0, -300), Vector2(0, -600), Vector2(0, -900)]), false)
	return p


func _flow(change: Dictionary = {}) -> TrafficFlow:
	var cfg := RoadTraffic.config().duplicate(true)
	for k: String in change:
		cfg[k].merge(change[k], true)
	var f := TrafficFlow.new()
	f.setup(cfg, 7, 14.0)
	return f


func _run(f: TrafficFlow, seconds: float) -> void:
	for i in int(seconds * 60.0):
		f.step(1.0 / 60.0)


func test_eight_models_have_the_car_metas() -> void:
	for kind: String in KINDS:
		var m := VehicleModels.instance(kind, Color.RED)
		var tris := 0
		for ch in m.find_children("*", "MeshInstance3D", true, false):
			var mi := ch as MeshInstance3D
			if mi.visible:
				tris += (mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
		assert_between(tris, 450, 900, kind)
		assert_eq((m.get_meta("blinkers") as Array).size(), 2, kind)
		assert_true(m.get_meta("tail_mat") is StandardMaterial3D, kind)
		assert_between(float(m.get_meta("length")), 3.5, 10.0, kind)
		autofree(m)


func test_both_ways_keep_right() -> void:
	var f := _flow()
	var p := _straight()
	var a := f.add(p, "sedan", 2.3)
	var b := f.add(p, "sedan", 2.3)
	f.place(a, 100.0, 1.0)
	f.place(b, 700.0, -1.0)
	_run(f, 4.0)
	assert_almost_eq(a.pos.x, 3.6, 0.01, "north: right of travel is +x")
	assert_almost_eq(b.pos.x, -3.6, 0.01, "south: right of travel is -x")
	assert_almost_eq(a.speed, 12.5, 0.01)
	assert_lt(b.s, 700.0 - 45.0)


func test_stops_for_a_blocked_road() -> void:
	var f := _flow()
	var a := f.add(_straight(), "sedan", 2.3)
	f.place(a, 100.0, 1.0)
	f.add_other(Vector2(0, -160), Vector2.ZERO, 7.0, 0.8)
	_run(f, 12.0)
	assert_almost_eq(a.speed, 0.0, 0.05)
	assert_between(160.0 - a.s - a.half_l - 0.8, 0.0, 5.0)


func test_overtakes_a_slower_one() -> void:
	var f := _flow({"overtake": {"chance": 1.0, "every_s": 0.5}})
	var p := _straight()
	var slow := f.add(p, "truck", 3.4)
	var fast := f.add(p, "sedan", 2.3)
	f.place(slow, 120.0, 1.0)
	f.place(fast, 108.0, 1.0)
	var signalled := false
	var across := false
	for i in 60 * 14:
		f.step(1.0 / 60.0)
		signalled = signalled or fast.signal_side < 0
		across = across or fast.lat < -3.0
	assert_true(signalled and across, "indicator, then the other lane")
	assert_gt(fast.s, slow.s + 4.0)
	assert_almost_eq(fast.lat, 3.6, 0.1, "back in its lane")


func test_no_overtake_into_oncoming_traffic() -> void:
	var f := _flow({"overtake": {"chance": 1.0, "every_s": 0.5}})
	var p := _straight()
	var slow := f.add(p, "truck", 3.4)
	var fast := f.add(p, "sedan", 2.3)
	var coming := f.add(p, "sedan", 2.3)
	f.place(slow, 120.0, 1.0)
	f.place(fast, 108.0, 1.0)
	f.place(coming, 170.0, -1.0)
	_run(f, 1.5)
	assert_gt(fast.lat, 3.0)


func test_brake_check_and_pull_over() -> void:
	var f := _flow({"brake_check": {"chance": 1.0}, "pull_over": {"chance": 1.0}})
	var a := f.add(_straight(), "sedan", 2.3)
	f.place(a, 100.0, 1.0)
	var lit := 0
	var was := false
	var slowest := 99.0
	for i in 60 * 6:
		f.player_pos = a.pos - a.fwd * 9.0
		f.player_vel = a.fwd * 12.0
		f.step(1.0 / 60.0)
		lit += int(a.brake and not was)
		was = a.brake
		slowest = minf(slowest, a.speed)
	assert_gte(lit, 3, "two flashes, then the brakes")
	assert_lt(slowest, 8.0)

	f.player_pos = Vector2(INF, INF)
	f.place(a, 100.0, 1.0)
	for i in 60 * 5:
		f.clear_others()
		f.add_siren(a.pos - a.fwd * 20.0)
		f.step(1.0 / 60.0)
	assert_gt(a.lat, 5.0, "at the kerb")
	assert_almost_eq(a.speed, 3.0, 0.1)


func test_rivals_move_over_for_oncoming_traffic() -> void:
	var field := AiField.new()
	field.setup(2, 1000.0, false)
	field.s[0] = 100.0
	field.lat[0] = -1.0
	field.speed[0] = 30.0
	field.s[1] = 150.0
	field.lat[1] = -3.6
	field.speed[1] = -12.5
	var craft := AiRacecraft.new()
	craft.configure(Config.ai.racecraft)
	var want := craft.plan(field, 0, -2.0, 0.0, 5.5, 1.0 / 60.0)
	assert_gt(want, -0.9)
	assert_eq(craft.speed_cap, INF, "no need to brake with room beside it")


func test_solid() -> void:
	var t := RoadTraffic.new()
	add_child_autofree(t)
	t.flow = _flow()
	t._cfg = t.flow.cfg
	var c := t.flow.add(_straight(), "sedan", 2.3)
	t.flow.place(c, 100.0, 1.0)
	var sim := VehicleSim.new()
	sim.model.pos = c.pos - c.fwd * 3.8
	sim.model.vel = c.fwd * 30.0
	sim.health = CarHealth.new()
	assert_true(t.touch(sim))
	assert_lt(sim.model.vel.length(), 25.0)
	assert_lt(sim.health.health, 100.0)


func test_fast_oncoming_traffic_does_not_overlap_deeply() -> void:
	for kmh: float in [150.0, 190.0]:
		var t := RoadTraffic.new()
		add_child_autofree(t)
		t.flow = _flow()
		t._cfg = t.flow.cfg
		var c := t.flow.add(_straight(), "sedan", 2.3)
		t.flow.place(c, 200.0, -1.0)
		var sim := VehicleSim.new()
		sim.model.pos = Vector2(-3.6, -185.0)
		sim.model.heading = 0.0
		sim.model.vel = Vector2(0.0, -(kmh / 3.6))
		sim.health = CarHealth.new()
		var dt := 1.0 / 60.0
		var max_overlap := 0.0
		for tick in 60:
			sim.model.pos += sim.model.vel * dt
			t.flow.step(dt)
			t.touch(sim)
			var d := sim.model.pos - c.pos
			var over_long := c.half_l + 2.1 - absf(d.dot(c.fwd))
			var over_side := c.half_w + 0.9 - absf(d.dot(c.right))
			if over_long > 0.0 and over_side > 0.0:
				max_overlap = maxf(max_overlap, minf(over_long, over_side))
		assert_lte(max_overlap, 0.3, "%.0f km/h oncoming overlap %.2f m" % [kmh, max_overlap])


func test_loose_traffic_slides_spins_hops_and_recovers() -> void:
	var t := RoadTraffic.new()
	add_child_autofree(t)
	t.flow = _flow()
	t._cfg = t.flow.cfg
	var c := t.flow.add(_straight(), "sedan", 2.3)
	t.flow.place(c, 100.0, 1.0)
	var sim := VehicleSim.new()
	sim.model.pos = c.pos - c.fwd * 3.8
	sim.model.heading = 0.0
	sim.model.vel = c.fwd * (110.0 / 3.6)
	sim.health = CarHealth.new()
	assert_true(t.touch(sim))
	assert_eq(c.state, TrafficFlow.LOOSE)
	assert_gte(sim.model.speed(), (110.0 / 3.6) * 0.64, "player loses at most 35%")
	var max_hop := 0.0
	var dt := 1.0 / 60.0
	for tick in 60 * 5:
		t.flow.step(dt)
		max_hop = maxf(max_hop, c.hop_y)
	assert_lte(max_hop, 0.301, "hop capped at 0.3 m")
	assert_true(c.hazard, "hazard lights on after stopping")
	assert_eq(c.speed, 0.0)
	# Touching a loose car again MUST still preserve its weight (slows player, counts bump, deals damage).
	var hp_before := sim.health.health
	var bumps_before := sim.car_bumps
	sim.traffic_cd = 0.0
	c.hit_cd = 0.0
	sim.model.pos = c.pos - c.fwd * 3.8
	sim.model.vel = c.fwd * 20.0
	var spd_before := sim.model.speed()
	assert_true(t.touch(sim), "repeated hit on loose traffic still registers")
	assert_lt(sim.model.speed(), spd_before * 0.85, "loose traffic keeps its weight on second hit")
	assert_lt(sim.health.health, hp_before, "repeated hit deals damage")
	assert_eq(sim.car_bumps, bumps_before + 1, "repeated hit counts bump")
	# Recover after 8 s resting and >= 40 m from player.
	t.flow.player_pos = c.pos + Vector2(0, 80.0)
	for tick in 60 * 10:
		t.flow.step(dt)
	assert_eq(c.state, TrafficFlow.DRIVE, "returns to its path")
	assert_false(c.hazard)


func test_solid_vehicle_rocks_brakes_and_slides_player_off() -> void:
	var t := RoadTraffic.new()
	add_child_autofree(t)
	t.flow = _flow()
	t._cfg = t.flow.cfg
	var truck := t.flow.add(_straight(), "truck", 3.4)
	t.flow.place(truck, 100.0, 1.0)
	assert_true(truck.solid)
	var sim := VehicleSim.new()
	sim.model.pos = truck.pos - truck.fwd * 5.0 + truck.right * 0.2
	sim.model.heading = 0.0
	sim.model.vel = truck.fwd * (110.0 / 3.6)
	sim.health = CarHealth.new()
	assert_true(t.touch(sim))
	assert_ne(truck.state, TrafficFlow.LOOSE, "solid truck stays on its rail")
	assert_almost_eq(truck.stun, 1.5, 0.01, "brakes for 1.5 s")
	assert_gt(truck.rock_t, 0.0, "rocks on hit")
	assert_gt(sim._shove.length(), 4.0, "player slides off the nearer side")
	assert_lt(sim.model.speed(), 12.0, "closing speed removed against solid vehicle")


func test_ai_field_gets_loose_car_real_position() -> void:
	var flow := _flow()
	var p := _straight()
	var c := flow.add(p, "sedan", 2.3)
	flow.place(c, 100.0, 1.0)
	flow.knock_loose(c, Vector2(6.0, -5.0), 15.0, 1.0)
	flow.step(0.5)
	var field := AiField.new()
	field.setup(1, p.length, false)
	var idx := p.nearest_index(c.pos, -1)
	field.set_car(0, p, c.pos, idx, c.vel.dot(p.tangents[idx]))
	assert_almost_eq(field.s[0], c.s, 2.0, "real s updated")
	assert_almost_eq(field.lat[0], (c.pos - p.points[idx]).dot(p.right_of(idx)), 0.01)


func test_forklift_tip_pose_and_load_meta() -> void:
	var hit_v := Vector2(0.0, -(110.0 / 3.6))
	var p0 := SetHazards.tip_pose(0.0, hit_v, 1.0)
	var p_same := SetHazards.tip_pose(0.6, hit_v, 1.0)
	assert_eq(p_same, SetHazards.tip_pose(0.6, hit_v, 1.0), "tip_pose is pure")
	assert_almost_eq(float(p0.roll), 0.0, 0.001)
	var p_roll := SetHazards.tip_pose(0.45, hit_v, 1.0)
	assert_almost_eq(absf(float(p_roll.roll)), deg_to_rad(90.0), 0.01, "90 deg by 0.45 s")
	assert_almost_eq(float(p_roll.lift), 0.7, 0.01, "lifts 0.7 m onto its side")
	var peak_hop := 0.0
	for k in 40:
		peak_hop = maxf(peak_hop, float(SetHazards.tip_pose(k * 0.02, hit_v, 1.0).hop))
	assert_between(peak_hop, 0.30, 0.40, "hop about 0.35 m")
	var p_rest := SetHazards.tip_pose(4.0, hit_v, 1.0)
	assert_between((p_rest.offset as Vector2).length(), 19.0, 23.0, "travels ~21 m at 110 km/h")
	assert_almost_eq(absf(float(p_rest.yaw)), deg_to_rad(205.0), 0.02, "yaw spin ~205 deg")
	assert_almost_eq(float(p_rest.lift), 0.7, 0.01)
	var p_fast := SetHazards.tip_pose(4.0, hit_v * 1.4, 1.0)
	assert_gt((p_fast.offset as Vector2).length(), (p_rest.offset as Vector2).length(), "faster hit travels further")
	var m := VehicleModels.instance("forklift", Color("#F2B300"))
	assert_true(m.has_meta("load"), "forklift has pallet and crates load")
	autofree(m)
