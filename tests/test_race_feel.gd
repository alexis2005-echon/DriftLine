extends GutTest
## UI-02 gauge and HUD rules, UI-03 popups, ENV-07 game-feel timers (hit-stop, zoom, slow-motion, roll).

var _fb: Dictionary


func before_all() -> void:
	_fb = JsonData.load_file("res://data/feedback.json")


func after_each() -> void:
	UiTheme.reduced_motion = false
	Engine.time_scale = 1.0


# --- UI-03 popups ---------------------------------------------------------------------------------------

func test_drift_tiers_follow_the_banked_points() -> void:
	assert_eq(PopupPool.drift_tier(120.0, _fb.popups), "OK")
	assert_eq(PopupPool.drift_tier(299.0, _fb.popups), "OK")
	assert_eq(PopupPool.drift_tier(300.0, _fb.popups), "GREAT")
	assert_eq(PopupPool.drift_tier(800.0, _fb.popups), "PERFECT")


func test_popup_styles_use_the_type_scale_and_tokens() -> void:
	assert_eq(PopupPool.style("OK").size, 28)
	assert_eq(PopupPool.style("GREAT").size, 32)
	assert_eq(PopupPool.style("PERFECT").size, 48)
	assert_eq(PopupPool.style("PERFECT").color, UiTheme.GOLD)
	assert_eq(PopupPool.style("GREAT").color, UiTheme.CYAN_TEXT)
	for k in ["SLOWED", "BUMP"]:
		assert_true(PopupPool.style(k).penalty, k)
		assert_eq(PopupPool.style(k).color, UiTheme.WARN_TEXT, k + " is warn red")
	for k in PopupPool.KINDS:
		assert_true(UiTheme.SCALE.has(int(PopupPool.style(k).size)), k + " size is on the scale")


func test_a_popup_lives_0_8_s_and_then_frees_its_slot() -> void:
	var p := PopupPool.new()
	p.configure(_fb.popups)
	p.push("PERFECT", "PERFECT +800")
	assert_eq(p.visible_count(), 1)
	p.tick(0.79)
	assert_eq(p.visible_count(), 1)
	p.tick(0.02)
	assert_eq(p.visible_count(), 0, "gone within 0.8 s")


func test_at_most_three_visible_and_the_oldest_is_replaced() -> void:
	var p := PopupPool.new()
	p.configure(_fb.popups)
	var first := p.push("OK", "A")
	p.tick(0.1)
	p.push("OK", "B")
	p.tick(0.1)
	p.push("OK", "C")
	p.tick(0.1)
	var fourth := p.push("GREAT", "D")
	assert_eq(p.visible_count(), 3)
	assert_eq(fourth, first, "the oldest slot is reused")
	assert_eq(p.slots[first].text, "D")
	for i in 40:
		p.push("BUMP", "BUMP")
		p.tick(0.025)
		assert_lte(p.visible_count(), 3)


func test_pop_in_scales_up_and_floats_unless_reduced_motion() -> void:
	var p := PopupPool.new()
	p.configure(_fb.popups)
	p.push("GREAT", "GREAT +400")
	var start := p.pose(0, false)
	assert_almost_eq(float(start.scale), 0.6, 0.01, "pops in from 0.6")
	p.tick(0.12)
	assert_almost_eq(float(p.pose(0, false).scale), 1.0, 0.01)
	p.tick(0.4)
	assert_gt(float(p.pose(0, false).rise), 0.4, "floats up")
	var still := p.pose(0, true)
	assert_eq(float(still.scale), 1.0, "Reduced motion: no scale")
	assert_eq(float(still.rise), 0.0, "Reduced motion: no float")
	p.tick(0.25)
	assert_lt(float(p.pose(0, true).alpha), 0.6, "it still fades")


func test_no_wall_kiss_reward_text_exists() -> void:
	var found: Array[String] = []
	for dir in ["res://scripts", "res://scripts/ui", "res://scripts/race", "res://scripts/logic"]:
		for f in DirAccess.get_files_at(dir):
			if f.ends_with(".gd") and FileAccess.get_file_as_string(dir + "/" + f).to_upper().contains("WALL KISS +"):
				found.append(dir + "/" + f)
	assert_eq(found.size(), 0, str(found))


# --- UI-02 gauge ----------------------------------------------------------------------------------------

func test_boost_arc_only_exists_with_a_turbo() -> void:
	assert_eq(SpeedGauge.boost_fraction(false, 0.9), 0.0, "no Turbo: nothing to draw")
	assert_almost_eq(SpeedGauge.boost_fraction(true, 0.5), 0.5, 0.001)
	assert_eq(SpeedGauge.boost_fraction(true, 4.0), 1.0)
	assert_almost_eq(SpeedGauge.speed_fraction(100.0, 200.0), 0.5, 0.001)
	assert_eq(SpeedGauge.speed_fraction(500.0, 200.0), 1.0)


func test_gauge_ignores_input() -> void:
	var g := SpeedGauge.new()
	assert_eq(g.mouse_filter, Control.MOUSE_FILTER_IGNORE)
	g.free()


