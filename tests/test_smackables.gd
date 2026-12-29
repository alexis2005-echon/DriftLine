extends GutTest
## Smackables (GDM-40): what each kind of roadside thing costs a car that hits it.

const DT := 1.0 / 60.0


## A track with nothing but a wall beyond x = 3.
class WallTrack extends Track:
	func wall_at(p: Vector2, _road_lat: float, _edge_ok: bool = true) -> bool:
		return p.x > 3.0


var _track: Track


func before_each() -> void:
	_track = autofree(Track.new())


## A car at the origin driving north (-y) at `kmh`, with the things of `index` around it.
func _sim(index: SmackIndex, kmh: float, track: Track = _track) -> VehicleSim:
	var sim := VehicleSim.new()
	sim.configure(Config.car(1), Config.physics, Config.surfaces)
	sim.track = track
	sim.smacks = index
	sim.health = CarHealth.new()
	sim.model.reset(Vector2.ZERO, 0.0)
	sim.model.vel = Vector2(0.0, -kmh / 3.6)
	sim.scorer.pending = 100.0
	sim.scorer.combo = 3
	return sim


## Things of `kit` just ahead of the car's nose (1 m box).
func _ahead(index: SmackIndex, kit: String, n: int = 1, y_at: float = -2.4) -> void:
	for i in n:
		index.add_kit(kit, Vector2((i - n * 0.5) * 0.01, y_at), 0.0, 0.0, 1.0, AABB(Vector3(-0.5, 0, -0.5), Vector3.ONE))


func test_soft_takes_a_little_speed_and_nothing_else() -> void:
	var index := SmackIndex.new()
	_ahead(index, "hedge")
	var sim := _sim(index, 72.0)
	sim._smack_pass(DT)
	assert_almost_eq(sim.model.speed(), 20.0 * 0.97, 0.001)
	assert_eq([sim.health.health, sim.scorer.pending, sim.wall_hits, sim.scorer.banked], [100.0, 100.0, 0, 0.0])
	assert_true(index.is_down(0))


func test_light_pays_points_for_the_first_forty() -> void:
	var index := SmackIndex.new()
	_ahead(index, "bin", 45)
	var sim := _sim(index, 72.0)
	sim._smack_pass(DT)   # a car takes up to four things per end and tick
	for i in 20:
		sim._smack_pass(DT)
	assert_eq(sim.smack_hits, 45)
	assert_eq(sim.smack_points, 40)
	assert_eq(sim.scorer.banked, 1000.0)
	assert_eq([sim.scorer.pending, sim.wall_hits], [100.0, 0])


func test_soft_and_light_take_at_most_12_percent_in_one_second() -> void:
	var index := SmackIndex.new()
	_ahead(index, "bin", 4)
	var sim := _sim(index, 72.0)
	sim._smack_pass(DT)
	assert_almost_eq(sim.model.speed(), 20.0 * 0.95 * 0.95 * 0.98, 0.001)
	_ahead(index, "bin")
	sim._smack_pass(1.1)
	assert_almost_eq(sim.model.speed(), 20.0 * 0.95 * 0.95 * 0.98 * 0.95, 0.001, "a second later it costs again")


func test_a_beach_ball_takes_no_speed() -> void:
	var index := SmackIndex.new()
	_ahead(index, "beach_ball")
	var sim := _sim(index, 72.0)
	sim._smack_pass(DT)
	assert_almost_eq(sim.model.speed(), 20.0, 0.001)
	assert_true(index.is_down(0))


func test_heavy_breaks_above_50_and_ends_the_clean_race() -> void:
	var index := SmackIndex.new()
	_ahead(index, "street_lamp")
	var sim := _sim(index, 100.0)
	sim._smack_pass(DT)
	assert_almost_eq(sim.model.speed(), 100.0 / 3.6 * 0.82, 0.001)
	assert_eq([sim.health.health, sim.scorer.pending, sim.wall_hits], [96.0, 0.0, 1])
	assert_true(index.is_down(0))


func test_heavy_below_50_is_a_wall() -> void:
	var index := SmackIndex.new()
	_ahead(index, "street_lamp")
	var sim := _sim(index, 40.0)
	sim._smack_pass(DT)
	assert_false(index.is_down(0))
	assert_lt(sim.health.health, 100.0)
	assert_eq(sim.wall_hits, 1)
	assert_gt(sim.model.vel.y, 0.0, "bounces back")
	assert_eq(index.contact(Vector2(0, -1.2) + sim.model.pos, 1.0, 0.0), SmackIndex.NONE, "pushed free")


func test_solid_hits_like_a_wall_and_stays() -> void:
	var index := SmackIndex.new()
	_ahead(index, "boulder")
	var sim := _sim(index, 90.0)
	sim._smack_pass(DT)
	assert_almost_eq(sim.model.speed(), 25.0 * 0.85, 0.01)
	assert_false(index.is_down(0))
	assert_eq([sim.scorer.pending, sim.wall_hits], [0.0, 1])


