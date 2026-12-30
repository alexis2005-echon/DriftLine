extends GutTest
## Race HUD layout: with everything showing, nothing leaves the screen in either layout or aspect ratio, SLOWED and BUMP show
## once, and the notes and the speed do not cover each other or a race button.

const Audit := preload("res://tests/test_ui_audit.gd")
const SIZES := {"16:9": Vector2i(2340, 1316), "19.5:9": Vector2i(2340, 1080), "21:9": Vector2i(2520, 1080)}   # what the UI gets
const VIEW := Vector2i(2340, 1080)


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
	hud._controls.set_boost(true, 3, 3, false, false)
	hud.tag_slowed()
	hud.set_slipstream(0.8)
	hud.banner("CHECKPOINT  +0.45 s", 5.0)


func test_with_the_combo_showing_every_control_is_on_screen() -> void:
	var bad: Array[String] = []
	for text_scale: float in [1.0, 1.2]:
		UiTheme.text_scale = text_scale
		for ratio: String in SIZES:
			for left: bool in [false, true]:
				var hud := await _hud(SIZES[ratio], left)
				_fill(hud)
				await wait_frames(3)
				assert_true(hud._combo.is_visible_in_tree())
				for p in Audit.off_screen(hud, Vector2(SIZES[ratio])):
					bad.append("%s x%.1f left=%s: %s" % [ratio, text_scale, left, p])
	assert_eq(bad.size(), 0, "\n".join(bad))


func test_the_sight_tag_stays_on_screen_for_a_rival_at_the_edge() -> void:
	var hud := await _hud(VIEW, false)
	for at: Vector2 in [Vector2(-50, 40), Vector2(2400, 500), Vector2(1170, 1060)]:
		hud.set_sight(RaceHud.SIGHT_SEES, at)
		await wait_frames(1)
		hud.set_sight(RaceHud.SIGHT_SEES, at)
		assert_true(Rect2(Vector2.ZERO, Vector2(VIEW)).encloses(hud._sight.get_global_rect()), "%s -> %s" % [at, hud._sight.get_global_rect()])


func test_bump_shows_one_popup_however_often_it_happens() -> void:
	var p := PopupPool.new()
	p.configure(Config.feedback.popups)
	for i in 5:
		p.push("BUMP", "BUMP")
		p.tick(0.1)
	assert_eq(p.visible_count(), 1)


func test_a_wall_hit_shows_slowed_as_the_tag_only() -> void:
	var src := FileAccess.get_file_as_string("res://scripts/race/race_feedback.gd")   # CODE-01: the feedback helper
	assert_true(src.contains("hud.tag_slowed()"))
	assert_false(src.contains("hud.popup(\"SLOWED\""), "no SLOWED popup on top of the tag")


## The bar, the slot, the map, the corner sign, the score, the speed and the buttons each have their own place.
func test_nothing_on_the_hud_covers_anything_else() -> void:
	var bad: Array[String] = []
	for text_scale: float in [1.0, 1.2]:
		UiTheme.text_scale = text_scale
		for ratio: String in SIZES:
			for left: bool in [false, true]:
				var size: Vector2i = SIZES[ratio]
				var hud := await _hud(size, left)
				hud.set_process(false)   # SLOWED is short: hold it on screen
				_fill(hud)
				hud._arrow.show_note({"side": -1, "severity": 3, "dist": 888.0})
				await wait_frames(3)
				var l := hud._controls.layout
				var boxes := {"bar": hud._bar.get_global_rect(), "slot": hud._slot.get_global_rect(), "map": hud._right.get_global_rect(),
					"sign": hud._arrow.sign_rect(), "mirror": hud._mirror.get_global_rect(), "score": hud._combo.get_global_rect(),
					"speed": hud._gauge.get_global_rect(), "left": l.left, "right": l.right, "handbrake": l.handbrake, "handbrake2": l.handbrake2, "brake": l.brake, "brake2": l.brake2,
					"nitro": l.nitro, "lights": l.lights}
				var keys := boxes.keys()
				for i in keys.size():
					var a: Rect2 = boxes[keys[i]]
					if not Rect2(Vector2.ZERO, Vector2(size)).encloses(a):
						bad.append("%s %s: %s off screen %s" % [ratio, left, keys[i], a])
					for j in range(i + 1, keys.size()):
						if a.grow(-0.5).intersects(boxes[keys[j]]):
							bad.append("%s x%.1f left=%s: %s %s covers %s %s" % [ratio, text_scale, left, keys[i], a, keys[j], boxes[keys[j]]])
	assert_eq(bad.size(), 0, "\n".join(bad))