func test_hud_has_nothing_tappable_in_the_bottom_35_percent() -> void:
	var hud := RaceHud.new()
	add_child_autofree(hud)
	await wait_frames(3)
	var vp := hud.get_viewport().get_visible_rect().size
	var bad: Array[String] = []
	var stack: Array[Node] = [hud]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
		if n is Control and (n as Control).mouse_filter != Control.MOUSE_FILTER_IGNORE and (n as Control).is_visible_in_tree():
			var r := (n as Control).get_global_rect()
			if r.get_center().y > vp.y * 0.65 and r.size.x > 0.0:
				bad.append("%s at y=%.0f" % [n.name, r.get_center().y])
	assert_eq(bad.size(), 0, str(bad))


func test_hud_shows_at_most_three_popups_at_once() -> void:
	var hud := RaceHud.new()
	add_child_autofree(hud)
	await wait_frames(2)
	for i in 6:
		hud.popup("BUMP", "BUMP")
	await wait_frames(2)
	var shown := 0
	for l in hud._pop_labels:
		if l.visible:
			shown += 1
	assert_lte(shown, 3)
	assert_gt(shown, 0)


func test_slowed_tag_lasts_0_4_s() -> void:
	var hud := RaceHud.new()
	add_child_autofree(hud)
	await wait_frames(2)
	hud.tag_slowed()
	assert_almost_eq(hud._gauge.slowed_left, 0.4, 0.001)


# --- ENV-07 juice ----------------------------------------------------------------------------------------

func _juice() -> Juice:
	var j := Juice.new()
	j.configure(_fb.juice)
	return j


func test_hit_stop_is_40_ms() -> void:
	var j := _juice()
	j.on_impact()
	assert_true(j.hitstop_active())
	j.tick(0.039)
	assert_true(j.hitstop_active())
	j.tick(0.002)
	assert_false(j.hitstop_active())


func test_combo_of_4_triggers_a_0_3_s_slow_motion_once() -> void:
	var j := _juice()
	assert_false(j.on_combo(3))
	assert_eq(j.time_scale(), 1.0)
	assert_true(j.on_combo(4), "fires on reaching x4")
	assert_lt(j.time_scale(), 1.0)
	assert_false(j.on_combo(5), "not again while the combo holds")
	j.tick(0.29)
	assert_lt(j.time_scale(), 1.0)
	j.tick(0.02)
	assert_eq(j.time_scale(), 1.0, "0.3 s later it is over")
	j.on_combo(0)
	assert_true(j.on_combo(4), "a new chain can fire it again")


func test_boost_zoom_out_is_a_0_1_s_pulse() -> void:
	var j := _juice()
	assert_eq(j.fov_add(), 0.0)
	j.on_boost_start()
	j.tick(0.05)
	assert_gt(j.fov_add(), 3.0, "widest in the middle of the pulse")
	j.tick(0.06)
	assert_eq(j.fov_add(), 0.0)


func test_camera_roll_is_capped_at_3_degrees_and_signed() -> void:
	var j := _juice()
	assert_almost_eq(j.roll_deg(40.0, 1.0), 3.0, 0.001, "40 m/s x 1 rad/s is far past the cap")
	assert_almost_eq(j.roll_deg(40.0, -1.0), -3.0, 0.001)
	assert_lt(absf(j.roll_deg(10.0, 0.5)), 3.0)
	assert_eq(j.roll_deg(30.0, 0.0), 0.0)


func test_reduced_motion_switches_off_every_juice_effect() -> void:
	var j := _juice()
	j.reduced_motion = true
	j.on_impact()
	j.on_boost_start()
	j.on_combo(4)
	assert_false(j.hitstop_active())
	assert_eq(j.time_scale(), 1.0)
	assert_eq(j.fov_add(), 0.0)
	assert_eq(j.roll_deg(40.0, 1.0), 0.0)


func test_feedback_config_has_the_plan_numbers() -> void:
	assert_eq(_fb.juice.hitstop_s, 0.04)
	assert_eq(_fb.juice.zoom_s, 0.1)
	assert_eq(_fb.juice.slowmo_s, 0.3)
	assert_eq(_fb.juice.slowmo_combo, 4)
	assert_eq(_fb.juice.roll_max_deg, 3.0)
	assert_eq(_fb.popups.life_s, 0.8)
	assert_eq(_fb.popups.max_visible, 3)
	var walls := JsonData.load_file("res://data/walls.json")
	assert_lt(walls.shake.graze_amp, walls.shake.hit_amp, "a graze shakes less than a hit")


func test_colour_blind_popup_colours_differ_but_keep_size_and_words() -> void:
	for k in ["PERFECT", "GREAT", "SLOWED", "BUMP"]:
		var normal := PopupPool.style(k, false)
		var cb := PopupPool.style(k, true)
		if k != "PERFECT":   # PERFECT keeps the gold that deuteranopia and protanopia read well; tritanopia changes it
			assert_ne(normal.color, cb.color, k + " has a colour-blind colour")
		assert_eq(normal.size, cb.size, k + " keeps its size")
	var cols := [PopupPool.style("PERFECT", true).color, PopupPool.style("GREAT", true).color, PopupPool.style("SLOWED", true).color]
	for i in cols.size():
		for j in range(i + 1, cols.size()):
			assert_gt(absf(Contrast.luminance(cols[i]) - Contrast.luminance(cols[j])) + Vector3(cols[i].r, cols[i].g, cols[i].b).distance_to(Vector3(cols[j].r, cols[j].g, cols[j].b)), 0.2, "tiers stay apart")