func test_a_suspect_loses_5_on_a_heavy_or_solid_hit() -> void:
	for kit: String in ["hydrant", "boulder"]:
		var index := SmackIndex.new()
		_ahead(index, kit)
		var sim := _sim(index, 90.0)
		sim.health = CarHealth.new(60.0)
		sim.health.table = {"wall": 5.0, "traffic": 5.0}
		sim.health.floor_at = 5.0
		sim._smack_pass(DT)
		assert_eq(sim.health.health, 55.0, kit)


func test_no_car_is_pinned_between_a_thing_and_a_wall() -> void:
	var wall: Track = autofree(WallTrack.new())
	var road := PathSamples.new()
	road.build([[0.0, 50.0], [0.0, -50.0]], 2.0, false)
	wall.roads = [road]
	var index := SmackIndex.new()
	index.add_kit("boulder", Vector2(1.0, -1.2), 0.0, 0.0, 1.0, AABB(Vector3(-1, 0, -1), Vector3(2, 1, 2)))
	var sim := _sim(index, 30.0, wall)
	sim.model.pos = Vector2(2.6, -0.5)
	for i in 120:
		sim.model.pos += sim.model.vel * DT
		if sim.model.pos.x > 3.0:   # what the wall itself does
			sim.model.pos.x = 3.0
			sim.model.vel.x = minf(sim.model.vel.x, 0.0)
		sim._smack_pass(DT)
		assert_false(wall.wall_at(sim.model.pos, 0.0), "tick %d" % i)
		sim.model.vel = sim.model.vel.move_toward(Vector2(0, -8), 20.0 * DT)
	assert_lt(sim.model.pos.y, -6.0, "it drove on past the thing")


func test_height_and_reset() -> void:
	var index := SmackIndex.new()
	index.add_kit("bin", Vector2.ZERO, 8.0, 0.0, 1.0, AABB(Vector3(-0.5, 0, -0.5), Vector3.ONE))
	assert_eq(index.contact(Vector2.ZERO, 1.0, 0.0), SmackIndex.NONE, "a bin on the street under the deck")
	assert_eq(index.contact(Vector2.ZERO, 1.0, 8.0), 0)
	index.knock(0, Vector2.ZERO)
	assert_eq(index.contact(Vector2.ZERO, 1.0, 8.0), SmackIndex.NONE)
	index.reset()
	assert_eq(index.contact(Vector2.ZERO, 1.0, 8.0), 0)


func test_every_prop_kit_has_a_kind() -> void:
	var kinds: Dictionary = SmackIndex.config().kinds
	for kit: String in PropKits.ids():
		var listed: bool = SmackIndex.kind_of(kit) != SmackIndex.NONE or kit in kinds.none or kit in kinds.already_walls_leave_alone
		assert_true(listed, kit)


func _hittable_near_roads(t: Track, density: float) -> Array:
	var cfg := JsonData.load_file("res://data/props.json")
	var keep_m := float(SmackIndex.config().same_on_every_quality_within_m)
	var near := PropPlacer.new()
	near.setup(t, cfg)
	return PropPlacer.place(t, cfg, density).filter(func(e: Dictionary) -> bool:
		return SmackIndex.kind_of(str(e.kit)) != SmackIndex.NONE and near.near_road(e.pos, keep_m)
	).map(func(e: Dictionary) -> String: return "%s %.2f %.2f %.2f" % [e.kit, e.pos.x, e.pos.y, e.yaw])


func test_the_same_things_can_be_hit_on_low_and_high() -> void:
	for spec: String in ["suburban:hilltop_loop", "coastal:headland_loop"]:   # one open map, one with guardrails
		var t := Track.new()
		add_child_autofree(t)
		await t.load_from(Config.track_data(spec), false, true)
		var high := _hittable_near_roads(t, 1.0)
		assert_gt(high.size(), 20, spec)
		assert_eq(_hittable_near_roads(t, 0.4), high, spec)
		assert_lt(PropPlacer.place(t, JsonData.load_file("res://data/props.json"), 0.4).size(),
			PropPlacer.place(t, JsonData.load_file("res://data/props.json"), 1.0).size(), "Low still draws less")


