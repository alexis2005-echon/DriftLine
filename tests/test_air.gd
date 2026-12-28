extends GutTest
## Cars in the air: flight times, The Steps, no take-off on any existing road, the raised edges and safe respawns.

const PORT := "ironhook_port"
const SET_MAPS := ["prairie_junction", "ironhook_port", "patchwork_ridge"]
const DT := 1.0 / 60.0


## Drives a point along a line at `speed` and returns the flights: [{t, from, to}] in metres along the line.
func _fly(ground: Callable, line: PackedVector2Array, speed: float) -> Array[Dictionary]:
	var path := PathSamples.new()
	path.from_points(line, false)
	var air := AirMotion.new()
	var out: Array[Dictionary] = []
	var s := 0.0
	var from := 0.0
	while s < path.length:
		var p := path.pos_at_s(s)
		var h := path.heading_at_s(s)
		air.step(ground, p, Vector2(sin(h), -cos(h)) * speed, DT)
		if air.took_off:
			from = s
		if air.landed_s > 0.0:
			out.append({"t": air.landed_s, "from": from, "to": s})
		s += speed * DT
	return out


func _points(path: PathSamples) -> PackedVector2Array:
	return path.points


func test_a_2_6_m_drop_at_25_mps_is_about_two_thirds_of_a_second() -> void:
	var ground := func(p: Vector2) -> float: return 2.6 if p.x < 60.0 else 0.0
	var flights := _fly(ground, PackedVector2Array([Vector2.ZERO, Vector2(200, 0)]), 25.0)
	assert_eq(flights.size(), 1)
	assert_almost_eq(float(flights[0].t), 0.67, 0.06)


func test_the_steps_three_drops_and_70_mps_lands_before_the_next() -> void:
	var raised := RaisedRoads.of(PORT)
	var steps: Dictionary = raised.roads[1]
	assert_eq(steps.lips.size(), 3)
	var line: PackedVector2Array = steps.line
	for speed: float in [15.0, 25.0, 45.0, 70.0]:
		var flights := _fly(raised.lift, line, speed)
		for i in 3:
			var at_lip := flights.filter(func(f: Dictionary) -> bool: return absf(float(f.from) - float(steps.lips[i])) < 4.0)
			assert_eq(at_lip.size(), 1, "%d m/s takes off at drop %d" % [speed, i + 1])
			if i < 2 and at_lip.size() == 1:
				assert_lt(float(at_lip[0].to), float(steps.lips[i + 1]), "%d m/s lands before drop %d" % [speed, i + 2])


func test_only_raised_roads_and_ramps_ever_launch_a_car() -> void:
	for map_id: String in MapPack.MAP_IDS:
		if map_id != PORT:
			assert_null(RaisedRoads.of(map_id), map_id + " has nothing to take off from")
	var t := Track.new()
	t.load_from(Config.track_data(PORT + ":container_loop"), false, true)
	var bad := 0
	for path: PathSamples in t.world_roads:
		var air := AirMotion.new()
		var s := 0.0
		while s < path.length:
			var p := path.pos_at_s(s)
			var h := path.heading_at_s(s)
			var vel := Vector2(sin(h), -cos(h)) * 45.0
			air.step(t.height_at, p, vel, DT, t.raised.launches(p, vel))
			var back := vel.normalized()
			if air.took_off and maxf(maxf(t.raised.lift(p), t.raised.lift(p - back * 4.0)), maxf(t.raised.lift(p - back * 8.0), t.raised.lift(p - back * 12.0))) < 0.5:
				bad += 1
			s += 45.0 * DT
	assert_eq(bad, 0)
	t.free()


func test_raised_edges_hold_and_respawns_avoid_the_drops() -> void:
	var raised := RaisedRoads.of(PORT)
	var steps: Dictionary = raised.roads[1]
	var on := RaisedRoads.point_at(steps, 200.0)
	var dir := (RaisedRoads.point_at(steps, 201.0) - on).normalized()
	var side := Vector2(-dir.y, dir.x)
	assert_eq(raised.edge_normal(on), Vector2.ZERO)
	assert_gt(raised.edge_normal(on + side * (float(steps.half_w) + 0.1)).dot(-side), 0.9, "the edge points back onto the deck")
	assert_gt(raised.lift(on), 7.0)
	for lip: float in steps.lips:
		for d: float in [-1.0, 5.0, 29.0]:
			var spot := raised.safe_spot(RaisedRoads.point_at(steps, lip + d), dir)
			assert_eq(raised.safe_spot(spot, dir), spot, "lip %d + %d" % [lip, d])
			assert_gt(spot.distance_to(RaisedRoads.point_at(steps, lip)), 30.0)


func test_a_driven_car_leaves_the_steps_and_lands() -> void:
	var t := Track.new()
	t.load_from(Config.track_data(PORT + ":steps_loop"), false, true)
	var sim := VehicleSim.new()
	sim.configure(Config.car(1), Config.physics, Config.surfaces)
	sim.attach(t)
	var steps: Dictionary = t.raised.roads[1]
	var a := RaisedRoads.point_at(steps, 250.0)
	var dir := (RaisedRoads.point_at(steps, 251.0) - a).normalized()
	sim.place(a, atan2(dir.x, -dir.y))
	sim.model.vel = dir * 25.0
	var flew := false
	var landed := 0.0
	for i in 150:
		sim.drive_player(1.0, true, false, DT)
		if sim.air.airborne:
			flew = true
			assert_eq(sim.model.heading, atan2(dir.x, -dir.y) if i < 0 else sim.model.heading)
		if sim.landed_s > 0.0 and landed == 0.0:
			landed = sim.landed_s
	assert_true(flew)
	assert_gt(landed, 0.3)
	t.free()
