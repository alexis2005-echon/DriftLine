extends GutTest
## Three new maps, part 2: they load, every route drives on its road types, and each map has its entries.

const NEW := ["prairie_junction", "ironhook_port", "patchwork_ridge"]


func _track(spec: String) -> Track:
	var t := Track.new()
	t.load_from(TrackGen.track_data(spec), false, true)
	autofree(t)
	return t


func test_every_map_has_its_entries() -> void:
	var env := JsonData.load_file("res://data/environments.json")
	for id: String in NEW:
		assert_true(MapPack.MAP_IDS.has(id) and MapPack.exists(id), id)
		assert_false(MapSet.of(id).is_empty(), "%s set file" % id)
		assert_true(env.maps.has(id), "%s light" % id)
		assert_true(env.maps[id].has("hour"), "%s holds its hour" % id)
		assert_true(JsonData.load_file("res://data/dressing.json").maps.has(id), id)
		assert_true(JsonData.load_file("res://data/gutters.json").looks.has(id), id)
		assert_true(JsonData.load_file("res://data/street_lamps.json").maps.has(id), id)
		assert_true(JsonData.load_file("res://data/time_trial.json").hours.has(id), id)
		assert_true((JsonData.load_file("res://data/police.json").maps as Array).has(id), id)
	assert_eq(EnvPreset.variant_for(env, "ironhook_port", false), "night")
	assert_true(FileAccess.get_file_as_string("res://docs/MAP_CREDITS.md").contains("Patchwork Ridge"))


func test_every_route_loads_and_its_grid_stands_on_the_road() -> void:
	for id: String in NEW:
		for r: Dictionary in MapPack.definition(id).routes:
			var t := _track("%s:%s" % [id, r.id])
			assert_almost_eq(t.main.length, float(r.length_m), float(r.length_m) * 0.02, str(r.id))
			var pose := t.grid_pose(t.player_slot)
			assert_false(t.road_type_at(pose.pos, true) == RoadTypes.beside(), "%s start" % r.id)
			assert_false(t.terrain.is_water(pose.pos.x, pose.pos.y), "%s start is dry" % r.id)


func test_the_road_type_follows_the_stretches() -> void:
	var t := _track("patchwork_ridge:forest_loop")
	var dirt := MapSet.along(MapSet.edge_line("patchwork_ridge", 4), 0.3, 0.5, 20.0)
	assert_gt(dirt.size(), 2)
	for p in dirt:
		assert_eq(t.road_type_at(p, true), "dirt")
		assert_eq(t.road_type_at(p, false), "gravel")
	var sealed := MapSet.along(MapSet.edge_line("patchwork_ridge", 2), 0.4, 0.6, 20.0)
	assert_eq(t.road_type_at(sealed[1], true), "tarmac")


func test_a_car_on_a_dirt_stretch_drifts_as_on_dirt() -> void:
	var t := _track("patchwork_ridge:forest_loop")
	var line := MapSet.along(MapSet.edge_line("patchwork_ridge", 4), 0.3, 0.5, 20.0)
	var sim := VehicleSim.new()
	sim.configure(Config.car(1), Config.physics, Config.surfaces)
	sim.attach(t)
	sim.place(line[2], 0.0)
	sim.update_roads()
	assert_eq([sim.road_type, sim.surface_name], ["dirt", "dirt"])


func test_the_tyre_hint_reads_the_route_not_the_map() -> void:
	assert_eq(RoadTypes.route_road("patchwork_ridge", "forest_loop", "asphalt"), "dirt", "Off-road wins on the dirt loop")
	for id in ["pass_descent", "full_pass", "ridge_loop", "stream_climb"]:
		assert_false(Tyres.loose(RoadTypes.route_road("patchwork_ridge", id, "asphalt")), "%s: Street is safe" % id)
	assert_eq(RoadTypes.route_road("prairie_junction", "main_street_loop", "asphalt"), "asphalt")
	assert_eq(RoadTypes.route_road("dirt_rally", "quarry_loop", "dirt"), "dirt", "maps without a set keep their type")
	assert_eq(_track("patchwork_ridge:forest_loop").route_road, "dirt")


func test_the_ferry_deck_carries_the_road_over_the_water() -> void:
	var t := _track("ironhook_port:ferry_loop")
	assert_eq(t.bridges.size(), 1)
	var br := t.bridges[0]
	assert_true(br.has_road, "the road runs across")
	var mid := br.centre_point(br.length * 0.5)
	assert_true(t.terrain.is_water(mid.x, mid.y), "water under it")
	assert_gt(t.height_at(mid), t.terrain.water_level + 1.0, "the car stays dry")


func test_the_light_holds() -> void:
	var c := WorldClock.held(WorldClock.load_config(), 17.0)
	c.advance(120.0)
	assert_eq([c.hour, c.persists], [17.0, false])
