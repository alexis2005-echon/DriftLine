extends GutTest
## Ironhook Port, part two: drive-through shells, cranes and parked vehicles, the port traffic and forklift crossings.

var _track: Track


func before_all() -> void:
	_track = Track.new()
	_track.load_from(Config.track_data("ironhook_port:night_shift"), false, true)


func after_all() -> void:
	_track.free()


func test_shells_are_walls_with_a_free_way_through() -> void:
	var shells: Array = MapSet.of("ironhook_port").through
	assert_eq(shells.size(), 4)
	for shell: Dictionary in shells:
		var at := Vector2(float(shell.at[0]), float(shell.at[1]))
		var along := Vector2.from_angle(deg_to_rad(float(shell.yaw)))
		var side := along.orthogonal() * (float(shell.width_m) * 0.5 - PortBuilder.WALL_M * 0.5)
		assert_true(_track.terrain.is_building(at.x + side.x, at.y + side.y), "%s has a side wall" % shell.id)
		assert_false(_track.terrain.is_building(at.x, at.y), "%s is open in the middle" % shell.id)


func test_the_road_centres_stay_free() -> void:
	var blocked: Array[String] = []
	for path: PathSamples in _track.world_roads:
		for i in path.count:
			if _track.terrain.is_building(path.points[i].x, path.points[i].y):
				blocked.append(str(path.points[i].round()))
	assert_eq(blocked, [] as Array[String], "no wall on a road centre")


func test_the_port_kinds_have_bodies() -> void:
	for kind: String in ["forklift", "container_truck"]:
		var node := VehicleModels.instance(kind, Color("#F2B300"))
		assert_not_null(node, kind)
		node.free()
	assert_eq(str(RoadTraffic.config().kinds.forklift.weight), "light")
	assert_false(RoadTraffic.config().kinds.container_truck.has("weight"), "trucks are solid")


func test_a_crossing_follows_the_race_clock() -> void:
	var cfg: Dictionary = RoadTraffic.config().crossing
	assert_eq(SetHazards.crossing_spots("ironhook_port").size(), 7)
	assert_eq(SetHazards.crossing_at(2, 40.0, cfg), SetHazards.crossing_at(2, 40.0, cfg))
	assert_eq(float(SetHazards.crossing_at(0, 0.0, cfg).lat), -float(cfg.span_m))
	assert_eq(float(SetHazards.crossing_at(0, float(cfg.cross_s), cfg).lat), float(cfg.span_m))
	assert_true(bool(SetHazards.crossing_at(0, float(cfg.period_s) - 1.0, cfg).warn), "the light starts before it moves")


func test_a_tipped_forklift_costs_speed_and_health() -> void:
	var sim := VehicleSim.new()
	sim.configure(Config.car(1), Config.physics, Config.surfaces)
	sim.attach(_track)
	sim.health = CarHealth.new()
	sim.place(Vector2.ZERO, 0.0)
	sim.model.vel = Vector2(0, -20)
	var before := sim.health.health
	SetHazards.tip(sim)
	assert_almost_eq(sim.model.speed(), 16.0, 0.01)
	assert_almost_eq(before - sim.health.health, 4.0, 0.01)
