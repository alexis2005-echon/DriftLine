extends GutTest
## UI-06 results: stars, clean-race bonus, count-ups, XP segments, the rebuilt screen.


func after_each() -> void:
	UiTheme.reduced_motion = false


func test_stars_follow_the_place_and_the_tier_table() -> void:
	var e := Config.economy
	assert_eq(ResultsCalc.stars(1, "F", e), 3)
	assert_eq(ResultsCalc.stars(3, "F", e), 2)
	assert_eq(ResultsCalc.stars(4, "F", e), 1, "any finish is one star")
	assert_eq(ResultsCalc.stars(3, "S", e), 1, "S tier is stricter: top 2 for two stars")
	assert_eq(ResultsCalc.stars(2, "A", e), 2)
	assert_eq(ResultsCalc.pursuit_stars(true, e), 3)
	assert_eq(ResultsCalc.pursuit_stars(false, e), 1)


func test_a_clean_race_has_no_wall_hit_and_no_bump() -> void:
	assert_true(ResultsCalc.is_clean(0, 0))
	assert_false(ResultsCalc.is_clean(1, 0))
	assert_false(ResultsCalc.is_clean(0, 2))
	assert_eq(ResultsCalc.clean_bonus(1000, 0.10), 100)


func test_clean_bonus_is_paid_on_a_race_but_not_a_pursuit_or_a_dirty_race() -> void:
	var cfg := Config.economy
	var base := Economy.race_award(Profile.new_game(1), {"mode": "circuit", "track": "t", "tier": "F", "place": 1, "points": 0.0}, cfg)
	var clean := Economy.race_award(Profile.new_game(1), {"mode": "circuit", "track": "t", "tier": "F", "place": 1, "points": 0.0, "clean": true}, cfg)
	assert_eq(base.clean_dd, 0)
	assert_eq(clean.clean_dd, roundi(base.dd * float(cfg.clean_bonus_pct)))
	assert_eq(clean.dd, base.dd + clean.clean_dd, "the bonus is in the total")
	var purs := Economy.race_award(Profile.new_game(1), {"mode": "pursuit", "tier": "F", "busted": true, "clean": true}, cfg)
	assert_eq(purs.clean_dd, 0, "Pursuit has no clean-race bonus")


func test_count_up_ends_on_the_value_within_the_time_limit() -> void:
	assert_eq(ResultsCalc.count_value(1000, 0.0, 1.5), 0)
	assert_lt(ResultsCalc.count_value(1000, 0.5, 1.5), 1000)
	assert_gt(ResultsCalc.count_value(1000, 0.5, 1.5), 400, "ease-out: fast first")
	assert_eq(ResultsCalc.count_value(1000, 1.5, 1.5), 1000)
	assert_eq(ResultsCalc.count_value(1000, 99.0, 1.5), 1000)
	assert_eq(ResultsCalc.count_value(1000, 0.2, 0.0), 1000, "no duration: final at once")
	assert_lte(float(Config.feedback.results.count_up_s), 1.5)
	var prev := -1
	for k in 40:
		var v := ResultsCalc.count_value(777, k * 0.04, 1.5)
		assert_gte(v, prev, "never goes backwards")
		prev = v


func test_xp_segments_fill_level_by_level() -> void:
	var need := func(l: int) -> int: return 100 * l
	var one := ResultsCalc.xp_segments(2, 50, 80, 0, need)
	assert_eq(one.size(), 1)
	assert_almost_eq(float(one[0].from), 0.25, 0.001)
	assert_almost_eq(float(one[0].to), 0.4, 0.001)
	var up := ResultsCalc.xp_segments(1, 90, 30, 1, need)
	assert_eq(up.size(), 2, "one level-up gives two segments")
	assert_eq(up[0].to, 1.0)
	assert_eq(up[1].from, 0.0)
	assert_almost_eq(float(up[1].to), 0.15, 0.001)


