extends GutTest
## Verifies the 16 reworked traf_* traffic GLB models, VehicleModels loading/fallback,
## decal metadata, and removal of the retired jeepney kind from data/, scripts/, and tools/.

const EXPECTED_TRAF := [
	"traf_hatchA", "traf_hatchB",
	"traf_sedanA", "traf_sedanB", "traf_sedanC", "traf_sedanD",
	"traf_suvA", "traf_suvB",
	"traf_vanA", "traf_vanB", "traf_cargoVan",
	"traf_truckA", "traf_truckB",
	"traf_bus", "traf_forklift", "traf_container_truck",
]

const EXPECTED_SHAPES := [
	"dent_front", "dent_rear", "dent_left", "dent_right",
	"dent_roof", "crumple_front", "crumple_rear",
]


func _scan_dir_for_word(dir_path: String, word: String, hits: Array[String]) -> void:
	var d := DirAccess.open(dir_path)
	if d == null:
		return
	d.list_dir_begin()
	var fn := d.get_next()
	while fn != "":
		if not fn.begins_with("."):
			var full := dir_path.path_join(fn)
			if d.current_is_dir():
				if fn != "__pycache__":
					_scan_dir_for_word(full, word, hits)
			elif fn.ends_with(".gd") or fn.ends_with(".json") or fn.ends_with(".py"):
				var txt := FileAccess.get_file_as_string(full)
				if txt.to_lower().contains(word):
					hits.append(full)
		fn = d.get_next()
	d.list_dir_end()


func test_every_traffic_kind_has_glb_on_disk() -> void:
	var cfg := JsonData.load_file("res://data/traffic.json")
	var kinds: Dictionary = cfg.get("kinds", {})
	assert_false(kinds.is_empty(), "data/traffic.json has kinds")
	for k: String in EXPECTED_TRAF:
		assert_true(kinds.has(k), "data/traffic.json defines %s" % k)
	for k: String in kinds:
		if k == "semi_truck" or k == "pickup":
			continue
		var p := VehicleModels.traf_glb_path(k)
		assert_ne(p, "", "kind %s maps to a traf_ GLB" % k)
		assert_true(FileAccess.file_exists(p), "GLB exists on disk for %s at %s" % [k, p])


func test_every_traf_glb_loads_with_metadata_and_blend_shapes() -> void:
	for k: String in EXPECTED_TRAF:
		var node := VehicleModels.instance(k, Color(0.75, 0.25, 0.2))
		assert_not_null(node, "%s instances cleanly" % k)
		assert_true(node.get_meta("body", null) is Node3D, "%s has body meta" % k)
		assert_true(node.get_meta("tail_mat", null) is StandardMaterial3D, "%s has tail_mat" % k)
		assert_true(node.get_meta("head_mat", null) is ShaderMaterial, "%s has head_mat" % k)
		assert_eq((node.get_meta("head_lamps", []) as Array).size(), 2, "%s has 2 head_lamps" % k)
		assert_eq((node.get_meta("front_wheels", []) as Array).size(), 2, "%s has 2 front_wheels" % k)
		assert_not_null(node.get_meta("rear_wheels", null), "%s has rear_wheels" % k)
		assert_eq((node.get_meta("blinkers", []) as Array).size(), 2, "%s has 2 blinkers" % k)
		assert_gt(float(node.get_meta("wheel_r", 0.0)), 0.15, "%s wheel_r > 0.15" % k)
		assert_gt(float(node.get_meta("length", 0.0)), 2.5, "%s length > 2.5" % k)
		assert_gt(float(node.get_meta("width", 0.0)), 0.9, "%s width > 0.9" % k)
		assert_gt(float(node.get_meta("roof_y", 0.0)), 1.0, "%s roof_y > 1.0" % k)

		var body_mi := node.get_meta("body_mesh", null) as MeshInstance3D
		assert_not_null(body_mi, "%s has Body MeshInstance3D" % k)
		if body_mi != null:
			for sh: String in EXPECTED_SHAPES:
				assert_ne(body_mi.find_blend_shape_by_name(sh), -1, "%s has blend shape %s" % [k, sh])

		if k == "traf_truckB":
			assert_not_null(node.find_child("MountedSedan", true, false), "traf_truckB has MountedSedan node")
		if k == "traf_container_truck":
			assert_not_null(node.get_meta("load", null), "traf_container_truck has Load meta")
		autofree(node)


func test_decal_json_and_atlases_exist() -> void:
	assert_true(FileAccess.file_exists("res://data/traffic_decals.json"), "data/traffic_decals.json exists")
	var dec := JsonData.load_file("res://data/traffic_decals.json")
	var kinds: Dictionary = dec.get("kinds", {})
	for k: String in EXPECTED_TRAF:
		assert_true(kinds.has(k), "traffic_decals.json has %s" % k)
		var entry: Dictionary = kinds[k]
		var atlas := str(entry.get("atlas", ""))
		assert_true(FileAccess.file_exists(atlas), "decal atlas exists: %s" % atlas)
		assert_gt((entry.get("slots", []) as Array).size(), 5, "%s has decal slots" % k)


func test_jeepney_removed_from_data_scripts_and_tools() -> void:
	var hits: Array[String] = []
	for root_dir: String in ["res://data", "res://scripts", "res://tools"]:
		_scan_dir_for_word(root_dir, "jeepney", hits)
	assert_eq(hits.size(), 0, "no retired kind references remain: %s" % str(hits))


func test_missing_traf_glb_uses_procedural_fallback() -> void:
	var node := VehicleModels.instance("traf_nonexistent_fallback_test", Color.CYAN)
	assert_engine_error("missing traffic GLB")
	assert_not_null(node, "missing traf_ GLB falls back without crashing")
	assert_true(node.get_meta("body", null) is Node3D, "fallback has body meta")
	assert_gt(float(node.get_meta("length", 0.0)), 2.0, "fallback has valid length")
	autofree(node)
	# Calling a second time must not push a second warning (warn once per path)
	var node2 := VehicleModels.instance("traf_nonexistent_fallback_test", Color.CYAN)
	assert_not_null(node2, "second fallback call succeeds")
	autofree(node2)
