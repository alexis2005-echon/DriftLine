extends GutTest
## GDM-01 chase camera: where the car sits on screen, ground clearance, nothing solid between camera and car, name tags,
## and the near fades that keep other cars and their beams off the view.

const SIZE := Vector2i(2340, 1080)


func _cfg() -> Dictionary:
	return Config.physics.camera


func _flat(_p: Vector2) -> float:
	return 0.0


## Screen height (0 top .. 1 bottom) of a world point for a camera at `eye` looking at `aim`.
func _screen_y(eye: Vector3, aim: Vector3, point: Vector3) -> float:
	var vp := SubViewport.new()
	vp.size = SIZE
	add_child_autofree(vp)
	var cam := Camera3D.new()
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cam.fov = float(_cfg().fov)
	vp.add_child(cam)
	cam.current = true
	cam.look_at_from_position(eye, aim, Vector3.UP)
	return cam.unproject_position(point).y / SIZE.y


func test_the_tested_starting_values_are_in_use() -> void:
	var c := _cfg()
	assert_eq([c.back_m, c.height_m, c.fov, c.look_ahead_min_m, c.look_ahead_max_m, c.near, c.height_gain_at_top],
		[10.0, 4.6, 46.0, 8.0, 11.0, 0.3, 0.0])


func test_the_car_sits_about_60_percent_down_the_screen_at_any_speed() -> void:
	for frac: float in [0.0, 0.5, 1.0]:
		var p := CameraRig.pose(Vector3.ZERO, 0.0, frac, 0.0, _cfg())
		var y := _screen_y(p[0], p[1], Vector3(0, 0.7, 0))
		assert_between(y, 0.53, 0.65, "frac %.1f" % frac)
		var rear := _screen_y(p[0], p[1], Vector3(0, 0.3, 2.2))
		assert_lt(rear, 0.79, "the rear bumper stays above the speed gauge")


func test_open_ground_needs_no_pull() -> void:
	assert_eq(CameraRig.pull_for(Vector3.ZERO, 0.0, 0.0, _cfg(), _flat), 0.0)


func test_a_wall_behind_the_car_moves_the_camera_closer_or_higher() -> void:
	var wall := func(p: Vector2) -> float: return 14.0 if p.y > 5.0 and p.y < 9.0 else 0.0   # a building just behind
	var car := Vector3.ZERO
	var free := CameraRig.pose(car, 0.0, 0.0, 0.0, _cfg())
	assert_false(CameraRig.sees(free[0], car, wall, _cfg()), "the usual spot is hidden")
	var pull := CameraRig.pull_for(car, 0.0, 0.0, _cfg(), wall)
	assert_gt(pull, 0.0)
	var p := CameraRig.pose(car, 0.0, 0.0, pull, _cfg())
	assert_true(CameraRig.sees(p[0], car, wall, _cfg()), "the car shows again")
	assert_between(_screen_y(p[0], p[1], Vector3(0, 0.7, 0)), 0.4, 0.68, "and stays clear of the gauge")


func test_the_camera_stays_above_the_ground_under_it() -> void:
	var hill := func(p: Vector2) -> float: return maxf(p.y - 2.0, 0.0) * 0.9   # the road drops away from a hill behind
	var p := CameraRig.pose(Vector3.ZERO, 0.0, 0.0, 0.0, _cfg())
	var eye := CameraRig.clear_of_ground(p[0], hill, _cfg())
	assert_gte(eye.y, float(hill.call(Vector2(eye.x, eye.z))) + 2.5 - 0.001)


func test_name_tags_hide_behind_or_far_and_fade_at_the_edges() -> void:
	var view := Vector2(SIZE)
	var mid := view * 0.5
	assert_eq(CarController.tag_alpha(-1.0, 10.0, mid, view), 0.0, "behind the player")
	assert_eq(CarController.tag_alpha(5.0, 61.0, mid, view), 0.0, "more than 60 m ahead")
	assert_eq(CarController.tag_alpha(5.0, 30.0, mid, view), 1.0)
	var edge := CarController.tag_alpha(5.0, 30.0, Vector2(130, 500), view)
	assert_between(edge, 0.05, 0.95, "fading near the edge")
	assert_eq(CarController.tag_alpha(5.0, 30.0, Vector2(-5, 500), view), 0.0)


func test_a_tag_keeps_its_small_screen_size_at_any_field_of_view() -> void:
	var race := CarController.tag_pixel_size(62.0)
	assert_almost_eq(race * 40.0 / (2.0 * tan(deg_to_rad(31.0))) * SIZE.y, 38.0, 8.0, "about 38 px of text on a 1080 px tall screen")
	assert_almost_eq(CarController.tag_pixel_size(20.0) / tan(deg_to_rad(10.0)), race / tan(deg_to_rad(31.0)), 0.000001)