func test_star_row_reveals_one_by_one_and_all_at_once_when_instant() -> void:
	assert_eq(StarRow.shown_at(0.0, 0.22, false), 1)
	assert_eq(StarRow.shown_at(0.25, 0.22, false), 2)
	assert_eq(StarRow.shown_at(5.0, 0.22, false), 3)
	assert_eq(StarRow.shown_at(0.0, 0.22, true), 3)
	assert_eq(StarRow.pop_scale(1, 0.1, 0.22, 0.18, false), 0.0, "star 2 has not appeared yet")
	assert_gt(StarRow.pop_scale(0, 0.09, 0.22, 0.18, false), 0.5)
	assert_almost_eq(StarRow.pop_scale(0, 5.0, 0.22, 0.18, false), 1.0, 0.01)
	assert_eq(StarRow.pop_scale(2, 0.0, 0.22, 0.18, true), 1.0)


func _data(clean: bool) -> Dictionary:
	return {"title": "1st of 6", "stars": 3, "score": 4200, "dd": 900, "place_dd": 400, "drift_dd": 200, "first_win_dd": 60, "clean": clean, "clean_dd": 66 if clean else 0,
		"xp": 150, "style_mult": 1.2, "level_before": 2, "xp_before": 100, "xp_after": 20, "levels": [{"level": 3, "dd": 30, "gold": 0, "tickets": 0}],
		"unlocks": ["D"], "lines": ["TIME  1:02.3", "BEST LAP  0:20.1"]}


func test_results_screen_shows_the_clean_race_card_only_for_a_clean_race() -> void:
	for clean in [true, false]:
		var r := ResultsScreen.new()
		add_child_autofree(r)
		r.show_race(_data(clean))
		await wait_frames(2)
		var texts: Array[String] = []
		var stack: Array[Node] = [r]
		while not stack.is_empty():
			var n: Node = stack.pop_back()
			for c in n.get_children():
				stack.append(c)
			if n is Label:
				texts.append((n as Label).text)
		var all := " | ".join(texts)
		assert_eq(all.contains("Clean race"), clean, "clean=%s: %s" % [clean, all])
		assert_true(all.contains("Level up!"), "level-up card")


func test_a_level_that_unlocks_a_tier_says_so_on_the_level_up_card() -> void:
	var lvl := Config.tier_unlock_level("D")
	var d := _data(false)
	d["level_before"] = lvl - 1
	d["levels"] = [{"level": lvl, "dd": 30, "gold": 0, "tickets": 0}]
	d["unlocks"] = ["D"]
	var r := ResultsScreen.new()
	add_child_autofree(r)
	r.show_race(d)
	await wait_frames(2)
	var found := false
	for n in r.find_children("*", "Label", true, false):
		if (n as Label).text.begins_with("Tier D unlocked"):
			found = true
	assert_true(found, "tier unlock caption")


func test_a_tap_skips_the_count_up_to_the_final_values() -> void:
	var r := ResultsScreen.new()
	add_child_autofree(r)
	r.show_race(_data(true))
	await wait_frames(2)
	assert_ne(r._score_label.text, "4,200", "still counting")
	r._skip()
	assert_eq(r._score_label.text, "4,200")
	assert_eq(r._dd_label.text, "900")
	assert_eq(r._xp_label.text, "Level 3", "the bar ended on the new level")
	assert_almost_eq(r._xp_bar.value, 20.0 / float(Economy.xp_to_next(3, Config.economy)), 0.001)


func test_reduced_motion_shows_final_values_at_once() -> void:
	UiTheme.reduced_motion = true
	var r := ResultsScreen.new()
	add_child_autofree(r)
	r.show_race(_data(false))
	await wait_frames(1)
	assert_eq(r._score_label.text, "4,200")
	assert_true(r._stars.instant)


func test_results_has_restart_and_continue_and_nothing_else_tappable() -> void:
	var r := ResultsScreen.new()
	add_child_autofree(r)
	r.show_race(_data(false))
	await wait_frames(2)
	var names: Array[String] = []
	var stack: Array[Node] = [r]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
		if n is Button:
			names.append((n as Button).text)
	names.sort()
	assert_eq(names, ["Continue", "Restart"])
	r._skip()
	assert_true(r._acts.is_visible_in_tree(), "both buttons show on the last step")


