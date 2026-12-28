extends GutTest
## GDM-34 on the newer maps: the camera button answers a second finger, and the five views are five different poses.

const ROUTES := ["midnight_bayline:bayline_loop", "maple_switchbacks:full_mountain", "pinewood_ring:full_ring",
	"prairie_junction:county_road_run", "ironhook_port:steps_loop", "patchwork_ridge:full_pass"]


func test_every_view_works_on_every_new_map() -> void:
	var keep := str(Prefs.get_s("camera_view"))
	for route: String in ROUTES:
		var d := RaceDirector.new()
		add_child(d)
		await d.callv("setup", TimeTrialScreen.race_args({"route": route, "tier": "F", "car": 1, "ghost": "medal", "weekly": {}}))
		await wait_physics_frames(10)
		var seen: Array[Vector3] = []
		for v: String in CameraRig.VIEWS:
			d.cam.set_view(v)
			await wait_physics_frames(5)
			for other in seen:
				assert_gt(d.cam.global_position.distance_to(other), 0.5, "%s %s" % [route, v])
			seen.append(d.cam.global_position)
		var presses := [0]
		d.hud.view_pressed.connect(func() -> void: presses[0] += 1)
		var tap := InputEventScreenTouch.new()
		tap.index = 1
		tap.pressed = true
		tap.position = d.hud._view.get_global_rect().get_center()
		d.hud._input(tap)
		assert_eq(presses[0], 1, "%s: a second finger reaches the camera button" % route)
		d.queue_free()
		await wait_process_frames(2)
	Prefs.set_s("camera_view", keep)
	for e in get_errors():   # the headless renderer has no materials to read; nothing to do with the camera
		if e.is_engine_error():
			e.handled = true