## The headlight pool mesh (CarController._pair_mesh) prints "!begun" engine errors for every car built. That code is
## older than this file and not what it tests.
func _ignore_headlight_pool_errors() -> void:
	for e: Variant in get_errors():
		if e.contains_text("begun"):
			e.handled = true


func test_rival_cars_fade_near_the_camera_and_the_player_does_not() -> void:
	var track := Track.new()
	add_child_autofree(track)
	track.load_from(Config.track_data("city:downtown_loop"), false, false)
	var cars: Array[CarController] = []
	for is_player: bool in [true, false]:
		var c := CarController.new()
		add_child_autofree(c)
		c.setup(track, 1, is_player)
		cars.append(c)
	var mode := func(c: CarController) -> int:
		for m: MeshInstance3D in c._body_meshes:
			var mat := m.get_active_material(0) as BaseMaterial3D
			if mat != null:
				return mat.distance_fade_mode
		return -1
	var shader_fade := func(c: CarController) -> Vector2:   # the paint and trim shaders dither with an instance uniform
		for m: MeshInstance3D in c._body_meshes:
			for s in m.mesh.get_surface_count():
				var raw := m.get_active_material(s)
				if raw is ShaderMaterial and (raw as ShaderMaterial).shader.code.contains("instance uniform vec2 cam_fade"):
					var v: Variant = m.get_instance_shader_parameter("cam_fade")
					return v if v is Vector2 else Vector2.ZERO   # never set = off
		return Vector2(-1.0, -1.0)   # no painted body found
	assert_eq(shader_fade.call(cars[0]), Vector2.ZERO, "the player never fades")
	assert_eq(mode.call(cars[1]), BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER, "the far mesh of a rival dithers")
	assert_gt((shader_fade.call(cars[1]) as Vector2).y, 0.0, "a rival's painted body dithers too")
	cars[1].set_camera_fade(false)
	assert_eq(mode.call(cars[1]), BaseMaterial3D.DISTANCE_FADE_DISABLED, "replay cameras show every car")
	assert_eq(shader_fade.call(cars[1]), Vector2.ZERO)


func test_tyre_smoke_is_small_faint_and_fades_near_the_camera() -> void:
	var track := Track.new()
	add_child_autofree(track)
	track.load_from(Config.track_data("city:downtown_loop"), false, false)
	var c := CarController.new()
	add_child_autofree(c)
	c.setup(track, 1, true)
	var mat := (c._smoke.mesh as SphereMesh).material as StandardMaterial3D
	assert_lte(mat.albedo_color.a, 0.35)
	assert_eq(mat.distance_fade_mode, BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA)
	assert_lte(c._smoke.scale_amount_max, 0.8)


func test_headlights_originate_from_bulbs_and_toggle_cleanly() -> void:
	var track := Track.new()
	add_child_autofree(track)
	track.load_from(Config.track_data("city:downtown_loop"), false, false)
	var c := CarController.new()
	add_child_autofree(c)
	c.setup(track, 1, false)
	c.set_lights(true)
	c.tick_lights(1.0)
	var bulbs := c.head_lamps()
	assert_eq(bulbs.size(), 2, "left and right bulb origins")
	assert_eq(c.light_nodes.size(), 1, "single beam mesh (no floating cube lamps)")
	var beams: MeshInstance3D = c.light_nodes[0]
	assert_true(beams.visible, "beams are visible when lights are on")
	assert_almost_eq(float(c._head_mat.get_shader_parameter("amount")), 1.0, 0.001, "actual bulb surface glows when on")
	c.set_lights(false)
	c.tick_lights(1.0)
	assert_false(beams.visible, "beams hide when lights are off")
	assert_almost_eq(float(c._head_mat.get_shader_parameter("amount")), 0.0, 0.001, "actual bulb surface dims when off")


func test_blob_shadows_are_drawn_by_day_only() -> void:
	var keep := str(Prefs.get_s("quality"))
	Prefs.set_s("quality", "medium", false)   # High draws real shadows instead, so the player's own setting must not decide this
	var track := Track.new()
	add_child_autofree(track)
	track.load_from(Config.track_data("city:downtown_loop"), false, false)
	for night: bool in [false, true]:
		track.night = night
		var c := CarController.new()
		add_child_autofree(c)
		c.setup(track, 1, true)
		assert_eq(c._blob.visible, not night, "night %s" % night)
	Prefs.set_s("quality", keep, false)