func test_the_slot_shows_one_message_the_most_urgent_first() -> void:
	var hud := await _hud(VIEW, false)
	hud.set_process(false)
	var shown := func() -> Array:
		return hud._wanted.keys().filter(func(m: Control) -> bool: return m.visible)
	hud.set_slipstream(0.5)
	assert_eq(shown.call(), [hud._slip_chip])
	hud.tag_slowed()
	assert_eq(shown.call(), [hud._slowed])
	hud.banner("CHECKPOINT 1/5")
	assert_eq(shown.call(), [hud._banner])
	hud._want(hud._banner, false)
	hud._want(hud._slowed, false)
	assert_eq(shown.call(), [hud._slip_chip], "what is still going on comes back")


func test_the_bar_is_wide_and_shows_laps_or_distance() -> void:
	var hud := await _hud(VIEW, false)
	hud.update_race(2, 6, 2, 3, 65.0, INF, 0.0, 0.4, 0.0)
	await wait_frames(2)
	assert_almost_eq(hud._bar.size.x, float(RaceHud.BAR_W), 40.0)
	assert_eq([hud._place.text, hud._place_sub.text, hud._mid.text, hud._mid_bar.parts], ["2", "nd", "Lap 2 of 3", 3])
	assert_eq(hud._time.text, "1:05.0")
	hud.update_race(1, 4, 1, 0, 5.0, INF, 3.0, 0.6, 634.0)
	assert_eq([hud._mid.text, hud._mid_bar.parts, hud._penalty.text], ["640 m to go", 1, "+3 s"])


func test_three_digits_of_speed_fit_between_the_thumbs() -> void:
	for text_scale: float in [0.85, 1.0, 1.2]:
		UiTheme.text_scale = text_scale
		var hud := await _hud(VIEW, false)
		var w := hud._gauge.size.x
		assert_lte(UiTheme.head_font().get_string_size("388", HORIZONTAL_ALIGNMENT_LEFT, -1, SpeedGauge.number_size(w)).x, w)


func test_the_hud_and_the_fingers_share_one_layout() -> void:
	var hud := await _hud(VIEW, false)
	var input := RaceInput.new()
	add_child_autofree(input)
	hud.use_input(input)
	hud.apply_handedness(true)
	assert_same(input.layout, hud._controls.layout)
	assert_gt(input.layout.lights.get_center().x, VIEW.x * 0.5)


## Three rivals ahead: the nearest one gets the card and the one that sees you gets the other label; none is on the sign.
func test_with_three_rivals_ahead_two_get_a_label_and_the_corner_sign_stays_clear() -> void:
	var gaps := [14.0, 5.0, 9.0]
	assert_eq(RaceHud.pick_tags(gaps, [true, false, false], 45.0, 20.0), {"card": 1, "sight": 0}, "the one that sees you")
	assert_eq(RaceHud.pick_tags(gaps, [false, false, false], 45.0, 20.0), {"card": 1, "sight": 1}, "nobody sees you: the nearest says Lost you")
	assert_eq(RaceHud.pick_tags(gaps, [true, true, true], 45.0, 0.0), {"card": 1, "sight": -1}, "by day there is no sight label")
	assert_eq(RaceHud.pick_tags([-4.0, 60.0, -1.0], [true, true, true], 45.0, 20.0), {"card": -1, "sight": -1}, "behind or far away: none")
	var hud := await _hud(VIEW, false)
	hud.set_process(false)
	var at := Vector2(600, 500)
	hud.set_rival({"id": "1", "name": "Ines"}, -1.0, at)
	hud.set_sight(RaceHud.SIGHT_SEES, at, "Rafi")
	await wait_frames(1)
	hud.set_sight(RaceHud.SIGHT_SEES, at, "Rafi")
	assert_eq([hud._rival.visible, hud._sight.visible, hud._sight_text.text], [true, true, "Rafi: Sees you"])
	assert_false(hud._rival.get_global_rect().intersects(hud._sight.get_global_rect()), "the two labels do not cover each other")
	hud.set_sight(RaceHud.SIGHT_LOST, at, "Ines", true)
	assert_eq([hud._sight.visible, hud._rival_state.text], [false, "Lost you"], "the same rival: one label says both")
	hud._arrow.show_note({"side": 1, "severity": 2, "dist": 80.0})
	var sign := hud._arrow.sign_rect()
	hud.set_rival({"id": "1", "name": "Ines"}, -1.0, sign.get_center() + Vector2(0, 40))
	assert_false(hud._rival.visible, "a label on the corner sign is hidden")
	hud.set_sight(RaceHud.SIGHT_SEES, sign.get_center(), "Rafi")
	assert_false(hud._sight.visible)
