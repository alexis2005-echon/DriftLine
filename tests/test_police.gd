extends GutTest
## GDM-31 police in races, GDM-32 the tools of Police Pursuit, GDM-33 traffic and chopper.


func _path(spec: String) -> PathSamples:
	var data := TrackGen.track_data(spec)
	var p := PathSamples.new()
	p.build(data.control_points, 2.0, data.closed)
	return p


func test_heat_rises_by_time_contact_and_the_last_lap() -> void:
	assert_eq(PoliceRules.next_heat(0, 19.0, 0.0, true, false), 0)
	assert_eq(PoliceRules.next_heat(0, 20.0, 0.0, false, false), 1)
	assert_eq(PoliceRules.next_heat(1, 30.0, 20.0, false, false), 1)
	assert_eq(PoliceRules.next_heat(1, 30.0, 20.0, true, false), 2, "touching a police car")
	assert_eq(PoliceRules.next_heat(1, 60.0, 20.0, false, false), 2)
	assert_eq(PoliceRules.next_heat(2, 70.0, 60.0, false, true), 3, "the last lap")
	assert_eq(PoliceRules.next_heat(2, 500.0, 60.0, false, true, 2), 2, "a story race may stop at 2")


func test_every_block_and_strip_leaves_a_way_through() -> void:
	for side: int in [1, -1]:
		var half := 7.0
		var b := PoliceRules.blocked(side, half)
		assert_almost_eq(2.0 * half - (b.y - b.x), 5.0, 0.001, "5 m stay free")
		var gap := PoliceRules.gap_lat(side, half)
		assert_true(gap < b.x or gap > b.y)
		assert_eq(signf(gap), float(side))


func test_the_places_for_them_are_open_and_away_from_start_and_finish() -> void:
	var c: Dictionary = PoliceRules.config().spot
	for spec: String in ["suburban:hilltop_loop", "city:bridge_run", "coastal:coastal_run", "midnight_bayline:midnight_run", "mountain_pass:ridge_loop", "maple_switchbacks:leaf_fall"]:
		var path := _path(spec)
		var spots := PoliceRules.spots(path)
		assert_gt(spots.size(), 0, spec)
		for s in spots:
			assert_between(s, float(c.start_m), path.length - float(c.finish_m), spec)
			assert_lt(absf(path.kappas[path.index_at_s(s)]), 1.0 / float(c.min_radius_m) + 0.0001, spec)


func test_the_police_are_rolled_once_per_route_and_only_on_their_maps() -> void:
	var p := Profile.new_game(1)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var yes := 0
	for i in 400:
		p.police.clear()
		var first := PoliceRules.for_route(p, "city:bridge_run", false, rng)
		assert_eq(PoliceRules.for_route(p, "city:bridge_run", false, rng), first)
		yes += int(first)
	assert_between(yes, 50, 110)
	assert_false(PoliceRules.for_route(p, "dirt_rally:dirt_rally_loop", true, rng))
	assert_false(p.police.has("dirt_rally:dirt_rally_loop"))


func test_story_races_say_how_far_the_police_go() -> void:
	var n := 0
	for ch in Campaign.config().chapters:
		for e in ch.events:
			if e is Dictionary and e.has("police"):
				n += 1
				assert_false(bool(e.get("king", false)), str(e.id))
				assert_true(str(e.route).get_slice(":", 0) in PoliceRules.config().maps, str(e.id))
	assert_gt(n, 0)


func test_hits_take_a_suspects_health_and_only_a_slam_ends_it() -> void:
	var p: Dictionary = PoliceRules.config().pursuit
	var h := CarHealth.new(100.0)
	h.table = {"wall": float(p.crash), "traffic": float(p.crash)}
	h.floor_at = float(p.floor)
	h.take("wall", 30.0)
	h.take("bump", 20.0)
	h.take("spikes")
	assert_eq(h.health, 95.0, "a wall costs 5; bumps and the strip's own cut are not counted")
	h.damage(float(p.block), float(p.floor))
	h.damage(float(p.spikes), float(p.floor))
	assert_eq(h.health, 30.0)
	h.damage(float(p.block), float(p.floor))
	assert_eq(h.health, 5.0, "tools stop at 5")
	h.take("wall", 30.0)
	assert_eq(h.health, 5.0)
	h.damage(float(p.slam))
	assert_true(h.out(), "the last hit is the player's slam")


func test_the_tool_buttons_are_a_row_over_the_steering_and_only_in_a_pursuit() -> void:
	var l := ControlLayout.new()
	for mirrored: bool in [false, true]:
		l.fit(Vector2(2340, 1080), Vector4.ZERO, Config.feedback.controls, mirrored)
		l.tools_shown = false
		assert_eq(l.button_at(l.tools[1].get_center()), ControlLayout.NONE)
		l.tools_shown = true
		for i in 3:
			assert_eq(l.button_at(l.tools[i].get_center()), ControlLayout.SPIKES + i)
			assert_eq(l.tools[i].get_center().x > 1170.0, mirrored)
			assert_lt(l.tools[i].end.y, l.left.position.y)
			assert_false(l.tools[i].intersects(l.handbrake) or l.tools[i].intersects(l.brake))


func test_a_recording_knows_when_the_chopper_was_there() -> void:
	var r := RaceRecording.new()
	r.setup(1, 20.0, 1.0)
	assert_false(r.has_air())
	for t: float in [10.0, 10.05, 10.1, 30.0, 30.05]:
		r.add_air(t, Vector3(t, 5, 0), Vector3.ZERO, 0.5)
	assert_true(r.has_air())
	assert_eq(r.air_at(5.0), [])
	assert_eq(r.air_at(20.0), [], "it had left in between")
	assert_almost_eq((r.air_at(10.025)[0] as Vector3).x, 10.025, 0.01)
	assert_eq(r.air_at(31.0), [])


func test_strips_and_blocks_do_what_they_say() -> void:
	var track := Track.new()
	add_child_autofree(track)
	track.load_from(TrackGen.track_data("suburban:hilltop_loop"), false, true)
	var sim := VehicleSim.new()
	sim.configure(Config.car(1), Config.physics, Config.surfaces)
	sim.attach(track)
	for kind: String in [RoadHazard.SPIKES, RoadHazard.BLOCK]:
		var h := RoadHazard.new()
		add_child_autofree(h)
		h.setup(track, track.main, kind, 200.0, 1)
		var i := track.main.index_at_s(200.0)
		sim.model.vel = track.main.tangents[i] * 20.0
		sim.model.pos = track.main.points[i] + track.main.right_of(i) * h.gap_lat()
		assert_eq(h.touch(sim), "", "the free side of the %s" % kind)
		if kind == RoadHazard.SPIKES:
			sim.health = CarHealth.new(100.0)
			sim.model.pos = track.main.points[i] - track.main.right_of(i) * 2.0
			assert_eq(h.touch(sim), "flat")
			assert_almost_eq(sim.immobilize_t, 2.0, 0.01, "2 s tire immobilization")
			assert_eq(sim.immobilize_kind, "spikes")
			assert_almost_eq(sim.health.health, 70.0, 0.01, "30% max health damage")
			assert_eq(h.touch(sim), "", "once per car")
		else:
			sim.model.pos = track.main.points[i] + track.main.right_of(i) * 1.1 - track.main.tangents[i] * 3.0
			assert_eq(h.touch(sim), "barrier")
			assert_almost_eq(sim.model.speed(), 16.0, 0.1, "20 % slower")
			assert_eq(sim.wall_hits, 1)
			assert_true(h.broken)
