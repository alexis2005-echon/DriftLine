extends Node3D
## Dev tool: contact sheet of placeholder models. Run: godot --path . res://tools/car_sheet.tscn

const IDS := [1, 2, 6, 26, 46, 64, 44, 69, 43, 12]


func _ready() -> void:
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
	for i in IDS.size():
		var id: int = IDS[i]
		var c := Config.car(id)
		var m := CarModels.instance_for(id, Config.car_models, c.display_name, null, true)
		m.position = Vector3((i % 5 - 2) * 4.6, 0, (i / 5 - 0.5) * 9.0)
		m.rotation_degrees.y = -35
		add_child(m)
	var cam := Camera3D.new()
	cam.fov = 40
	cam.position = Vector3(0, 24, 20)
	add_child(cam)
	cam.look_at(Vector3(0, 0, 0), Vector3.UP)
