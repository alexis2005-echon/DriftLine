extends GutTest
## Police radio chatter: clip integrity, rules (priority, 1.5 s expiry, cooldown, no-repeat), mode gating, text rules.


func _radio(mode: String = "hunt") -> PoliceRadio:
	var r := PoliceRadio.new()
	r.setup(mode, PoliceRadio.load_config(), 7)
	return r


func test_every_event_has_clips_and_files_exist() -> void:
	var cfg := PoliceRadio.load_config()
	assert_true(cfg.has("events") and cfg.has("settings"))
	var events: Dictionary = cfg.events
	assert_gt(events.size(), 30)
	for ev: String in events:
		var list: Array = events[ev]
		assert_gt(list.size(), 0, ev)
		for clip: Dictionary in list:
			var path := "res://assets/audio/police_radio/" + str(clip.file)
			assert_true(ResourceLoader.exists(path), path)
			assert_gt(float(clip.duration), 0.5, path)


func test_no_line_contains_digit_left_or_right() -> void:
	var cfg := PoliceRadio.load_config()
	var rx_digit := RegEx.new()
	rx_digit.compile("\\d")
	var rx_lr := RegEx.new()
	rx_lr.compile("(?i)\\b(left|right)\\b")
	for ev: String in cfg.events:
		for clip: Dictionary in cfg.events[ev]:
			var txt := str(clip.text)
			assert_null(rx_digit.search(txt), "%s contains digit: %s" % [clip.file, txt])
			assert_null(rx_lr.search(txt), "%s contains left/right: %s" % [clip.file, txt])


func test_no_chatter_outside_chase_modes() -> void:
	for bad_mode: String in ["", "circuit", "sprint", "menu", "replay", "photo", "cutscene", "tandem", "touge"]:
		var r := _radio(bad_mode)
		assert_eq(r.events_for_mode().size(), 0, bad_mode)
		assert_false(r.request("p_start", 1.0), bad_mode)
		assert_true(r.tick(10.0, false, false).is_empty(), bad_mode)


func test_priority_wait_limit_cooldown_and_no_repeat() -> void:
	var r := _radio("hunt")
	# Priority: heat/takedown/end > tool > action > area > filler
	r.request("p_quiet", 0.0)
	r.request("p_slam", 0.0)
	r.request("p_spikes_called", 0.0)
	var first := r.tick(5.0, false, false)
	# Lines queued at 0.0 expired at 5.0 (> 1.5 s max wait)
	assert_true(first.is_empty() or first.event == "p_quiet", "stale non-end lines drop after 1.5 s")

	r.reset(0.0)
	r.request("p_slam", 10.0)
	r.request("p_spikes_called", 10.1)
	var played := r.tick(10.2, false, false)
	assert_eq(played.event, "p_spikes_called", "tool beats action")

	# Same event cooldown (10 s)
	assert_false(r.request("p_spikes_called", 15.0), "cooldown blocks repeat inside 10 s")
	assert_true(r.request("p_spikes_called", 21.0), "allowed after 10 s")

	# End bypasses 4 s min gap and never expires
	r.request("p_win", 21.1)
	var end_cmd := r.tick(24.0, false, false)
	assert_eq(end_cmd.event, "p_win", "end line bypasses wait expiry and gap")

	# No-repeat bag: every clip of p_start plays once before repeating
	r.reset(0.0)
	var seen := {}
	var total: int = (r.cfg.events.p_start as Array).size()
	for i in total:
		var c := r.pick_clip("p_start")
		assert_false(seen.has(c.file), "no repeat before exhausting bag: " + str(c.file))
		seen[c.file] = true
	assert_eq(seen.size(), total)


func test_higher_priority_fades_out_filler() -> void:
	var r := _radio("chased")
	r.request("c_quiet", 10.0)
	var filler := r.tick(10.0, false, false)
	assert_eq(filler.event, "c_quiet")
	r.request("c_heat2", 10.3)
	var interrupt := r.tick(10.4, true, false)
	assert_eq(interrupt.action, "fade_filler")
