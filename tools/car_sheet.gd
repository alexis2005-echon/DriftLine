extends Node3D
## Dev tool: contact sheet of placeholder models. Run: godot --path . res://tools/car_sheet.tscn [-- kit=widebody] [ids=1,2] [yaw=145] [out=C:/x.png] [livery=1] [cols=3] [rim=2] [tyre=sport] [stripe=1]
## Without kit= it shows 10 stock cars; with kit=minimal, sport or widebody it shows 5 body shapes wearing that kit.

const IDS := [1, 2, 6, 26, 46, 64, 44, 69, 43, 12]
const BASE_IDS := [6, 1, 2, 26, 46]   # hatch, sedan, coupe, suv, supercar


func _ready() -> void:
	var level := ""
	var yaw := -35.0
	var out := ""   # save one picture here and quit (needs a real renderer)
	var livery := false   # each car in its signature livery
	var cols := 3
	var wheels := {"rim": 0, "color": 2, "tyre": ""}
	var stripe := Color.TRANSPARENT
	for a in OS.get_cmdline_user_args():
		if a.begins_with("kit="):
			level = a.substr(4)
		elif a.begins_with("yaw="):
			yaw = float(a.substr(4))
		elif a.begins_with("out="):
			out = a.substr(4)
		elif a.begins_with("livery="):
			livery = true
		elif a.begins_with("rim="):
			wheels.rim = int(a.substr(4))
		elif a.begins_with("tyre="):
			wheels.tyre = a.substr(5)
		elif a.begins_with("stripe="):
			stripe = Color.WHITE
		elif a.begins_with("cols="):
			cols = int(a.substr(5))
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.2, 0.24, 0.3)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.8, 0.85, 0.95)
	env.ambient_light_energy = 0.5
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	add_child(sun)
	var ids: Array = BASE_IDS if level != "" else IDS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("ids="):
			ids = []
			for s in a.substr(4).split(","):
				ids.append(int(s))
	for i in ids.size():
		var id: int = ids[i]
		var c := Config.car(id)
		var kit: Dictionary = Config.kits_by_id.get("%d_%s" % [id, level], {})
		var row := Liveries.signature(id) if livery else {}
		var m := CarModels.instance_for(id, Config.car_models, null if row.is_empty() else Color.html(str(row.color)), kit,
			stripe, Liveries.decals_of(row))
		WheelStyle.apply(m, wheels)
		if not row.is_empty():
			CarGlb.apply_finish(m, Liveries.look(row))
		m.position = Vector3((i % cols - (cols - 1) * 0.5) * 5.6, 0, (i / cols - 0.5) * 6.0)
		m.rotation_degrees.y = yaw
		add_child(m)
	var cam := Camera3D.new()
	cam.fov = 48
	cam.position = Vector3(0, 30, 24)
	add_child(cam)
	cam.look_at(Vector3(0, 0, 0), Vector3.UP)
	if out != "":
		var rows := (ids.size() + cols - 1) / cols
		var far := maxf(cols * 5.6, rows * 8.0)
		var mid := (rows * 0.5 - 1.0) * 6.0
		cam.position = Vector3(0, far * 0.72, far * 0.62 + mid)
		cam.look_at(Vector3(0, 0, mid), Vector3.UP)
		for i in 30:
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out)
		get_tree().quit()
