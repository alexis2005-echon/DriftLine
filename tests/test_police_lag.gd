extends GutTest
## Police lag, step 2: nothing is built mid-race, and the fixes for popping and jagged edges.


func _car(player: bool, car_id: int = 1) -> CarController:
	var t := Track.new()
	add_child_autofree(t)
	t.load_from(Config.track_data("city:downtown_loop"), false, false)
	var c := CarController.new()
	add_child_autofree(c)
	c.setup(t, car_id, player)
	return c


func test_crash_and_gutter_effects_are_built_with_the_car() -> void:
	var c := _car(true)
	assert_not_null(c._bumper)
	assert_not_null(c._hurt_smoke)
	assert_not_null(c._scrape)
	for n: Node3D in [c._bumper, c._hurt_smoke, c._scrape]:
		assert_false(n.visible, "no draw call until it is needed")
	var nodes := c.find_children("*", "", true, false).size()
	c.sim.health = CarHealth.new(20.0)
	c._tick_damage(0.1)
	c.sim.place(c.model.pos, 0.0)
	c.model.vel = Vector2(20, 0)
	c._tick_gutter(1.0, 0.1)
	assert_eq(c.find_children("*", "", true, false).size(), nodes, "no node made mid-race")
	assert_true(c._bumper.visible and c._hurt_smoke.visible and c._scrape.visible)


func test_warm_up_runs_the_emitters_and_puts_them_away() -> void:
	var c := _car(true)
	c.warm_up(true)
	assert_true(c._hurt_smoke.emitting and c._hurt_smoke.visible and c._bumper.visible)
	c.warm_up(false)
	assert_false(c._hurt_smoke.emitting or c._hurt_smoke.visible or c._bumper.visible or c._scrape.visible)


func test_small_parts_stop_drawing_far_off() -> void:
	var named: Array = Config.roster.filter(func(r: CarStats) -> bool: return r.trunk_name)   # badges are hidden: a chrome name is the part left
	var c := _car(false, (named[0] as CarStats).id)
	for m: MeshInstance3D in c._extras:
		assert_eq(m.visibility_range_end, CarController.SMALL_PARTS_M)
	assert_gt(c._extras.size(), 0)


func test_hud_mesh_batches_lines_and_rects() -> void:
	var m := HudMesh.new()
	m.line(PackedVector2Array([Vector2.ZERO, Vector2(10, 0), Vector2(10, 10)]), Color.WHITE, 4.0)
	m.rect(Rect2(0, 0, 4, 4), Color.RED)
	assert_eq(m._v.size(), 3 * 4 + 4)
	assert_eq(m._i.size(), 2 * 3 * 6 + 6)


func test_far_scenery_shortens_in_small_steps_and_the_fog_follows() -> void:
	var rules: Dictionary = Prefs.cfg().step_down
	var step := StepDown.new(rules, 0.6, 60)
	var fars: Array[float] = [1.0]
	for i in 600:
		step.tick(1.0 / 30.0)
		if not is_equal_approx(step.far, fars[-1]):
			fars.append(step.far)
	for i in range(1, fars.size()):
		assert_lt(fars[i - 1] - fars[i], 0.0501, "no jump")
	assert_almost_eq(fars[-1], 0.7, 0.001)
	assert_eq(step.level, StepDown.EXTRAS)
	step.level = StepDown.SCENERY
	StepEffects.apply(step, rules, get_viewport(), get_tree(), [], [])
	var p := EnvPreset.for_quality(EnvPreset.get_preset(EnvPreset.load_config(), "city", false), Config.physics.perf)
	assert_lt(float(p.fog["end"]), float(Prefs.quality().scenery_m) * 0.7 + 0.01)
	Prefs.apply_config()


func test_far_prop_boxes_have_a_fixed_box_and_own_the_near_kits() -> void:
	var t := Track.new()
	add_child_autofree(t)
	await t.load_from(Config.track_data("city:downtown_loop"), true, true)
	var boxes := t.world_root.find_children("PropsFar*", "MultiMeshInstance3D", false, false)
	assert_gt(boxes.size(), 0)
	for b: MultiMeshInstance3D in boxes:
		assert_true(b.custom_aabb.has_volume() and b.visibility_range_begin_margin > 0.0)
	for k: MultiMeshInstance3D in t.world_root.find_children("Props_*", "MultiMeshInstance3D", false, false):
		assert_false(k.visibility_parent.is_empty())


func test_lod_pairs_have_margins_and_nothing_solid_stops_short_of_the_fog() -> void:
	var near := MeshInstance3D.new()
	near.visibility_range_begin = 110.0
	near.visibility_range_end = 350.0
	ViewRanges.hysteresis(near)
	assert_gt(near.visibility_range_begin_margin, 0.0)
	assert_gt(near.visibility_range_end_margin, 0.0)
	near.free()
	for q: String in ["low", "medium", "high"]:
		var preset: Dictionary = Prefs.cfg().quality[q]
		assert_eq(float(preset.parked_m), float(preset.scenery_m), q + " parked cars")


func test_chunks_under_a_road_are_known() -> void:
	var t := Track.new()
	add_child_autofree(t)
	t.load_from(Config.track_data("city:downtown_loop"), false, false)
	var keys := MapBuilder.road_chunk_keys(t.world_roads, 64.0, t.road_width)
	for p: Vector2 in t.world_roads[0].points:
		assert_true(keys.has(Vector2i(floori(p.x / 64.0), floori(p.y / 64.0))))


func test_anti_aliasing_follows_the_preset_and_the_toggle_and_no_step_touches_it() -> void:
	for q: String in ["low", "medium", "high"]:
		assert_eq(int(Prefs.cfg().quality[q].msaa), 2, q)
	GameState.profile.settings["antialiasing"] = true
	Prefs.apply_config()
	assert_eq(get_viewport().msaa_3d, Viewport.MSAA_2X)
	var rules: Dictionary = Prefs.cfg().step_down
	var step := StepDown.new(rules, 0.6, 60)
	for i in 600:
		step.tick(1.0 / 30.0)
	StepEffects.apply(step, rules, get_viewport(), get_tree(), [], [])
	assert_eq(get_viewport().msaa_3d, Viewport.MSAA_2X)
	GameState.profile.settings["antialiasing"] = false
	Prefs.apply_config()
	assert_eq(get_viewport().msaa_3d, Viewport.MSAA_DISABLED)
	GameState.profile.settings["antialiasing"] = true
	Prefs.apply_config()
