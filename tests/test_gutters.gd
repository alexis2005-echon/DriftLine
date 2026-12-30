extends GutTest
## ENV-18 gutters: where they are, what stays clear of them.


## The finder over one route, as the map builds it.
func _route(map_id: String, route: Dictionary) -> Array[Dictionary]:
	var def := MapPack.definition(map_id)
	var m := MapPack.mpp(def)
	var path := PathSamples.new()
	path.build((route.points_px as Array).map(func(q: Array) -> Array: return [float(q[0]) * m, float(q[1]) * m]), 2.0, bool(route.closed))
	var hw := float(Config.track_data("%s:%s" % [map_id, route.id]).get("road_width", 14.0)) * 0.5
	var bridges := [] if DeckMap.load_map(def) != null else BridgeSpan.load_map(map_id)
	return GutterFinder.find(path, hw, RoadSurface.load_map(def, hw), func(p: Vector2) -> bool:
		return bridges.any(func(br: BridgeSpan) -> bool: return br.in_deck(p) or br.at_railing(p)))


func test_the_finder_counts_the_expected_gutters() -> void:
	var expected: Dictionary = JsonData.load_file("res://docs/DRIFTLINE_Smackables_Data.json").gutters.expected_per_route
	for map_id: String in expected:
		for route: Dictionary in MapPack.definition(map_id).routes:
			var found := _route(map_id, route)
			var metres := 0.0
			for g in found:
				metres += g.len
			var want: Dictionary = expected[map_id].get(route.id, {})
			gut.p("%s:%s found %d / %d, %d m / %d m" % [map_id, route.id, found.size(), want.get("gutters", -1), int(metres), want.get("metres", -1)])
			assert_almost_eq(float(found.size()), float(want.get("gutters", -99)), 1.0, "%s:%s" % [map_id, route.id])


## On one map with kerbs and one with a rail: the gutters are in the road, and nothing that can be hit is in one.
func test_nothing_that_can_be_hit_stands_in_a_gutter() -> void:
	for spec in ["city:downtown_loop", "mountain_pass:summit_run"]:
		var t := Track.new()
		add_child_autofree(t)
		await t.load_from(Config.track_data(spec), true)
		assert_gt(t.gutters.gutters.size(), 5, spec)
		var hit: Array = []
		for g: Dictionary in t.gutters.gutters:
			for p: Vector2 in g.pts:
				var id := t.smacks.contact(p, 1.2, t.height_at(p))
				if id != SmackIndex.NONE:
					hit.append("%s at %s" % [t.smacks.name_of(id), p])
		assert_eq(hit, [], spec)


# --- driving (GDM-40) --------------------------------------------------------------------------------------------------

const DT := 1.0 / 60.0

var _city: Track


func _downtown() -> Track:
	if _city == null:
		_city = Track.new()
		add_child(_city)
		await _city.load_from(Config.track_data("city:downtown_loop"), false, true)
	return _city


func after_all() -> void:
	if _city != null:
		_city.free()


## The widest bend of the map that has a long gutter.
func _bend(t: Track) -> int:
	var best := -1
	for id in t.gutters.gutters.size():
		var g: Dictionary = t.gutters.gutters[id]
		if g.len >= 24.0 and (best < 0 or g.tight < t.gutters.gutters[best].tight):
			best = id
	return best


## A car at the start of gutter `id`, its inside wheels on the channel, turned `off_deg` across it.
func _car(t: Track, id: int, speed: float, off_deg: float = 0.0) -> VehicleSim:
	var sim := VehicleSim.new()
	sim.configure(Config.car(1), Config.physics, Config.surfaces)
	sim.attach(t)
	sim.smacks = null
	var g: Dictionary = t.gutters.gutters[id]
	var way: Vector2 = (g.pts[2] - g.pts[1]).normalized()
	var at: Vector2 = g.pts[1] - (g.out[1] as Vector2) * float(GutterFinder.config().enter.wheel_half_m)
	var turned := way.rotated(deg_to_rad(off_deg) * signf((g.out[1] as Vector2).dot(Vector2(-way.y, way.x))))
	sim.place(at, atan2(turned.x, -turned.y))
	sim.model.vel = turned * speed
	return sim


