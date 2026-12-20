extends Node3D
## Phase 1 vertical slice: test loop + Tsubame + swipe steering + debug overlay.

@export var car_id := "tsubame"
@export var track_id := "test_oval"


func _ready() -> void:
	_setup_world()

	var track := Track.new()
	add_child(track)
	track.load_from(Config.track_data(track_id))

	var swipe := SwipeInput.new()
	add_child(swipe)

	var car := CarController.new()
	add_child(car)
	car.setup(track, swipe, car_id)

	var cam := CameraRig.new()
	add_child(cam)
	cam.target = car
	cam.apply_config(Config.physics.get("camera", {}))

	var hud := DebugOverlay.new()
	add_child(hud)
	hud.car = car
	hud.swipe = swipe
	hud.reset_pressed.connect(func() -> void:
		car.reset_to_start()
		cam.apply_config(Config.physics.get("camera", {})))

	print("DRIFTLINE: track %d samples, %.0f m, min radius %.1f m" % [track.count, track.length, track.min_radius()])


func _setup_world() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.62, 0.78, 0.92)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.80, 0.90)
	env.ambient_light_energy = 0.4
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.92, 0.78)
	sun.light_energy = 0.8
	sun.shadow_enabled = false  # perf first; one soft shadow light is a later polish step
	sun.rotation_degrees = Vector3(-55.0, 35.0, 0.0)
	add_child(sun)
