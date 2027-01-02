extends GutTest
## Roster cars use their GLB: every id resolves, faces -Z, has the metas callers rely on and owns its materials.

var _models: Dictionary = JsonData.load_file("res://data/car_models.json")


func _car(id: int, color: Variant = null) -> Node3D:
	return autofree(CarModels.instance_for(id, _models, color))


func _mat(node: Node3D, surface: int) -> StandardMaterial3D:
	return (node.get_child(0) as MeshInstance3D).get_surface_override_material(surface) as StandardMaterial3D


func test_all_roster_ids_use_a_glb_facing_minus_z() -> void:
	for id: int in Config.roster.map(func(c: CarStats) -> int: return c.id):
		assert_ne(CarGlb.path_for(id), "", "car %d has no GLB" % id)
		var node := _car(id)
		var mesh := (node.get_child(0) as MeshInstance3D).mesh
		assert_eq(mesh.get_surface_count(), 4, "car %d surfaces" % id)
		var tail: PackedVector3Array = mesh.surface_get_arrays(CarGlb.TAIL)[Mesh.ARRAY_VERTEX]
		var z_sum := 0.0
		for v in tail:
			z_sum += v.z
		assert_gt(z_sum / tail.size(), 0.0, "car %d faces -Z (tail lamps behind)" % id)
		var axle_f := float(CarGlb.fit_for(id).axle_front)
		assert_lt(axle_f, 0.0, "car %d front axle" % id)
		for meta: String in ["tail_mat", "head_mat", "head_lamps", "length", "width", "roof_y", "tris"]:
			assert_true(node.has_meta(meta), "car %d meta %s" % [id, meta])
		var hl: Array = node.get_meta("head_lamps")
		assert_eq(hl.size(), 2, "car %d has left & right headlight bulbs" % id)
		assert_lt((hl[0] as Vector3).x, 0.0, "car %d left bulb x < 0" % id)
		assert_gt((hl[1] as Vector3).x, 0.0, "car %d right bulb x > 0" % id)
		for side_i in 2:
			var p := hl[side_i] as Vector3
			assert_lt(p.z, axle_f * node.scale.x, "car %d bulb %d ahead of front axle" % [id, side_i])
			assert_gt(p.y, 0.2, "car %d bulb %d above ground" % [id, side_i])
		var extra := 0   # badges and chrome name have their own cap (CAR-03)
		var body: Node = node.get_child(0)
		for part: String in ["Badges", "TrunkName"]:
			var mi := body.get_node_or_null(part) as MeshInstance3D
			if mi != null:
				extra += mi.mesh.get_faces().size() / 3
		assert_between(int(node.get_meta("tris")) - extra, 50, 2400, "car %d triangles" % id)
		assert_between(extra, 0 if TrunkName.name_of(id) == "" else 1, 1400, "car %d badge and name triangles" % id)


func test_specials_stay_on_the_kit() -> void:
	assert_eq(CarGlb.path_for(101), "")


func _paint_color(node: Node3D) -> Color:
	var mat := (node.get_child(0) as MeshInstance3D).get_surface_override_material(CarGlb.PAINT)
	if mat is ShaderMaterial:
		return (mat as ShaderMaterial).get_shader_parameter("albedo_color") as Color
	return (mat as StandardMaterial3D).albedo_color


func test_painting_one_instance_leaves_the_other_alone() -> void:
	var a := _car(1)
	var stock := _paint_color(a)
	var b := _car(1, Color.RED)
	assert_eq(_paint_color(b), Color.RED)
	assert_eq(_paint_color(a), stock)
	assert_ne(a.get_meta("tail_mat"), b.get_meta("tail_mat"))


func test_stripe_badge_and_kit_ride_on_the_body() -> void:
	var kit := {"id": "1_sport", "car": 1, "aero": null, "flares": null}
	var node: Node3D = autofree(CarModels.instance_for(1, _models, null, kit, Color.WHITE))
	assert_eq(node.get_child_count(), 4, "body, two front wheels, rear pair")
	var body := node.get_child(0)
	assert_eq(body.get_child_count(), 1, "the kit rides on the body; the stripe is paint")
	var paint := node.get_meta("paint_mat") as ShaderMaterial
	assert_true(paint.get_shader_parameter("stripe_enabled"))
	assert_eq(paint.get_shader_parameter("stripe_color"), Color.WHITE)


func test_the_lower_body_is_shaded() -> void:
	var mesh := (_car(1).get_child(0) as MeshInstance3D).mesh
	var arr := mesh.surface_get_arrays(CarGlb.PAINT)
	var low := 1.0
	var high := 0.0
	for c: Color in (arr[Mesh.ARRAY_COLOR] as PackedColorArray):
		low = minf(low, c.r)
		high = maxf(high, c.r)
	assert_lt(low, 0.5, "dark towards the road")
	assert_gt(high, 0.95, "open on top")


func test_wheels_are_split_and_on_the_right_side() -> void:
	for id: int in [1, 30, 69, 101]:
		var node := _car(id)
		var front: Array = node.get_meta("front_wheels")
		var left := front[0] as MeshInstance3D
		var right := front[1] as MeshInstance3D
		var rear := node.get_meta("rear_wheels") as MeshInstance3D
		assert_lt(left.position.x, 0.0, "car %d left wheel" % id)
		assert_gt(right.position.x, 0.0, "car %d right wheel" % id)
		assert_lt(left.position.z, 0.0, "car %d front wheels ahead" % id)
		assert_gt(rear.position.z, 0.0, "car %d rear wheels behind" % id)
		for w: MeshInstance3D in [left, right, rear]:
			var c := w.mesh.get_aabb().get_center()
			assert_almost_eq(Vector2(c.y, c.z).length(), 0.0, 0.03, "car %d %s spins about its axle" % [id, w.name])