## What the car takes the tightest part of gutter `id` at on the road: a car in a bend is at this limit.
func _road_speed(t: Track, id: int) -> float:
	var sim := _car(t, id, 10.0)
	sim.update_roads()
	var m := sim.model
	var hold := m.grip_lateral * float(sim.surface.get("mu", 1.0)) * m.grip_mult * m.steer_strength * m.handling
	return minf(sqrt(hold / float(t.gutters.gutters[id].tight)), m.top_speed * 0.9)


func _run(sim: VehicleSim, ticks: int, steer: float = 0.0, handbrake: bool = false) -> float:
	var top := 0.0
	for i in ticks:
		sim.update_roads()
		sim._step(steer, handbrake, 1.0, 0.0, false, DT)
		top = maxf(top, sim.model.speed())
		if sim.gutter.active < 0:
			break
	return top


func test_a_car_in_a_gutter_reaches_115_percent_of_its_entry_speed() -> void:
	var t := await _downtown()
	var id := _bend(t)
	var v0 := _road_speed(t, id)
	var player := _car(t, id, v0)
	_run(player, 1)
	assert_eq(player.gutter.active, id, "in")
	assert_eq(player.gutter.event, "enter")
	var top := _run(player, 45)
	assert_almost_eq(top, v0 * 1.15, 0.3, "15% faster than on the road, within half a second")
	var rival := _car(t, id, v0)
	assert_almost_eq(_run(rival, 46), top, 0.001, "the same for every car")


func test_the_handbrake_steering_away_and_a_steep_way_in() -> void:
	var t := await _downtown()
	var id := _bend(t)
	var sim := _car(t, id, 15.0)
	_run(sim, 2)
	_run(sim, 1, 0.0, true)
	assert_eq(sim.gutter.active, -1, "the handbrake takes it out")
	sim = _car(t, id, 15.0)
	_run(sim, 2)
	_run(sim, 1, -sim.gutter.side)
	assert_eq(sim.gutter.active, -1, "steering away takes it out")
	sim = _car(t, id, 15.0, 25.0)
	_run(sim, 1)
	assert_eq([sim.gutter.active, sim.gutter.event], [-1, "miss"])
	assert_almost_eq(sim.model.speed(), 15.0 * 0.97, 0.3, "it costs 3%")
	assert_eq(sim.wall_hits, 0, "and nothing else")


func test_never_over_115_percent_of_top_speed_and_too_fast_throws_the_car_out() -> void:
	var t := await _downtown()
	var id := _bend(t)
	var sim := _car(t, id, 15.0)
	sim.model.vel = sim.model.vel.normalized() * sim.model.top_speed * 1.1
	sim.model.grip_lateral = 500.0   # grip is not the question here
	assert_lte(_run(sim, 60), sim.model.top_speed * 1.15 + 0.001)
	sim = _car(t, id, 15.0)
	sim.model.vel = sim.model.vel.normalized() * 60.0
	_run(sim, 3)
	assert_eq(sim.gutter.active, -1, "thrown out")


func test_one_boost_per_gutter_and_none_in_the_tutorial() -> void:
	var t := await _downtown()
	var id := _bend(t)
	var v0 := _road_speed(t, id)
	var sim := _car(t, id, v0)
	_run(sim, 2)
	_run(sim, 1, 0.0, true)
	var g: Dictionary = t.gutters.gutters[id]
	sim.model.pos = g.pts[1] - (g.out[1] as Vector2) * 0.85
	sim.model.heading = atan2((g.pts[2] - g.pts[1]).x, -(g.pts[2] - g.pts[1]).y)
	sim.model.vel = (g.pts[2] - g.pts[1]).normalized() * v0
	var top := _run(sim, 40)
	assert_lt(top, v0 * 1.05, "it may ride again, without the speed")
	t.gutters_on = false
	sim = _car(t, id, 15.0)
	_run(sim, 1)
	assert_eq(sim.gutter.active, -1)
	t.gutters_on = true


