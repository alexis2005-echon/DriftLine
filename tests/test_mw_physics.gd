extends GutTest
## Focused unit tests for Part 1: MW physics, 2-wheel ramp jumps, landings, repeated traffic hits,
## sideswipes, major crashes, spike strips, wrong-way warning, and police siren flags.

const DT := 1.0 / 60.0


func _straight_path() -> PathSamples:
	var p := PathSamples.new()
	p.from_points(PackedVector2Array([Vector2(0, 0), Vector2(0, -300), Vector2(0, -600)]), false)
	return p


func test_wrong_way_rules() -> void:
	var tangent := Vector2(0, -1)
	# Driving forward against race direction (heading PI -> fwd = (0, 1), vel = (0, 12)): triggers
	assert_true(RaceProgress.is_wrong_way(Vector2(0, 12.0), PI, tangent, false, 0.0, false, false, 5.0, true))
	# Free-roam (has_direction = false): never triggers
	assert_false(RaceProgress.is_wrong_way(Vector2(0, 12.0), PI, tangent, false, 0.0, false, false, 5.0, false))
	# Drifting: never triggers
	assert_false(RaceProgress.is_wrong_way(Vector2(0, 12.0), PI, tangent, true, 20.0, false, false, 5.0, true))
	# Spinning: never triggers
	assert_false(RaceProgress.is_wrong_way(Vector2(0, 12.0), PI, tangent, false, 0.0, true, false, 5.0, true))
	# Reversing after crash (within 2.5s of hit or moving backwards relative to heading): never triggers
	assert_false(RaceProgress.is_wrong_way(Vector2(0, 12.0), 0.0, tangent, false, 0.0, false, false, 5.0, true), "reversing backwards")
	assert_false(RaceProgress.is_wrong_way(Vector2(0, 12.0), PI, tangent, false, 0.0, false, true, 5.0, true), "brake held")
	assert_false(RaceProgress.is_wrong_way(Vector2(0, 12.0), PI, tangent, false, 0.0, false, false, 1.0, true), "just crashed")
	# Turning around clears immediately
	assert_true(RaceProgress.turned_right_way(Vector2(0, -10.0), 0.0, tangent))


func test_two_wheel_ramp_rolls_and_landings() -> void:
	# Half-width ramp: left side (x < 0) ramps up to 2.2 m over y in [0, -14], right side (x >= 0) stays flat at 0.
	var ground := func(p: Vector2) -> float:
		if p.x < 0.0 and p.y <= 0.0 and p.y >= -14.0:
			return 2.2 * clampf(-p.y / 14.0, 0.0, 1.0)
		return 0.0
	var air := AirMotion.new()
	var pos := Vector2(0.0, 2.0)
	var vel := Vector2(0.0, -32.0)
	var rolled_in_air := false
	for i in 120:
		pos += vel * DT
		air.step(ground, pos, vel, DT, pos.y > -20.0, 0.0, 2.2, 0.95)
		if air.airborne and absf(air.air_roll) > 0.08:
			rolled_in_air = true
		if air.landed_s > 0.0:
			break
	assert_true(rolled_in_air, "2-wheel ramp induces natural roll in the air")

	# Clean 4-wheel flat landing vs crooked/nose-first landing vs inverted landing
	var clean_air := AirMotion.new()
	clean_air.step(func(_p: Vector2) -> float: return 0.0, Vector2.ZERO, Vector2(0, -20), 0.0, false, 0.0, 2.2, 0.95)
	clean_air.airborne = true
	clean_air.y = 0.05
	clean_air.vz = -5.0
	clean_air.air_t = 0.4
	clean_air.air_pitch = 0.02
	clean_air.air_roll = 0.03
	clean_air.step(func(_p: Vector2) -> float: return 0.0, Vector2(0, -1), Vector2(0, -20), DT, false, 0.0, 2.2, 0.95)
	assert_eq(clean_air.landing_quality, "clean")

	var sloppy_air := AirMotion.new()
	sloppy_air.step(func(_p: Vector2) -> float: return 0.0, Vector2.ZERO, Vector2(0, -20), 0.0, false, 0.0, 2.2, 0.95)
	sloppy_air.airborne = true
	sloppy_air.y = 0.05
	sloppy_air.vz = -7.0
	sloppy_air.air_t = 0.5
	sloppy_air.air_pitch = -0.45   # nose-first
	sloppy_air.step(func(_p: Vector2) -> float: return 0.0, Vector2(0, -1), Vector2(0, -20), DT, false, 0.0, 2.2, 0.95)
	assert_eq(sloppy_air.landing_quality, "sloppy")
	assert_gt(sloppy_air.bounce_vy, 0.5, "sloppy landing bounces")

	var flip_air := AirMotion.new()
	flip_air.step(func(_p: Vector2) -> float: return 0.0, Vector2.ZERO, Vector2(0, -20), 0.0, false, 0.0, 2.2, 0.95)
	flip_air.airborne = true
	flip_air.y = 0.05
	flip_air.vz = -7.0
	flip_air.air_t = 0.6
	flip_air.air_roll = PI * 0.85   # upside down
	flip_air.step(func(_p: Vector2) -> float: return 0.0, Vector2(0, -1), Vector2(0, -20), DT, false, 0.0, 2.2, 0.95)
	assert_eq(flip_air.landing_quality, "flipped")
	assert_true(flip_air.flipped)


