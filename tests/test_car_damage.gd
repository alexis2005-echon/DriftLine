extends GutTest
## Dents: where they land, how they add up, when they go, and that every vehicle can take them.


func _fitted(id: int = 31) -> CarDamage:
	var car: Node3D = autofree(CarModels.instance_for(id, Config.car_models))
	var d := CarDamage.new()
	d.fit(car)
	return d


func before_each() -> void:
	CarDamage.clock = 0.0
	CarDamage.kept = {}


func test_a_dent_is_where_the_hit_was_and_goes_inwards() -> void:
	for dir: Vector2 in [Vector2(0, 1), Vector2(0, -1), Vector2(1, 0), Vector2(-1, 0)]:
		var d := _fitted()
		d.hit(dir, 18.0)
		assert_eq(d.dents.size(), 1)
		var at: Vector3 = d.dents[0].at
		var push: Vector3 = d.dents[0].push
		assert_gt(Vector2(at.x, -at.z).normalized().dot(dir), 0.7, "on the side that was hit %s" % dir)
		assert_lt(Vector2(push.x, -push.z).normalized().dot(dir), -0.9, "pushed into the car %s" % dir)


func test_harder_is_deeper_and_a_touch_only_scratches() -> void:
	var soft := _fitted()
	soft.hit(Vector2(0, 1), 1.0)
	assert_eq(soft.dents.size(), 0, "nothing under min_mps")
	soft.hit(Vector2(0, 1), 3.0)
	assert_lt((soft.dents[0].push as Vector3).length(), 0.02, "a scratch")
	var mid := _fitted()
	mid.hit(Vector2(0, 1), 8.0)
	var hard := _fitted()
	hard.hit(Vector2(0, 1), 24.0)
	assert_gt((hard.dents[0].push as Vector3).length(), (mid.dents[0].push as Vector3).length())


func test_hits_add_up_but_never_past_the_limits() -> void:
	var d := _fitted()
	for i in 60:
		CarDamage.clock += 1.0
		d.hit(Vector2.from_angle(i * 0.7), 20.0)
	assert_lte(d.dents.size(), CarDamage.MAX)
	for o: Dictionary in d.dents:
		assert_lte((o.push as Vector3).length(), float(CarDamage.config().deepest_m) + 0.001)


func test_one_crash_told_twice_is_one_dent() -> void:
	var d := _fitted()
	d.hit(Vector2(0, 1), 9.0)
	CarDamage.clock = 0.1
	d.hit(Vector2(0.1, 1), 12.0)
	assert_eq(d.hits.size(), 1)
	assert_eq(float(d.hits[0].mps), 12.0, "the harder report counts")


func test_repair_restart_and_replay() -> void:
	var d := _fitted()
	d.start(31, 30.0)
	var before := d.hits.size()
	assert_gt(before, 0, "a damaged car comes damaged")
	CarDamage.clock = 10.0
	d.watch()
	d.hit(Vector2(1, 0), 15.0)
	CarDamage.clock = 20.0
	d.watch()
	d.hit(Vector2(0, -1), 15.0)
	d.show_at(5.0)
	var early := d.dents.size()
	d.show_at(30.0)
	assert_gt(d.dents.size(), early, "the replay adds each dent in its time")
	CarDamage.clock = 0.0
	d.watch()
	assert_eq(d.hits.size(), before, "a restart takes only this race's dents away")
	d.clear()
	assert_eq(d.dents.size(), 0)


func test_every_vehicle_dents_and_wheels_stay_round() -> void:
	var cars: Array[Node3D] = []
	for c: CarStats in Config.roster:
		cars.append(CarModels.instance_for(c.id, Config.car_models))
	for kind: String in ["hatch", "sedan", "suv", "pickup", "van", "jeepney", "truck", "bus", "container_truck", "forklift", "semi_truck", "police", "police_suv", "police_tier_a", "police_swat", "hauler"]:
		cars.append(VehicleModels.instance(kind, Color.RED))
	for car in cars:
		autofree(car)
		var d := CarDamage.new()
		d.fit(car)
		d.hit(Vector2(0, 1), 20.0)
		assert_gt(d._mats.size(), 0, "something to dent")
		var body := car.get_meta("body", car.get_child(0)) as Node
		var dented := 0
		for n in [body] + body.find_children("*", "MeshInstance3D", true, false):
			if n is MeshInstance3D:
				for m in d._mats:
					if (n as MeshInstance3D).material_override == m or ((n as MeshInstance3D).mesh != null and (n as MeshInstance3D).get_active_material(0) == m):
						dented += 1
		assert_gt(dented, 0, "the body dents")
		for w: MeshInstance3D in car.get_meta("front_wheels", []):
			assert_false(w.material_override in d._mats, "wheels stay round")


func test_two_cars_do_not_share_dents() -> void:
	var a := _fitted(39)
	var b := _fitted(39)
	a.hit(Vector2(0, 1), 20.0)
	for m in b._mats:
		assert_ne(m.get_shader_parameter("dent_count"), 1)


func test_popup_lamps_rise_with_the_lights_and_lie_flush_without() -> void:
	for id: int in [7, 9, 10, 17, 24, 46, 209, 215, 216, 231, 237, 238, 239]:
		var car: Node3D = autofree(CarModels.instance_for(id, Config.car_models))
		assert_true(car.has_meta("popup"), "car %d has pop-up lamps" % id)
		var pod := car.get_meta("popup") as MeshInstance3D
		var front := Vector3(0, -INF, pod.mesh.get_aabb().position.z)   # the upper front edge of the pods, raised
		for v: Vector3 in pod.mesh.get_faces():
			if v.z < front.z + 0.03:
				front.y = maxf(front.y, v.y)
		var top := func() -> float: return (pod.transform * front).y
		var shut: float = top.call()
		CarGlb.raise_lamps(car, 1.0)
		var up: float = top.call()
		assert_between(up - shut, 0.08, 0.18, "car %d: the pods rise" % id)
		CarGlb.raise_lamps(car, 0.0)
		assert_almost_eq(float(top.call()), shut, 0.001)
		assert_gt((car.get_meta("head_lamps")[0] as Vector3).y, 0.4, "the beam comes from the raised lamp")
	var plain: Node3D = autofree(CarModels.instance_for(1, Config.car_models))
	assert_false(plain.has_meta("popup"))