## A rival that goes for every gutter rides most of them and keeps going.
func test_a_rival_takes_gutters_and_does_not_get_stuck() -> void:
	for spec in ["city:downtown_loop", "maple_switchbacks:leaf_fall"]:
		var t := Track.new()
		add_child_autofree(t)
		await t.load_from(Config.track_data(spec), false, true)
		var sim := VehicleSim.new()
		sim.configure(Config.car(1), Config.physics, Config.surfaces)
		sim.attach(t)
		sim.auto_respawn = true
		var ai := AIDriver.new()
		ai.configure(Config.ai, "S", 5, sim.model.top_speed)
		ai.race_on(t.road_width)
		ai.gutter_share = 1.0
		ai.set("_gutter_keep", 0.0)   # goes for every gutter: the "only when it pays" skip (SYS-03 3a) is off here
		ai.mistake_per_s = 0.0
		var slot: Dictionary = t.grid_pose(0)
		sim.place(slot.pos, slot.heading)
		ai.set_route(t.routes[0], slot.pos)
		var rides := 0
		var thrown := 0
		var missed := 0
		var far := 0.0
		var was := -1
		var last := 0.0
		for i in 60 * 90:
			sim.drive_ai(ai, 0.0, DT)
			if sim.gutter.active >= 0 and was < 0:
				rides += 1
			was = sim.gutter.active
			thrown += int(sim.gutter.event == "thrown")
			missed += int(sim.gutter.event == "miss")
			sim.gutter.event = ""
			var s := t.main.s_of(sim.main_idx)
			var step := wrapf(s - last, -t.main.length * 0.5, t.main.length * 0.5)
			last = s
			far += clampf(step, -5.0, 5.0)
		gut.p("%s rode %d, thrown %d, missed %d, %d m, %d respawns, %d wall hits" % [spec, rides, thrown, missed, int(far), sim.respawns, sim.wall_hits])
		assert_gt(rides, 4, spec)
		assert_gt(far, 1200.0, spec)
		assert_lte(sim.respawns, 1, spec)


## A wall whose normal pointed back into it held a car on one spot for good (Bridge Run, the corner near 205 m).
func test_a_car_in_the_wall_corner_gets_out() -> void:
	var t := Track.new()
	add_child_autofree(t)
	await t.load_from(TrackGen.track_data("city:bridge_run"), false, true)
	var sim := VehicleSim.new()
	sim.configure(Config.car(60), Config.physics, Config.surfaces)
	sim.attach(t)
	sim.place(Vector2(444.99, 338.91), deg_to_rad(94.0))
	sim.model.vel = Vector2(34.0, 5.0)
	var from := sim.model.pos
	for i in 30:
		sim.drive_player(0.0, false, false, 1.0 / 60.0)
	assert_gt(sim.model.pos.distance_to(from), 3.0, "the car left the spot")


func test_each_entry_has_four_chevrons_at_the_edge_that_do_not_overlap() -> void:
	var t := await _downtown()
	var m: Dictionary = GutterFinder.config().marks
	var all := GutterMesh.marks(t)
	assert_gt(all.size(), 0)
	var last := {}
	for mark: Dictionary in all:
		var c := GutterMesh.chevron(mark.k)
		assert_almost_eq(c.half * 2.0, float(m.widths_m[mark.k]), 0.001)
		assert_lt(c.len + 2.0 * float(m.halo_m), float(m.over_m) / int(m.count), "quads do not overlap")
		if mark.k > 0 and not last.is_empty():
			assert_almost_eq(fposmod(mark.s - float(last.s), mark.path.length), 3.75, 0.001)
		last = mark
	t.surface._t = t   # no meshes were built here
	var out: Dictionary = GutterMesh.quads(t.surface, t, float(t.surface.data.chunk_m), t.surface.data.chunks, func(_x: float, _z: float) -> Color: return Color.GRAY)
	var outer := {}   # role -> UV.y at the quad's outer side
	for list: Array in out.values():
		for q: Array in list:
			if not q[5] is Array:
				continue
			var uv: Vector2 = q[5][1]
			outer[int(uv.x)] = uv.y
	assert_eq(outer.size(), 4, "roles 7 to 10")
	for role: int in outer:
		var c := GutterMesh.chevron(role - 7)
		assert_almost_eq(float(outer[role]), c.half + float(m.edge_gap_m), 0.001, "the quad stops at the edge, edge_gap_m past the chevron")