func test_repeated_traffic_hits_keep_weight() -> void:
	var t := RoadTraffic.new()
	add_child_autofree(t)
	var cfg := RoadTraffic.config().duplicate(true)
	t.flow.setup(cfg, 7, 14.0)
	t._cfg = cfg
	var c := t.flow.add(_straight_path(), "suv", 2.3)   # mass 1.3
	t.flow.place(c, 100.0, 1.0)
	var sim := VehicleSim.new()
	sim.health = CarHealth.new(100.0)
	for hit_i in 3:
		sim.traffic_cd = 0.0
		c.hit_cd = 0.0
		c.vel = Vector2.ZERO
		c.speed = 0.0
		sim.model.pos = c.pos - c.fwd * 3.8
		sim.model.heading = 0.0
		sim.model.vel = c.fwd * 28.0
		var before := sim.model.speed()
		assert_true(t.touch(sim), "hit %d registers" % (hit_i + 1))
		assert_lt(sim.model.speed(), before * 0.85, "hit %d slows player (traffic keeps weight)" % (hit_i + 1))


func test_sideswipe_scrapes_without_stopping_or_major_crash() -> void:
	var a := VehicleSim.new()
	var b := VehicleSim.new()
	for s in [a, b]:
		s.configure(Config.car(1), Config.physics, Config.surfaces)
	a.model.reset(Vector2(-1.6, -100.0), 0.0)
	b.model.reset(Vector2(0.0, -100.0), 0.0)
	a.model.vel = Vector2(2.5, -28.0)
	b.model.vel = Vector2(0.0, -28.0)
	var bumped: Array[int] = []
	var pair: Array[VehicleSim] = [a, b]
	CarCollision.resolve_all(pair, Config.physics.walls.collision, bumped)
	assert_gt(a.sideswipe_t, 0.0, "sideswipe scrape active")
	assert_gt(a.model.speed(), 24.0, "sideswipe does not stop player")
	assert_false(a.major_crash_pending, "sideswipe never triggers major crash")


func test_major_crash_rules_and_ghosting() -> void:
	# Head-on high speed wall/traffic triggers; light hit or sideswipe does not.
	assert_true(VehicleSim.is_major_crash(28.0, Vector2(0, 1), Vector2(0, -1), "wall", 0.0, 0.0, 0.0))
	assert_true(VehicleSim.is_major_crash(25.0, Vector2(0, 1), Vector2(0, -1), "traffic", 0.0, 0.0, 0.0))
	assert_false(VehicleSim.is_major_crash(12.0, Vector2(0, 1), Vector2(0, -1), "traffic", 0.0, 0.0, 0.0), "light hit")
	assert_false(VehicleSim.is_major_crash(28.0, Vector2(1, 0), Vector2(0, -1), "traffic", 0.0, 0.0, 0.0), "side hit")
	assert_false(VehicleSim.is_major_crash(28.0, Vector2(0, 1), Vector2(0, -1), "sideswipe", 0.0, 0.0, 0.0), "sideswipe")
	assert_false(VehicleSim.is_major_crash(28.0, Vector2(0, 1), Vector2(0, -1), "wall", 1.0, 0.0, 0.0), "cooldown blocks")
	# Ghosting passes through rivals and sets ghost_overlap
	var a := VehicleSim.new()
	var b := VehicleSim.new()
	a.model.reset(Vector2(0, -100.0), 0.0)
	b.model.reset(Vector2(0, -101.0), 0.0)
	a.ghost_t = 1.5
	var bumped: Array[int] = []
	var pair: Array[VehicleSim] = [a, b]
	CarCollision.resolve_all(pair, Config.physics.walls.collision, bumped)
	assert_eq(bumped.size(), 0, "ghosted car passes through rivals")
	assert_true(a.ghost_overlap, "overlap recorded so ghosting never ends inside another car")


func test_spike_strip_30_pct_damage_and_2s_slide() -> void:
	var track := Track.new()
	autofree(track)
	track.load_from(Config.track_data("city:downtown_loop"), false, true)
	var h := RoadHazard.new()
	add_child_autofree(h)
	h.setup(track, track.main, RoadHazard.SPIKES, 200.0, 1)
	var i := track.main.index_at_s(200.0)
	var sim := VehicleSim.new()
	sim.configure(Config.car(1), Config.physics, Config.surfaces)
	sim.attach(track)
	sim.health = CarHealth.new(100.0)
	sim.model.pos = track.main.points[i] - track.main.right_of(i) * 2.0
	sim.model.vel = track.main.tangents[i] * 25.0
	assert_eq(h.touch(sim), "flat")
	assert_almost_eq(sim.health.health, 70.0, 0.01, "30% max health damage")
	assert_almost_eq(sim.immobilize_t, 2.0, 0.01, "2 s immobilization")
	assert_eq(sim.immobilize_kind, "spikes")
	assert_eq(h.touch(sim), "", "strip affects each car only once")
	# Slides naturally to a stop instead of freezing in place
	var start_pos := sim.model.pos
	sim.drive_player(0.0, false, false, 0.1)
	assert_gt(sim.model.pos.distance_to(start_pos), 1.0, "car slides instead of freezing")
	# Bringing health to 0 triggers existing wrecked state
	sim.health.health = 20.0
	sim.model.pos = track.main.points[i] - track.main.right_of(i) * 2.0
	h.hit.clear()
	assert_eq(h.touch(sim), "flat")
	assert_true(sim.is_out(), "0 health wrecks car")
