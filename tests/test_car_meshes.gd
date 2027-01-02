extends GutTest
## Verifies every exported car GLB under res://assets/cars/ has the 5 required
## nodes (Body, Wheel_FL, Wheel_FR, Wheel_RL, Wheel_RR) and <= 2400 total tris.

const REQUIRED_NODES: Array[String] = ["Body", "Wheel_FL", "Wheel_FR", "Wheel_RL", "Wheel_RR"]
const MAX_TOTAL_TRIS := 2400


func _collect_glbs(dir_path: String, out: Array[String]) -> void:
	var da := DirAccess.open(dir_path)
	if da == null:
		return
	da.list_dir_begin()
	var name := da.get_next()
	while name != "":
		if not name.begins_with("."):
			var full := dir_path.path_join(name)
			if da.current_is_dir():
				_collect_glbs(full, out)
			elif name.to_lower().ends_with(".glb"):
				out.append(full)
		name = da.get_next()
	da.list_dir_end()


func test_all_car_glbs_have_required_nodes_and_budget() -> void:
	var glbs: Array[String] = []
	_collect_glbs("res://assets/cars", glbs)
	glbs.sort()
	assert_gt(glbs.size(), 0, "Expected at least one car GLB under res://assets/cars/")
	for path: String in glbs:
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		var err := doc.append_from_file(ProjectSettings.globalize_path(path), state)
		assert_eq(err, OK, "%s should load cleanly via GLTFDocument" % path)
		if err != OK:
			continue
		var root := doc.generate_scene(state)
		var found: Array[String] = []
		var total_tris := 0
		for child in root.get_children():
			found.append(child.name)
			if child is MeshInstance3D:
				var mi := child as MeshInstance3D
				var m: Mesh = mi.mesh
				if m != null:
					for si in m.get_surface_count():
						var arr: Array = m.surface_get_arrays(si)
						var idx = arr[Mesh.ARRAY_INDEX]
						if idx != null and idx.size() > 0:
							total_tris += idx.size() / 3
						else:
							var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
							total_tris += verts.size() / 3
		for req: String in REQUIRED_NODES:
			assert_true(found.has(req), "%s missing node %s (found: %s)" % [path, req, str(found)])
		assert_lte(total_tris, MAX_TOTAL_TRIS, "%s total tris %d exceeds %d" % [path, total_tris, MAX_TOTAL_TRIS])
		root.free()