func test_a_hit_thing_leaves_the_scenery_and_reset_puts_it_back() -> void:
	var t := Track.new()
	add_child_autofree(t)
	t.smacks = SmackIndex.new()
	var fx := SmackFx.new()
	fx.setup(t)
	t.add_child(fx)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = PropKits.mesh("bin")
	mm.instance_count = 20
	for i in 20:
		var id := t.smacks.add_kit("bin", Vector2(i * 3.0, 0), 0.0, 0.0, 1.0, mm.mesh.get_aabb())
		mm.set_instance_transform(i, Transform3D(Basis(), Vector3(i * 3.0, 0, 0)))
		t.smacks.draws(id, mm, i, StandardMaterial3D.new(), Transform3D(Basis(), Vector3(i * 3.0, 0, 0)))
	for i in 20:
		t.smacks.knock(i, Vector2(0, -20))
	assert_lte(fx.moving(), int(SmackIndex.config().hits.moving_max.high))
	for i in 400:
		fx._process(DT)
	assert_eq(fx.moving(), 0, "all at rest")
	var home := Transform3D(Basis(), Vector3(57, 0, 0))
	var lies := fx.shown(mm, 19, home)
	assert_gt(lies.origin.distance_to(home.origin), 1.0, "it lies where it landed")
	assert_almost_eq(lies.basis.get_scale().x, 1.0, 0.01, "and can be seen there")
	t.smacks.reset()
	assert_eq(fx.shown(mm, 19, home), home, "back in its place")


func test_the_shoulder_of_a_guardrail_map_is_between_the_road_and_the_rail() -> void:
	var cfg: Dictionary = SmackIndex.config().shoulder
	for map_id: String in cfg.maps:
		var t := Track.new()
		add_child_autofree(t)
		await t.load_from(Config.track_data("%s:%s" % [map_id, MapPack.definition(map_id).routes[0].id]), false, true)
		var pl := PropPlacer.new()
		pl.setup(t, JsonData.load_file("res://data/props.json"))
		pl.run_shoulder()
		var on_road := 0
		var past_rail := 0
		for e: Dictionary in pl.out:
			if e.kit == "stone_lantern":
				continue
			var d := pl.road_distance(e.pos, 30.0) - t.road_width * 0.5
			on_road += int(d < 0.6)
			past_rail += int(d > float(Config.physics.walls.guardrail_offset_m))
			assert_true(SmackIndex.kind_of(e.kit) in [SmackIndex.SOFT, SmackIndex.LIGHT], str(e.kit))
		assert_gt(pl.out.size(), 40, map_id)
		assert_eq([on_road, past_rail], [0, 0], map_id)


func test_gate_cones_and_arrow_boards_can_be_hit() -> void:
	var t := Track.new()
	add_child_autofree(t)
	await t.load_from(Config.track_data("closed_circuit:%s" % MapPack.definition("closed_circuit").routes[0].id), true)
	var found := {}
	for id in t.smacks.size():
		found[t.smacks.name_of(id)] = id
	for kit in ["cone", "chevron_board"]:
		assert_has(found, kit)
		if found.has(kit):
			assert_true(t.smacks.drawn.has(found[kit]), "%s is drawn, so it can move" % kit)


func test_a_replay_shows_things_falling_when_they_fell() -> void:
	var t := Track.new()
	add_child_autofree(t)
	t.smacks = SmackIndex.new()
	var fx := SmackFx.new()
	fx.setup(t)
	t.add_child(fx)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = PropKits.mesh("bin")
	mm.instance_count = 1
	var home := Transform3D(Basis(), Vector3.ZERO)
	var id := t.smacks.add_kit("bin", Vector2.ZERO, 0.0, 0.0, 1.0, mm.mesh.get_aabb())
	mm.set_instance_transform(0, home)
	t.smacks.draws(id, mm, 0, StandardMaterial3D.new(), home)
	var rec := RaceRecording.new()
	rec.setup(1)
	rec.add_knock(10.0, id, Vector2(0, -20))
	rec.add_knock(30.0, -1, Vector2.ZERO)   # the next lap of a time trial
	fx.drive(true)
	fx.seek_log(rec.knocks, 9.0)
	assert_eq([fx.shown(mm, 0, home), fx.moving()], [home, 0], "not hit yet")
	fx.seek_log(rec.knocks, 10.2)
	assert_eq(fx.moving(), 1, "in the air")
	fx.seek_log(rec.knocks, 20.0)
	assert_eq(fx.moving(), 0)
	assert_gt(fx.shown(mm, 0, home).origin.distance_to(home.origin), 1.0, "it lies where it landed")
	fx.seek_log(rec.knocks, 9.0)
	fx.play_log(rec.knocks, 10.05, 1.05)
	assert_eq(fx.moving(), 1, "playing over the moment knocks it down")
	fx.seek_log(rec.knocks, 31.0)
	assert_eq([fx.shown(mm, 0, home), fx.moving()], [home, 0], "back after the lap reset")
	fx.drive(false)


func test_a_respawn_does_not_give_back_the_forty_paid_things() -> void:
	var index := SmackIndex.new()
	var sim := _sim(index, 100.0)
	sim.smack_points = 40
	sim.place(Vector2.ZERO, 0.0)
	assert_eq(sim.smack_points, 40)
	sim.new_race()
	assert_eq(sim.smack_points, 0)
