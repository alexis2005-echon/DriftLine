extends GutTest
## Big Rework page 8: the four setup sliders, and rims and tyre looks that never touch the driving.


func _model(tune: Dictionary) -> CarModel:
	var m := CarModel.new()
	m.configure(Config.car(1), Config.physics)
	CarSetup.apply(m, tune)
	return m


func _tune(key: String, v: float) -> Dictionary:
	var out := {"grip": 0.0, "steering": 0.0, "angle": 38.0, "brake": 0.0}
	out[key] = v
	return out


func test_the_sliders_start_at_the_car_as_built() -> void:
	var p := Profile.new_game(1)
	assert_eq([CarSetup.of(p, 1), CarSetup.value(p, 1, "angle")], [{}, 38.0])
	var built := _model({})
	var even := _model(_tune("grip", 0.0))
	assert_almost_eq(even.drift_rad, built.drift_rad, 0.0001)
	assert_eq([even.slip_in, even.brake_power], [built.slip_in, built.brake_power])


func test_each_slider_moves_its_own_thing() -> void:
	var built := _model({})
	assert_gt(_model(_tune("grip", 1.0)).slip_in, built.slip_in, "loose slides sooner")
	assert_gt(_model(_tune("steering", 1.0)).steer_rise, built.steer_rise)
	assert_almost_eq(_model(_tune("angle", 44.0)).drift_rad / built.drift_rad, 44.0 / 38.0, 0.001)
	var tail := _model(_tune("brake", 1.0))
	assert_gt(tail.brake_turn, 0.0)
	assert_lt(tail.brake_power, built.brake_power)
	assert_gt(_model(_tune("brake", -1.0)).brake_power, built.brake_power)


func test_a_setup_is_saved_per_car_and_reset() -> void:
	var p := Profile.new_game(1)
	CarSetup.put(p, 1, "angle", 42.0)
	CarSetup.put(p, 1, "grip", 9.0)
	var q := Profile.from_dict(JSON.parse_string(JSON.stringify(p.to_dict())))
	assert_eq([CarSetup.value(q, 1, "angle"), CarSetup.value(q, 1, "grip"), CarSetup.of(q, 2)], [42.0, 1.0, {}])
	CarSetup.reset(q, 1)
	assert_eq(CarSetup.of(q, 1), {})
	assert_false(CarSetup.on_in("time_trial"))
	assert_false(CarSetup.on_in("daily"))


func test_rims_and_tyre_looks_add_triangles_but_no_draw_calls() -> void:
	assert_eq((WheelStyle.config().rims as Array).size(), 7, "the factory wheel and six designs")
	assert_eq((WheelStyle.config().colors as Array).size(), 5)
	for rim in range(1, 7):
		var car := CarModels.instance_for(1, Config.car_models)
		autofree(car)
		var wheel: MeshInstance3D = car.get_meta("front_wheels")[0]
		var before := wheel.mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX].size() as int
		WheelStyle.apply(car, {"rim": rim, "color": 2, "tyre": "offroad"})
		assert_eq(wheel.mesh.get_surface_count(), 1)
		assert_gt((wheel.mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX] as PackedInt32Array).size(), before)


func test_custom_wheel_faces_point_outwards_on_both_sides() -> void:
	for tyre: String in ["offroad", "drift", "sport"]:
		var car := CarModels.instance_for(1, Config.car_models)
		autofree(car)
		var stock: Array = car.get_meta("front_wheels").map(func(w: MeshInstance3D) -> int: return _wrong(w.mesh))
		WheelStyle.apply(car, {"rim": 3, "color": 2, "tyre": tyre})
		var wheels: Array = car.get_meta("front_wheels")
		for k in wheels.size():
			assert_lte(_wrong((wheels[k] as MeshInstance3D).mesh), stock[k], "%s wheel %d" % [tyre, k])


func test_a_custom_rim_replaces_the_factory_rim_and_keeps_the_tyre() -> void:
	var car := CarModels.instance_for(1, Config.car_models)
	autofree(car)
	var wheel: MeshInstance3D = car.get_meta("front_wheels")[0]
	var stock := _tris(wheel.mesh)
	WheelStyle.apply(car, {"rim": 1, "color": 0, "tyre": "street"})
	var after := _tris(wheel.mesh)
	for key: String in stock:
		assert_eq(after.has(key), stock[key], "rubber stays, rim and hub go: %s" % key)


## Every triangle of a wheel by its corners -> is it rubber (material class below 0.155).
func _tris(mesh: Mesh) -> Dictionary:
	var arr := mesh.surface_get_arrays(0)
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var c: PackedColorArray = arr[Mesh.ARRAY_COLOR]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var out := {}
	for i in range(0, idx.size(), 3):
		out["%v %v %v" % [v[idx[i]].snappedf(0.001), v[idx[i + 1]].snappedf(0.001), v[idx[i + 2]].snappedf(0.001)]] = c[idx[i]].a < 0.155
	return out


func test_sport_tyres_show_on_the_factory_rim() -> void:
	var car := CarModels.instance_for(1, Config.car_models)
	autofree(car)
	var wheel: MeshInstance3D = car.get_meta("front_wheels")[0]
	var before := _tris(wheel.mesh).size()
	WheelStyle.apply(car, {"rim": 0, "color": 0, "tyre": "sport"})
	assert_gt(_tris(wheel.mesh).size(), before)


## Triangles wound against their own normal.
func _wrong(mesh: Mesh) -> int:
	var arr := mesh.surface_get_arrays(0)
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var out := 0
	for i in range(0, idx.size(), 3):
		var face := (v[idx[i + 2]] - v[idx[i]]).cross(v[idx[i + 1]] - v[idx[i]])
		if face.dot(n[idx[i]] + n[idx[i + 1]] + n[idx[i + 2]]) < 0.0:
			out += 1
	return out


## The story gate of data/unlocks.json passed: this file tests the rest.
func _story_done(p: Profile, level: int) -> void:
	p.level = maxi(p.level, level)
	for ch: Dictionary in Campaign.config().chapters:
		for e: Dictionary in ch.events:
			p.campaign.stars[e.id] = Campaign.CLEARED


func test_a_car_keeps_its_rim_and_shows_its_tyre_type() -> void:
	var p := Profile.new_game(1)
	_story_done(p, 24)
	Paint.set_rim(p, 1, 3, 2)
	assert_eq(Paint.wheels_of(p, 1), {"rim": 3, "color": 2, "tyre": "street"})
