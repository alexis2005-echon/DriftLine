extends SceneTree
## Dev tool (ENV-03): bakes every prop kit in data/prop_kits.json to assets/props/<id>.res (small low-poly meshes with
## baked vertex colour and ambient occlusion) and prints the triangle table. Same pattern as gen_kits.gd and
## gen_car_models.gd. Exit code 1 if a kit is over its triangle cap.
## Run: godot --headless --path . --script res://tools/gen_props.gd

func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://assets/props"))
	var cap := PropKits.tri_cap()
	var bad := 0
	var total := 0
	for id: String in PropKits.ids():
		var b := PropKits.build(id)
		var tris: int = b.tris
		var err := ResourceSaver.save(b.mesh, "res://assets/props/%s.res" % id, ResourceSaver.FLAG_COMPRESS)
		print("%-18s %4d tris  %s" % [id, tris, "ok" if err == OK else error_string(err)])
		if tris >= cap or err != OK:
			bad += 1
		total += tris
	print("baked %d kits, %d triangles in total, %d problems" % [PropKits.ids().size(), total, bad])
	quit(1 if bad > 0 else 0)
