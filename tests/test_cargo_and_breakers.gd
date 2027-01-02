extends GutTest
## Verifies Items 5 & 6: semi-truck with spillable pooled cargo, solid obstacles, and collapsible pursuit breakers.


func _straight() -> PathSamples:
	var p := PathSamples.new()
	p.from_points(PackedVector2Array([Vector2(0, 0), Vector2(0, -400), Vector2(0, -800), Vector2(0, -1200)]), false)
	return p


func test_semi_truck_model_has_removable_load() -> void:
	var n: Node3D = autofree(VehicleModels.instance("semi_truck"))
	assert_not_null(n)
	assert_true(n.has_meta("load"), "semi_truck exposes removable load mesh")
	assert_gt(float(n.get_meta("length")), 10.0, "articulated semi length")
	# The logs lie on the trailer: behind the headboard, clear of the cab, and not past the tail (-Z is forward).
	var box := (n.get_meta("load") as MeshInstance3D).mesh.get_aabb()
	assert_gt(box.position.z, -1.94, "load stays behind the headboard")
	assert_lt(box.end.z, float(n.get_meta("length")) * 0.5, "load stays on the trailer")


func test_rear_quarter_hit_trigger_and_pooled_cargo_spill() -> void:
	assert_true(RoadTraffic.is_rear_quarter_hit(-3.5, 0.9, 6.2, 1.25, 18.0))
	assert_false(RoadTraffic.is_rear_quarter_hit(2.0, 0.9, 6.2, 1.25, 18.0), "front hit does not spill")
	assert_false(RoadTraffic.is_rear_quarter_hit(-3.5, 0.1, 6.2, 1.25, 18.0), "center bumper tap does not spill")
	assert_false(RoadTraffic.is_rear_quarter_hit(-3.5, 0.9, 6.2, 1.25, 2.0), "low speed bump does not spill")

	var rt: RoadTraffic = autofree(RoadTraffic.new())
	var track: Track = autofree(Track.new())
	track.road_width = 14.0
	rt._begin(track, 7)
	var semi: TrafficFlow.Car = rt.flow.add(_straight(), "semi_truck", 6.2)
	rt.flow.place(semi, 200.0, 1.0)
	assert_true(semi.spillable)
	assert_false(semi.spilled)
	var sim := VehicleSim.new()
	sim.configure(Config.car(1), Config.physics, Config.surfaces)
	sim.model.pos = semi.pos - semi.fwd * 4.5 + semi.right * 1.4
	sim.model.vel = semi.fwd * 24.0
	rt.touch(sim)
	assert_true(semi.spilled, "rear quarter impact spills cargo")
	assert_eq(rt.active_cargo_count(), RoadTraffic.CARGO_SPILL_COUNT)
	# Pool never exceeds MAX_CARGO even on repeated spills
	rt._spawn_cargo(semi.pos, semi.fwd, semi.right, 1.0)
	rt._spawn_cargo(semi.pos, semi.fwd, semi.right, -1.0)
	assert_lte(rt.active_cargo_count(), RoadTraffic.MAX_CARGO)
	# Solid collision against spilled cargo
	var p := rt._cargo_pool[0].pos as Vector2
	sim.model.pos = p + Vector2(0.4, 0.0)
	sim.model.vel = Vector2(-15.0, 0.0)
	assert_true(rt.touch_cargo(sim), "spilled cargo blocks cars solidly")
	# Cleared after lifetime
	rt._tick_cargo(RoadTraffic.CARGO_LIFE_S + 1.0)
	assert_eq(rt.active_cargo_count(), 0, "spilled cargo clears after timeout")


func test_pursuit_breaker_placement_trigger_and_immobilize() -> void:
	var path := _straight()
	var spots := PursuitBreakerRules.place_spots(path, 14.0)
	assert_gt(spots.size(), 0, "places pursuit breakers on straight road")
	for b: Dictionary in spots:
		var lat := absf(((b.pos as Vector2) - (b.center as Vector2)).dot(b.right as Vector2))
		assert_gt(lat, 7.5, "support post stays strictly clear of normal racing line")
	var b0: Dictionary = spots[0]
	assert_true(PursuitBreakerRules.check_trigger(b0, b0.pos as Vector2, 20.0))
	assert_false(PursuitBreakerRules.check_trigger(b0, b0.center as Vector2, 20.0), "driving on center line does not trigger")
	b0.triggered = true
	var pol_pos := [(b0.center as Vector2) - (b0.dir as Vector2) * 10.0, (b0.center as Vector2) - (b0.dir as Vector2) * 60.0]
	var caught := PursuitBreakerRules.caught_police_indices(b0, pol_pos, [true, true])
	assert_eq(caught, [0] as Array[int], "only police inside collapse footprint are immobilized")
	var dhit := PursuitBreakerRules.debris_hit(b0, (b0.collapse_center as Vector2) + Vector2(0.5, 0.0))
	assert_false(dhit.is_empty(), "collapsed debris is solid")
	b0.clear_t = PursuitBreakerRules.DEBRIS_LIFE_S + 1.0
	assert_true(PursuitBreakerRules.debris_hit(b0, b0.collapse_center as Vector2).is_empty(), "debris clears after lifetime")
