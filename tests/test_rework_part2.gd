extends GutTest
## REWORK Part 2: budgets in the quality presets and the objects that obey them.


func after_each() -> void:
	GameState.profile.settings["quality"] = "medium"
	Prefs.apply_config()


func _use(quality: String) -> Dictionary:
	GameState.profile.settings["quality"] = quality
	Prefs.apply_config()
	return Config.physics.perf


func test_each_preset_carries_its_budgets() -> void:
	var want := {
		"low": [0.6, 100, 120000, 220.0, 40.0, 40.0, 40, 0.0, 0, false],
		"medium": [0.75, 150, 250000, 350.0, 70.0, 60.0, 90, 0.5, 0, false],
		"high": [0.9, 200, 400000, 500.0, 120.0, 90.0, 160, 1.0, 1, true],
	}
	var keys := ["render_scale", "max_draw_calls", "max_tris", "scenery_m", "container_detail_m", "opponent_detail_m", "smoke_total", "grass_density", "rival_lamps", "chopper_beam"]
	for q: String in want:
		var perf := _use(q)
		for i in keys.size():
			assert_eq(perf[keys[i]], want[q][i], "%s %s" % [q, keys[i]])
	assert_false(bool(_use("medium").shadows))
	assert_true(bool(_use("high").shadows))


func test_view_distance_is_given_to_what_has_none() -> void:
	var root := Node3D.new()
	add_child_autofree(root)
	var bare := MeshInstance3D.new()
	bare.mesh = BoxMesh.new()
	root.add_child(bare)
	var set_already := MeshInstance3D.new()
	set_already.mesh = BoxMesh.new()
	set_already.visibility_range_end = 40.0
	root.add_child(set_already)
	assert_eq(ViewRanges.apply(root, 220.0), 1)
	assert_almost_eq(bare.visibility_range_end, 220.0 + Vector3.ONE.length() * 0.5, 0.01)
	assert_eq(set_already.visibility_range_end, 40.0)


func test_far_stacks_in_a_row_become_one_block() -> void:
	var items: Array = []
	for i in 3:
		items.append({"t": Transform3D(Basis.IDENTITY, Vector3(i * PortBuilder.SIZE.x, 1.3, 0.0)), "c": Color.RED})
	items.append({"t": Transform3D(Basis.IDENTITY, Vector3(100.0, 1.3, 0.0)), "c": Color.RED})
	var out := PortBuilder.merge_far(items)
	assert_eq(out.size(), 2)
	var widest := 0.0
	for it: Dictionary in out:
		widest = maxf(widest, (it.t as Transform3D).basis.x.length())
	assert_almost_eq(widest, 3.0, 0.01)


func test_helicopter_light_is_painted_below_high() -> void:
	for q in ["low", "medium", "high"]:
		_use(q)
		var heli := Chopper.new()
		add_child_autofree(heli)
		heli.pose(Vector3(0, 30, 0), Vector3(5, 0, 5), 1.0, 0.0)
		assert_eq(heli._light.visible, q == "high", q + " spot light")
		assert_eq(heli._beam.visible, q == "high", q + " beam")
		assert_true(heli._pool.visible, q + " painted circle")


func test_high_shadows_reach_60_m() -> void:
	_use("high")
	var p := EnvPreset.for_quality(EnvPreset.get_preset(EnvPreset.load_config(), "city", false), Config.physics.perf)
	var built := WorldEnv.build(p)
	assert_eq((built.sun as DirectionalLight3D).directional_shadow_max_distance, 60.0)
	built.sun.free()


func test_step_effects_halve_effects_and_drop_extras() -> void:
	var rules: Dictionary = Prefs.cfg().step_down
	var grass := MeshInstance3D.new()
	grass.add_to_group("grass")
	add_child_autofree(grass)
	var far := MeshInstance3D.new()
	far.visibility_range_end = 300.0
	far.add_to_group("far_scenery")
	add_child_autofree(far)
	_use("medium")
	var step := StepDown.new(rules, 0.75, 60)
	step.level = StepDown.EXTRAS
	step.scale = 0.5
	step.far = 0.7
	var vp := SubViewport.new()
	add_child_autofree(vp)
	StepEffects.apply(step, rules, vp, get_tree(), [], [])
	assert_almost_eq(vp.scaling_3d_scale, 0.5, 0.001)
	assert_false(grass.visible)
	assert_almost_eq(far.visibility_range_end, 210.0, 0.01)
	assert_eq(float(Config.physics.perf.glow_mult), 0.0)
	step.level = 0
	step.scale = 0.75
	step.far = 1.0
	StepEffects.apply(step, rules, vp, get_tree(), [], [])
	assert_true(grass.visible)
	assert_almost_eq(far.visibility_range_end, 300.0, 0.01)
	assert_gt(float(Config.physics.perf.glow_mult), 0.0)


func test_30_fps_is_only_offered() -> void:
	var before := int(Prefs.get_s("fps_cap"))
	var offer := Fps30Offer.new()
	add_child_autofree(offer)
	assert_eq(offer.find_children("*", "Button", true, false).size(), 2)
	assert_eq(int(Prefs.get_s("fps_cap")), before)
