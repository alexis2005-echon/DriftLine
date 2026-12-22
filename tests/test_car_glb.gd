extends GutTest
## Roster cars use their GLB: every id resolves, faces -Z, has the metas callers rely on and owns its materials.

var _models: Dictionary = JsonData.load_file("res://data/car_models.json")


func _car(id: int, color: Variant = null) -> Node3D:
	return autofree(CarModels.instance_for(id, _models, "x", color))


func _mat(node: Node3D, surface: int) -> StandardMaterial3D:
	return (node.get_child(0) as MeshInstance3D).get_surface_override_material(surface) as StandardMaterial3D


func test_all_roster_ids_use_a_glb_facing_minus_z() -> void:
	for id in range(1, 70):
		assert_ne(CarGlb.path_for(id), "", "car %d has no GLB" % id)
		var node := _car(id)
		var mesh := (node.get_child(0) as MeshInstance3D).mesh
		assert_eq(mesh.get_surface_count(), 3, "car %d surfaces" % id)
		var tail: PackedVector3Array = mesh.surface_get_arrays(CarGlb.TAIL)[Mesh.ARRAY_VERTEX]
		var z_sum := 0.0
		for v in tail:
			z_sum += v.z
		assert_gt(z_sum / tail.size(), 0.0, "car %d faces -Z (tail lamps behind)" % id)
		assert_lt(float(CarGlb.fit_for(id).axle_front), 0.0, "car %d front axle" % id)
		for meta: String in ["tail_mat", "length", "width", "roof_y", "tris"]:
			assert_true(node.has_meta(meta), "car %d meta %s" % [id, meta])
		assert_between(int(node.get_meta("tris")), 50, 2000, "car %d triangles" % id)


func test_specials_stay_on_the_kit() -> void:
	assert_eq(CarGlb.path_for(101), "")


func test_painting_one_instance_leaves_the_other_alone() -> void:
	var a := _car(1)
	var stock := _mat(a, CarGlb.PAINT).albedo_color
	var b := _car(1, Color.RED)
	assert_eq(_mat(b, CarGlb.PAINT).albedo_color, Color.RED)
	assert_eq(_mat(a, CarGlb.PAINT).albedo_color, stock)
	assert_ne(a.get_meta("tail_mat"), b.get_meta("tail_mat"))


func test_stripe_and_kits_fit_the_glb() -> void:
	var kits := {"spoiler": {"family": "street"}}
	var node: Node3D = autofree(CarModels.instance_for(1, _models, "x", null, true, kits, Color.WHITE))
	assert_eq(node.get_child_count(), 4, "body, stripe, badge, spoiler")
	assert_gt((node.get_child(1) as MeshInstance3D).mesh.get_surface_count(), 0, "stripe has geometry")
