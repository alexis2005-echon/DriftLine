extends Node3D
## Dev tool: contact sheet of placeholder models. Run: godot --path . res://tools/car_sheet.tscn [-- kit=widebody] [ids=1,2]
## Without kit= it shows 10 stock cars; with kit=minimal, sport or widebody it shows 5 body shapes wearing that kit.

const IDS := [1, 2, 6, 26, 46, 64, 44, 69, 43, 12]
const BASE_IDS := [6, 1, 2, 26, 46]   # hatch, sedan, coupe, suv, supercar


func _ready() -> void:
	var level := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("kit="):
			level = a.substr(4)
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
		var m := CarModels.instance_for(id, Config.car_models, null, kit)
		var cols := 3
		m.position = Vector3((i % cols - 2) * 5.6, 0, (i / cols - 0.5) * 9.0)
		m.rotation_degrees.y = -35
		add_child(m)
	var cam := Camera3D.new()
	cam.fov = 48
	cam.position = Vector3(0, 30, 24)
	add_child(cam)
	cam.look_at(Vector3(0, 0, 0), Vector3.UP)
