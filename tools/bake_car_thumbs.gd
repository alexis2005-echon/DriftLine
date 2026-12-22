extends Node
## UI-14: renders every roster car once to assets/ui/cars/<id>.webp (480x300, transparent, default paint).
## Needs a real renderer (not --headless):
##   godot --path . res://tools/bake_car_thumbs.tscn
## then reimport once: godot --headless --path . --import

const OUT := "res://assets/ui/cars"


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("bake_car_thumbs needs a real renderer: run it without --headless")
		get_tree().quit(1)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var done := 0
	var first: CarStats = Config.roster[0]   # warm-up: the first frames after start-up can come out half built
	var warm := ArtCard.car_viewport(CarModels.instance_for(first.id, Config.car_models, first.display_name), ArtCard.THUMB_PX)
	warm.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(warm)
	for i in 30:
		await RenderingServer.frame_post_draw
	warm.queue_free()
	for c: CarStats in Config.roster:
		var vp := ArtCard.car_viewport(CarModels.instance_for(c.id, Config.car_models, c.display_name), ArtCard.THUMB_PX)
		add_child(vp)
		for i in 3:
			await RenderingServer.frame_post_draw
		var err := vp.get_texture().get_image().save_webp("%s/%d.webp" % [OUT, c.id], true, 0.9)
		if err != OK:
			push_error("car %d: save failed (%d)" % [c.id, err])
		else:
			done += 1
		vp.queue_free()
	print("baked %d/%d thumbnails into %s" % [done, Config.roster.size(), OUT])
	get_tree().quit(0 if done == Config.roster.size() else 1)
