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
