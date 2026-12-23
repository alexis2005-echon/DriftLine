extends GutTest
## Race HUD layout: with everything showing, nothing leaves the screen in either layout or aspect ratio, SLOWED and BUMP show
## once, and the slipstream, SLOWED and BOOST chips do not cover each other or the fixed steering ring.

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
	hud._gauge.set_state(240.0, 250.0, true, 1.0, true)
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


func _circle_hits(c: Vector2, r: float, box: Rect2) -> bool:
	return c.distance_to(c.clamp(box.position, box.end)) < r


func test_slipstream_slowed_and_boost_cover_neither_each_other_nor_the_ring() -> void:
	var bad: Array[String] = []
	for text_scale: float in [1.0, 1.2]:
		UiTheme.text_scale = text_scale
		for ratio: String in Audit.SCREEN_SIZES:
			for fixed: bool in [false, true]:
				var size: Vector2i = Audit.SCREEN_SIZES[ratio]
				var hud := await _hud(size, false)
				var r := SwipeSteer.ring_radius(size.x, float(Config.physics.steering.full_lock), float(Config.feedback.steering_ring.scale))
				var centre := SwipeSteer.ring_centre(Vector2(size), 0.0, float(Config.feedback.steering_ring.fixed_bottom_px))
				if fixed:
					hud.set_steer_control(true, size.y - centre.y + r, r)
				_fill(hud)
				await wait_frames(3)
				var at := hud._gauge.global_position
				var boxes := {"slipstream": hud._slip_chip.get_global_rect(),
					"SLOWED": Rect2(at + hud._gauge.slowed_rect().position, hud._gauge.slowed_rect().size),
					"BOOST": Rect2(at + hud._gauge.boost_label_rect().position, hud._gauge.boost_label_rect().size)}
				var keys := boxes.keys()
				for i in keys.size():
					var a: Rect2 = boxes[keys[i]]
					if not Rect2(Vector2.ZERO, Vector2(size)).encloses(a):
						bad.append("%s %s: %s off screen %s" % [ratio, fixed, keys[i], a])
					if fixed and _circle_hits(centre, r, a):
						bad.append("%s x%.1f: %s covers the ring %s" % [ratio, text_scale, keys[i], a])
					for j in range(i + 1, keys.size()):
						if a.intersects(boxes[keys[j]]):
							bad.append("%s x%.1f fixed=%s: %s covers %s" % [ratio, text_scale, fixed, keys[i], keys[j]])
	assert_eq(bad.size(), 0, "\n".join(bad))