func _board() -> Array[Dictionary]:
	var rows := ResultsCalc.board([50.0, 48.0, INF, INF], [1500.0, 1500.0, 1400.0, 1300.0], 1500.0, 50.0)
	for r in rows:
		r["name"] = "Car %d" % r.car
	return rows


func test_the_leaderboard_estimates_cars_still_driving_and_keeps_the_order() -> void:
	var rows := _board()
	assert_eq(rows.map(func(r: Dictionary) -> int: return r.car), [1, 0, 2, 3])
	assert_eq(rows.map(func(r: Dictionary) -> int: return r.place), [1, 2, 3, 4])
	assert_false(rows[1].about)
	assert_almost_eq(float(rows[1].gap), 2.0, 0.001)
	assert_true(rows[2].about)
	assert_almost_eq(float(rows[2].time), 50.0 + 100.0 / 28.0, 0.01, "distance left at its average speed")
	assert_gt(float(rows[3].time), float(rows[2].time))


func test_the_steps_come_in_order_and_each_tap_jumps_to_the_next() -> void:
	var r := ResultsScreen.new()
	add_child_autofree(r)
	var d := _data(false)
	d["board"] = _board()
	r.show_race(d)
	await wait_frames(2)
	assert_eq(r.step(), 0)
	assert_false(r._second.visible, "numbers first")
	r.next_step()
	assert_eq(r.step(), 1)
	assert_eq(r._score_label.text, "4,200", "final numbers after one tap")
	assert_false(r._second.visible)
	r.next_step()
	assert_eq(r.step(), 2)
	assert_true(r._second.visible)
	assert_eq(r._board.get_child_count(), 4)
	assert_eq(r._acts.modulate.a, 0.0, "the buttons are not in yet")
	r.next_step()
	assert_eq(r.step(), 3)
	assert_eq(r._acts.modulate.a, 1.0)


func test_only_the_camera_button_opens_photo_mode() -> void:
	var r := ResultsScreen.new()
	add_child_autofree(r)
	r.can_replay = true
	r.show_race(_data(false))
	r.set_photo(ImageTexture.create_from_image(Image.create(4, 4, false, Image.FORMAT_RGB8)))
	await wait_frames(2)
	r._skip()
	watch_signals(r)
	var tap := InputEventMouseButton.new()
	tap.pressed = true
	r._on_tap(tap)
	assert_signal_not_emitted(r, "photo", "a tap after the last step")
	r._photo_btn.pressed.emit()
	assert_signal_emitted(r, "photo")


func test_the_picture_shows_the_best_second_of_drifting_or_the_top_speed() -> void:
	var b := BestMoment.new()
	for i in 1200:   # 20 s at 60 Hz: a small drift at 5 s, a big one at 12 s
		var t := i / 60.0
		b.tick(t, 5.0 if t > 5.0 and t < 6.0 else (20.0 if t > 12.0 and t < 14.0 else 0.0), 20.0 + (10.0 if t > 16.0 else 0.0))
	assert_between(b.time, 12.0, 14.0)
	var calm := BestMoment.new()
	for i in 1200:
		calm.tick(i / 60.0, 0.0, 20.0 + (10.0 if i > 960 else 0.0))
	assert_between(calm.time, 16.0, 16.2, "no drift: the top speed")


func test_a_wrecked_player_gets_no_endless_times() -> void:
	var rows := ResultsCalc.board([INF, INF, INF], [400.0, 1400.0, 1300.0], 1500.0, 50.0)
	for r: Dictionary in rows:
		assert_true(is_finite(r.time) and is_finite(r.gap), "car %d: %s / %s" % [r.car, r.time, r.gap])
	assert_eq(RaceHud.fmt_time(INF), "DNF")
	assert_eq(RaceHud.fmt_time(INF * 0.0), "DNF")
