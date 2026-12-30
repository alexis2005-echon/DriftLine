extends GutTest
## The rear-view mirror: where it looks from, that it stops with the HUD, and that a car seen only in it stays seen.


func test_it_looks_back_over_the_tail() -> void:
	for yaw: float in [0.0, 1.2, -2.5]:
		var car := Transform3D(Basis(Vector3.UP, yaw), Vector3(10, 2, -5))
		var eye := RearMirror.eye(car, 4.4, 1.3)
		assert_gt((-eye.basis.z).dot(car.basis.z), 0.99, "the view is the opposite of the car's nose")
		var cut := eye.origin - eye.basis.z * RearMirror.LENS_M
		assert_gt((cut - car.origin).dot(car.basis.z), 2.2, "it starts behind the bumper, so the car is not in its own mirror")
		assert_gt(eye.basis.y.dot(Vector3.UP), 0.99, "the right way up")


func test_the_glass_is_mirrored_and_inside_its_frame() -> void:
	var m := RearMirror.new()
	autofree(m)
	assert_eq(m._glass.size(), m._uv.size())
	for i in m._glass.size():
		assert_true(Rect2(Vector2.ZERO, RearMirror.SIZE).has_point(m._glass[i]))
		assert_almost_eq(m._uv[i].x, 1.0 - m._glass[i].x / RearMirror.SIZE.x, 0.0001, "left and right are swapped")


func test_it_draws_only_while_the_hud_shows() -> void:
	var hud := RaceHud.new()
	add_child_autofree(hud)
	var car := CarController.new()
	add_child_autofree(car)
	hud._mirror.car = car
	hud.visible = false
	hud._mirror._process(1.0)
	assert_false(hud._mirror._drawn, "hidden: a replay, a film or photo mode")
	hud.visible = true
	hud._mirror._process(1.0)
	assert_true(hud._mirror._drawn)
	assert_almost_eq(hud._mirror._cam.far - RearMirror.LENS_M, float(Config.physics.perf.mirror_far_m), 0.01)


func test_every_quality_has_a_mirror_budget() -> void:
	for q: String in ["low", "medium", "high"]:
		var p := Settings.quality(q, Config.settings)
		assert_between(float(p.mirror_hz), 10.0, 30.0, q)
		assert_true(p.has("mirror_far_m") and p.has("mirror_scale"), q)
