extends GutTest
## Race HUD layout: with everything showing, nothing leaves the screen in either layout or aspect ratio, SLOWED and BUMP show
## once, and the notes and the speed do not cover each other or a race button.

const Audit := preload("res://tests/test_ui_audit.gd")


func after_each() -> void:
	UiTheme.text_scale = 1.0
	UiTheme.reduced_motion = false


func _hud(size: Vector2i, left: bool) -> RaceHud:
	var vp := SubViewport.new()
	vp.size = size
	add_child_autofree(vp)
	var hud := RaceHud.new()
	hud.left_handed = left
	vp.add_child(hud)
	await wait_frames(2)
	return hud


## The busiest HUD: the longest race texts, a full combo, pursuit meters, a Turbo, slipstream, SLOWED and the headlights.
func _fill(hud: RaceHud) -> void:
	hud.update_race(6, 6, 10, 10, 599.9, 61.0, 10.0)
	hud.set_time("23:59")
	hud._score.text = "999999"
	hud._set_combo(5)
	hud.set_pursuit(true)
	hud.set_headlights(true, true)
	hud._gauge.set_speed(240.0)
	hud._controls.set_boost(true, 1.0, true, false, false)
	hud.tag_slowed()
	hud.set_slipstream(0.8)
	hud.banner("CHECKPOINT  +0.45 s", 5.0)


func test_with_the_combo_showing_every_control_is_on_screen() -> void:
	var bad: Array[String] = []
	for text_scale: float in [1.0, 1.2]:
		UiTheme.text_scale = text_scale
		for ratio: String in Audit.SCREEN_SIZES:
			for left: bool in [false, true]:
				var hud := await _hud(Audit.SCREEN_SIZES[ratio], left)
				_fill(hud)
				await wait_frames(3)
				assert_true(hud._combo.is_visible_in_tree())
				for p in Audit.off_screen(hud, Vector2(Audit.SCREEN_SIZES[ratio])):
					bad.append("%s x%.1f left=%s: %s" % [ratio, text_scale, left, p])
	assert_eq(bad.size(), 0, "\n".join(bad))


func test_the_sight_tag_stays_on_screen_for_a_rival_at_the_edge() -> void:
	var hud := await _hud(Vector2i(1080, 1920), false)
	for at: Vector2 in [Vector2(-50, 40), Vector2(1100, 900), Vector2(540, 1900)]:
		hud.set_sight(RaceHud.SIGHT_SEES, at)
		await wait_frames(1)
		hud.set_sight(RaceHud.SIGHT_SEES, at)
		assert_true(Rect2(Vector2.ZERO, Vector2(1080, 1920)).encloses(hud._sight.get_global_rect()), "%s -> %s" % [at, hud._sight.get_global_rect()])


func test_bump_shows_one_popup_however_often_it_happens() -> void:
	var p := PopupPool.new()
	p.configure(Config.feedback.popups)
	for i in 5:
		p.push("BUMP", "BUMP")
		p.tick(0.1)
	assert_eq(p.visible_count(), 1)


func test_a_wall_hit_shows_slowed_as_the_tag_only() -> void:
	var src := FileAccess.get_file_as_string("res://scripts/race/race_director.gd")
	assert_true(src.contains("hud.tag_slowed()"))
	assert_false(src.contains("hud.popup(\"SLOWED\""), "no SLOWED popup on top of the tag")


func test_notes_and_speed_cover_neither_each_other_nor_a_button() -> void:
	var bad: Array[String] = []
	for text_scale: float in [1.0, 1.2]:
		UiTheme.text_scale = text_scale
		for ratio: String in Audit.SCREEN_SIZES:
			for swapped: bool in [false, true]:
				var size: Vector2i = Audit.SCREEN_SIZES[ratio]
				var hud := await _hud(size, false)
				hud.swap_controls(swapped)
				_fill(hud)
				hud.set_process(false)   # the hint needs a car and SLOWED is short: hold them on screen
				hud._steer_hint.visible = true
				await wait_frames(3)
				var l := hud._controls.layout
				assert_true(hud._steer_hint.visible and hud._slowed.visible and hud._slip_chip.visible)
				var boxes := {"hint": hud._steer_hint.get_global_rect(), "slipstream": hud._slip_chip.get_global_rect(), "SLOWED": hud._slowed.get_global_rect(),
					"speed": hud._gauge.get_global_rect(), "arrows": l.steer, "handbrake": l.handbrake, "nitro": l.nitro, "lights": l.lights}
				var keys := boxes.keys()
				for i in keys.size():
					var a: Rect2 = boxes[keys[i]]
					if not Rect2(Vector2.ZERO, Vector2(size)).encloses(a):
						bad.append("%s %s: %s off screen %s" % [ratio, swapped, keys[i], a])
					for j in range(i + 1, keys.size()):
						if a.grow(-0.5).intersects(boxes[keys[j]]):
							bad.append("%s x%.1f swapped=%s: %s %s covers %s %s" % [ratio, text_scale, swapped, keys[i], a, keys[j], boxes[keys[j]]])
	assert_eq(bad.size(), 0, "\n".join(bad))


func test_three_digits_of_speed_fit_between_the_buttons() -> void:
	for text_scale: float in [0.85, 1.0, 1.2]:
		UiTheme.text_scale = text_scale
		var hud := await _hud(Vector2i(1080, 1920), false)
		var w := hud._gauge.size.x
		assert_lte(UiTheme.head_font().get_string_size("388", HORIZONTAL_ALIGNMENT_LEFT, -1, SpeedGauge.number_size(w)).x, w)


func test_the_hud_and_the_fingers_share_one_layout() -> void:
	var hud := await _hud(Vector2i(1080, 1920), false)
	var input := RaceInput.new()
	add_child_autofree(input)
	hud.use_input(input)
	hud.swap_controls(true)
	assert_same(input.layout, hud._controls.layout)
	assert_gt(input.layout.steer.get_center().x, 540.0)
