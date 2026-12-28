extends GutTest
## Patchwork Ridge: potholes, leaf piles, road works, mirrors and the studs of the old pass road.

const MAP := "patchwork_ridge"

var _track: Track
var _route := ""


func before_all() -> void:
	_route = str(MapPack.definition(MAP).routes[1].id)
	_track = Track.new()
	_track.load_from(Config.track_data(MAP + ":" + _route), false, true)


func after_all() -> void:
	_track.free()


func _car(tyre: String, speed: float) -> VehicleSim:
	var car: CarStats = Config.car(1).duplicate()
	car.tyre_type = tyre
	var sim := VehicleSim.new()
	sim.configure(car, Config.physics, Config.surfaces)
	sim.attach(_track)
	sim.health = CarHealth.new()
	var hole := sim.wear.holes[0]
	sim.place(Vector2(hole.x, hole.y) - Vector2(0.4, 0.0), 0.0)   # the hole is just right of the car
	sim.model.vel = Vector2(0, -speed)
	return sim


func test_the_set_is_read() -> void:
	var wear := RoadWear.of(MAP)
	assert_eq(wear.holes.size(), 224)
	assert_eq(wear.works.size(), 6)
	assert_eq(wear.studs.size(), 2)
	assert_null(RoadWear.of("coastal"))


func test_slowly_into_a_hole_is_only_a_bump() -> void:
	var sim := _car("street", 8.0)
	sim._wear_pass()
	assert_eq(sim.bump_event, "hole")
	assert_almost_eq(sim.model.speed(), 8.0, 0.001)
	assert_eq(sim.health.health, 100.0)


func test_fast_costs_speed_and_health_and_pulls_to_that_side() -> void:
	var sim := _car("street", 25.0)
	sim.scorer.banked = 500.0
	sim._wear_pass()
	assert_eq(sim.bump_event, "hole_fast")
	assert_almost_eq(sim.model.speed(), 23.5, 0.01)
	assert_almost_eq(sim.health.health, 98.0, 0.001)
	assert_gt(sim.model.heading, 0.0, "to the right")
	assert_eq(sim.wall_hits, 0, "a clean race stays clean")
	assert_eq(sim.scorer.banked, 500.0, "the combo is not broken")
	var speed := sim.model.speed()
	sim._wear_pass()
	assert_eq(sim.model.speed(), speed, "one hole, one hit")


func test_off_road_tyres_lose_half_and_hold_their_line() -> void:
	var sim := _car("offroad", 25.0)
	sim._wear_pass()
	assert_almost_eq(sim.model.speed(), 24.25, 0.01)
	assert_eq(sim.model.heading, 0.0)


func test_rivals_keep_to_the_open_half_at_road_works() -> void:
	var checked := 0
	for def: Dictionary in MapPack.definition(MAP).routes:
		var t := Track.new()
		t.load_from(Config.track_data("%s:%s" % [MAP, def.id]), false, true)
		for w: Dictionary in RoadWear.of(MAP).works:
			var i := t.main.nearest_index(w.at, -1)
			if t.main.points[i].distance_to(w.at) > 3.0:
				continue
			checked += 1
			var closed := signf((w.side as Vector2).dot(t.main.right_of(i)))
			var open_m := t.main.hi[i] if closed > 0.0 else -t.main.lo[i]
			assert_lt(open_m, -1.0, "%s: the line is moved across at the works" % def.id)
			assert_gt(open_m, -6.0, "%s: and still on the road" % def.id)
		t.free()
	assert_gt(checked, 3)


func test_works_leave_the_open_half_free() -> void:
	var placed := SetBuilder.placed(MapPack.definition(MAP))
	for w: Dictionary in RoadWear.of(MAP).works:
		var n := 0
		for e: Dictionary in placed:
			var d: Vector2 = e.pos - (w.at as Vector2)
			if e.kit in ["cone", "works_barrier", "sand_barrel", "works_arrow_sign", "digger", "road_roller", "steel_plate", "gravel_heap", "pipe_bundle"] and absf(d.dot(w.along)) < 20.0 and absf(d.dot(w.side)) < 7.0:
				n += 1
				assert_gt(d.dot(w.side), float(w.inner) - 0.1, "%s stands in the closed half" % e.kit)
		assert_gt(n, 8)


func test_the_leaf_piles_are_the_ones_of_the_set() -> void:
	var cfg := JsonData.load_file("res://data/hazards.json")
	var spots := LeafPiles.set_spots(_track, cfg)
	assert_eq(spots.size(), 58)
	assert_gte(LeafSpots.under(spots, spots[3].pos, cfg), 0)


func test_the_ridge_builds_with_its_road() -> void:
	var t := Track.new()
	add_child(t)
	await t.load_from(Config.track_data(MAP + ":" + _route), true, true)
	assert_gt(t.world_root.find_children("Potholes*", "", false, false).size(), 0)
	assert_gt(t.world_root.find_children("CatEyes*", "", false, false).size(), 0)
	t.queue_free()
