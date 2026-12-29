extends GutTest
## Off the road each map slows a car by its own ground (data/surfaces.json "offroad"); on the road nothing changes.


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


func test_each_map_names_a_known_ground() -> void:
	var cfg: Dictionary = Config.surfaces.offroad
	for map_id in cfg.maps:
		assert_true(cfg.kinds.has(cfg.maps[map_id]), str(map_id))
		assert_true(MapPack.exists(map_id), str(map_id))


func test_off_road_tyres_lose_less() -> void:
	var road := Surface.offroad_top(Config.surfaces, "coastal", false)
	var knobby := Surface.offroad_top(Config.surfaces, "coastal", true)
	assert_lt(road, knobby)
	assert_lt(knobby, 1.0)


## Full throttle for two seconds from top speed: on the road it stays fast, beside it it drops to the ground's cap.
func test_a_car_off_the_road_slows_to_the_cap() -> void:
	var t := await _downtown()
	var sim := VehicleSim.new()
	sim.configure(Config.car(1), Config.physics, Config.surfaces)
	sim.attach(t)
	sim.smacks = null
	var path: PathSamples = t.roads[0]
	var i := 10
	var at: Vector2 = path.points[i]
	var way: Vector2 = (path.points[i + 1] - at).normalized()
	sim.place(at, atan2(way.x, -way.y))
	sim.update_roads()
	assert_eq(sim.offroad_top, 1.0, "on the road")
	var side := Vector2(-way.y, way.x)
	sim.offroad_top = 0.6
	sim.model.vel = way * sim.model.top_speed
	for k in 120:
		sim._offroad_pass(1.0 / 60.0)
	assert_almost_eq(sim.model.speed(), sim.model.top_speed * 0.6, 0.1)
	sim.place(at + side * 40.0, atan2(way.x, -way.y))
	sim.update_roads()
	assert_lt(sim.offroad_top, 1.0, "40 m beside the road")
