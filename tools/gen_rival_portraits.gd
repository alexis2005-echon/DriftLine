extends Node
## GDM-27: renders the ten rivals (data/rivals.json) once to assets/rivals/<id>.webp. Needs a real renderer (not --headless):
##   godot --path . res://tools/gen_rival_portraits.tscn
## then reimport once: godot --headless --path . --import

const OUT := "res://assets/rivals"
const PX := 192


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	for d: Dictionary in Rivals.config().drivers:
		var s := DriverStage.new()
		s.still = true
		s.size = Vector2(PX, PX)
		s.face_yaw = -0.45
		add_child(s)
		s.show_look(DriverLook.checked(d.look))
		s.focus("hair", true, 0.62)
		var vp: SubViewport = s.find_children("*", "SubViewport", true, false)[0]
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		for i in 6:
			await RenderingServer.frame_post_draw
		var img := vp.get_texture().get_image()
		img.adjust_bcs(1.35, 1.0, 1.1)   # the garage light is dim for a small picture
		img.save_webp("%s/%s.webp" % [OUT, d.id], true, 0.9)
		s.queue_free()
	get_tree().quit()
