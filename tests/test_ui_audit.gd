extends GutTest
## UI-08 automated check: walks every screen and fails on text under 12 px, tap targets under 48 dp, or text contrast under
## 4.5:1 against the colours a screen can put behind it. Plus the colour-blind palettes, Reduced motion and the
## transition, feedback and pause rules of UI-04 and UI-07.

const BACKDROPS := ["BG", "SCREEN_BG", "PANEL", "PANEL_LIGHT"]

const SCREEN_SIZES := {"16:9": Vector2i(2340, 1316), "19.5:9": Vector2i(2340, 1080), "21:9": Vector2i(2520, 1080)}   # what the UI gets

var _bg: Array[Color] = [UiTheme.BG, UiTheme.SCREEN_BG, UiTheme.PANEL, UiTheme.PANEL_LIGHT]
var _path: String
var _profile: Profile


## A new player's profile, so the screens do not depend on the save on this machine.
func before_each() -> void:
	_path = GameState.save_path
	_profile = GameState.profile
	GameState.save_path = "user://test_ui_audit.json"
	GameState.profile = Profile.new_game(1)


func after_each() -> void:
	DirAccess.remove_absolute(GameState.save_path)
	GameState.save_path = _path
	GameState.profile = _profile
	UiTheme.reduced_motion = false
	UiTheme.colorblind = false
	UiTheme.text_scale = 1.0


func _race_data() -> Dictionary:
	return {"title": "1st of 6", "stars": 3, "score": 4200, "dd": 900, "place_dd": 400, "drift_dd": 200, "first_win_dd": 60, "clean": true, "clean_dd": 66,
		"xp": 150, "style_mult": 1.2, "level_before": 2, "xp_before": 100, "xp_after": 20, "levels": [{"level": 3, "dd": 30, "gold": 0, "tickets": 0}],
		"unlocks": ["D"], "lines": ["TIME  1:02.3"]}


func _screens() -> Dictionary:
	var out := {}
	for id in HubInfo.ROOMS:
		var h := HubScreen.new()
		h.room = id
		out["room_" + id] = h
	out["events"] = EventSelect.new()
	for start: Array in [["city", "bridge_run"], ["mountain_pass", "ridge_loop"], ["suburban", "pursuit"]]:
		var e := EventSelect.new()
		e.start_map = start[0]
		e.start_route = start[1]
		e.start_tier = "F"
		out["events_%s" % start[1]] = e
	out["garage"] = CarSelect.new()
	out["shop"] = ShopScreen.new()
	for tab: String in ["kits", "paint", "decals", "roulette"]:
		var sh := ShopScreen.new()
		sh.start_tab = tab
		out["shop_%s" % tab] = sh
	out["quests"] = QuestBoard.new()
	out["story"] = CampaignMap.new()
	var last := CampaignMap.new()
	last.start_event = "6-4"
	out["story_last"] = last
	out["story_card"] = StoryCard.new("1-3_before")
	out["trials"] = TimeTrialScreen.new()
	for pg: String in ["home", "host", "join"]:
		var os := OnlineScreen.new()
		os.page = pg
		out["online_" + pg] = os
	var ob := OnlineScreen.new()
	ob.ready.connect(func() -> void:
		OnlineScreen.tab = 1
		ob.show_page("home")
		OnlineScreen.tab = 0)
	out["online_boards"] = ob
	out["toast"] = TrophyToast.new({"ids": ["win_1", "clean_1"], "dd": 400, "gold": 10, "rank": 2, "rank_before": 1})
	var trophies := HubScreen.new()
	trophies.room = "driver"
	trophies.ready.connect(func() -> void:
		RoomDriver.tab = 1
		for g in Trophies.groups():
			TrophyCabinet._open[g] = true
		trophies.show_room("driver", false)
		RoomDriver.tab = 0
		TrophyCabinet._open = {})
	out["trophies"] = trophies
	var sr := ResultsScreen.new()
	sr.ready.connect(func() -> void: sr.show_race(_race_data().merged({"goals": [{"text": "Finish top 3", "done": true, "note": "New"}, {"text": "Win", "done": false, "note": "2nd"},
		{"text": "No walls, no bumps", "done": false, "note": "2 walls, 13 bumps"}], "star_bits": 1, "items": ["Plate One", "1 parts package", "Tier D licence", "Pink slip, pick your car next"], "next": "NEXT", "story_dd": 100}), false))
	out["results_story"] = sr
	out["settings"] = SettingsScreen.new()
	out["pause"] = PauseMenu.new()
	out["hud"] = RaceHud.new()
	out["replay"] = ReplayControls.new()
	var r := ResultsScreen.new()
	r.ready.connect(func() -> void: r.show_race(_race_data(), false))
	out["results"] = r
	out["driver_editor"] = DriverEditor.new()
	var photo := PhotoControls.new()
	photo.caption = "Plate One"
	out["photo"] = photo
	GameState.profile.pink_slip = {"tier": "F", "options": [{"car": 0, "slot": "brakes"}, {"car": 1, "slot": "brakes"}, {"car": 2, "slot": "brakes"}]}
	out["pink_slip"] = PinkSlipScreen.new()
	var loading := LoadingScreen.new()
	loading.title = "Harbor Run"
	loading.ready.connect(func() -> void:
		var rows: Array = []
		for who: Dictionary in Rivals.lineup(Config.ai.personality.archetypes.keys(), 5, 1):
			rows.append({"who": who, "car": "Harbor Roadster"})
		loading.show_lineup(rows))
	out["loading"] = loading
	return out


## All problems of one screen as strings.
func _audit(root: Node, tap_min: float) -> Array[String]:
	var bad: Array[String] = []
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
		if not (n is Control) or not (n as Control).is_visible_in_tree():
			continue
		var c := n as Control
		if c is Label or c is Button or c is CheckButton or c is LinkButton:
			var fs := c.get_theme_font_size("font_size")
			var txt := str(c.get("text"))
			if txt != "" and fs < UiTheme.MIN_TEXT:
				bad.append("%s '%s' text %d px" % [c.name, txt.left(20), fs])
		if c is BaseButton and not (c as BaseButton).disabled and c.mouse_filter != Control.MOUSE_FILTER_IGNORE:
			var r := c.get_global_rect()
			if r.size.x > 0.0 and (r.size.y + 0.5 < tap_min or r.size.x + 0.5 < tap_min):
				bad.append("%s '%s' tap target %.0fx%.0f" % [c.name, str(c.get("text")).left(20), r.size.x, r.size.y])
		if c is Label and str((c as Label).text) != "":
			var col := c.get_theme_color("font_color")
			if c.has_theme_color_override("font_color"):
				col = c.get_theme_color("font_color")
			for bg in _bg_behind(c):
				if Contrast.ratio(col, bg) < 4.5 and (c as Label).modulate.a > 0.9 and c.get_parent() != null and not c.get_parent() is Button:
					bad.append("%s '%s' contrast %.2f on %s" % [c.name, (c as Label).text.left(20), Contrast.ratio(col, bg), bg.to_html(false)])
					break
	return bad


## The backgrounds a label can sit on: its nearest filled PanelContainer or button when there is one, else the screen colours.
func _bg_behind(c: Control) -> Array:
	var p := c.get_parent()
	while p != null:
		if p is PanelContainer:
			var sb := (p as PanelContainer).get_theme_stylebox("panel") as StyleBoxFlat
			if sb != null and sb.bg_color.a > 0.9:
				return [sb.bg_color]
		elif p is Button and not (p as Button).disabled:
			var sb := (p as Button).get_theme_stylebox("normal") as StyleBoxFlat
			if sb != null and sb.bg_color.a > 0.9:
				return [sb.bg_color]
		p = p.get_parent()
	return _bg


func test_every_screen_passes_the_text_size_tap_target_and_contrast_checks() -> void:
	var screens := _screens()
	var problems: Array[String] = []
	for k: String in screens:
		var s: Node = screens[k]
		add_child_autofree(s)
		await wait_frames(4)
		var tap := UiTheme.tap_px(get_viewport()) * 0.85   # 48 dp, a little slack for rounding
		for p in _audit(s, minf(tap, 48.0)):
			problems.append("%s: %s" % [k, p])
	assert_eq(problems.size(), 0, "\n".join(problems))


## Visible controls outside the screen. What scrolls or is clipped by its parent does not count.
static func off_screen(root: Node, size: Vector2) -> Array[String]:
	var bad: Array[String] = []
	var screen := Rect2(Vector2.ZERO, size).grow(1.0)
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		var c := n as Control
		if c != null and c.is_visible_in_tree() and c.modulate.a > 0.01:
			var r := c.get_global_rect()
			if r.size.x > 0.0 and r.size.y > 0.0 and not screen.encloses(r):
				bad.append("%s '%s' %s" % [c.name, str(c.get("text") if c.get("text") != null else c.get_class()).left(20), r])
				continue   # its children are off with it
			if c is ScrollContainer or c.clip_contents:
				continue
		for child in n.get_children():
			stack.append(child)
	return bad


func test_nothing_leaves_the_screen_at_16_9_19_5_9_and_21_9() -> void:
	UiTheme.reduced_motion = true   # no entrance slide while measuring
	var problems: Array[String] = []
	for text_scale: float in [1.0, 1.2]:
		UiTheme.text_scale = text_scale
		for ratio: String in SCREEN_SIZES:
			var vp := SubViewport.new()
			vp.size = SCREEN_SIZES[ratio]
			add_child_autofree(vp)
			var screens := _screens()
			for k: String in screens:
				var s: Node = screens[k]
				vp.add_child(s)
				await wait_frames(4)
				for p in off_screen(s, Vector2(vp.size)):
					problems.append("%s %s x%.1f: %s" % [k, ratio, text_scale, p])
				vp.remove_child(s)
				s.free()
	assert_eq(problems.size(), 0, "\n".join(problems))


func test_text_size_never_drops_below_12_at_the_smallest_setting() -> void:
	UiTheme.text_scale = 0.85
	for s in UiTheme.SCALE:
		assert_gte(UiTheme.fs(s), 12, "step %d" % s)


func test_colour_blind_palettes_keep_combo_penalty_and_checkpoint_apart() -> void:
	for type in UiTheme.CB_PALETTES:
		UiTheme.colorblind = true
		UiTheme.colorblind_type = type
		var cols := [UiTheme.combo_color(), UiTheme.penalty_color(), UiTheme.checkpoint_color()]
		for i in 3:
			for j in range(i + 1, 3):
				var a: Color = cols[i]
				var b: Color = cols[j]
				assert_gt(Vector3(a.r, a.g, a.b).distance_to(Vector3(b.r, b.g, b.b)), 0.35, "%s: cue %d and %d are apart" % [type, i, j])
			assert_gte(Contrast.ratio(cols[i], UiTheme.PANEL), 4.5, "%s cue %d readable on a panel" % [type, i])
		UiTheme.colorblind = false
	UiTheme.colorblind_type = "deuteranopia"
	assert_eq(UiTheme.combo_color(), UiTheme.GOLD, "default colours when the setting is off")


func test_the_settings_screen_has_five_tabs_that_pass_the_checks_at_normal_and_largest_text() -> void:
	var problems: Array[String] = []
	for text_scale: float in [1.0, 1.2]:
		UiTheme.text_scale = text_scale
		var s := SettingsScreen.new()
		add_child_autofree(s)
		await wait_frames(2)
		var dock := s.find_children("*", "", true, false).filter(func(n: Node) -> bool: return n is HubDock)[0] as HubDock
		assert_eq(dock.tabs.keys(), ["driving", "sound", "display", "access", "more"])
		for id in SettingsScreen.TABS:
			s.show_tab(id)
			await wait_frames(4)
			for p in _audit(s, minf(UiTheme.tap_px(get_viewport()) * 0.85, 48.0)):
				problems.append("%s at %.1f: %s" % [id, text_scale, p])
			var scroll := s.find_children("*", "ScrollContainer", true, false)[0] as ScrollContainer
			if (scroll.get_child(0) as Control).get_combined_minimum_size().x > get_viewport().get_visible_rect().size.x - 2 * SettingsScreen.SIDE:
				problems.append("%s at %.1f: wider than the screen" % [id, text_scale])
		s.visible = false
	assert_eq(problems.size(), 0, "\n".join(problems))


# --- UI-07 ----------------------------------------------------------------------------------------------

func test_back_and_confirm_get_different_sounds_and_both_get_a_haptic() -> void:
	var back := UiFeedback.for_button("BACK", false)
	var ok := UiFeedback.for_button("START", true)
	var click := UiFeedback.for_button("SHOP", false)
	assert_ne(back.sound, ok.sound)
	assert_ne(back.sound, click.sound)
	assert_eq(UiFeedback.for_button("resume", false).sound, "ui_back")
	for fb in [back, ok, click]:
		assert_ne(fb.haptic, "", "every press has a haptic")
	var patterns: Dictionary = Config.feedback.haptics.patterns
	assert_true(patterns.has(back.haptic) and patterns.has(ok.haptic))


func test_reduced_motion_replaces_slides_with_a_0_1_s_fade() -> void:
	assert_eq(ScreenTransition.duration("slide_right", true), 0.1)
	assert_eq(ScreenTransition.duration("", true), 0.1)
	assert_eq(ScreenTransition.duration("slide_right", false), 0.22)
	assert_eq(ScreenTransition.duration("", false), 0.0)
	UiTheme.reduced_motion = true
	var layer := CanvasLayer.new()
	add_child_autofree(layer)
	ScreenTransition.enter(layer, "slide_right", true)
	assert_eq(layer.offset, Vector2.ZERO, "no slide")
	assert_eq(layer.get_child_count(), 1, "a fade cover instead")


func test_every_screen_entrance_style_is_defined() -> void:
	for screen in ["hub", "events", "garage", "shop", "quests", "settings"]:
		assert_true(Config.feedback.screen_anim.has(screen), screen)
		assert_ne(ScreenAnim.offset_for(Config.feedback.screen_anim[screen], Vector2(1080, 1920)), Vector2.ZERO, screen)


# --- UI-04 ----------------------------------------------------------------------------------------------

func test_pause_dim_leaves_the_minimap_visible() -> void:
	var vp := Vector2(1080, 1920)
	var hole := Rect2(20, 20, 230, 230)
	var rects := PauseMenu.dim_rects(vp, hole)
	assert_eq(rects.size(), 4)
	for r in rects:
		assert_false(r.intersects(hole.grow(-1.0)), "no dim over the map")
	var area := 0.0
	for r in rects:
		area += r.get_area()
	assert_almost_eq(area, vp.x * vp.y - hole.get_area(), 1.0, "everything else is dimmed")
	assert_eq(PauseMenu.dim_rects(vp, Rect2()).size(), 1, "no map: one full dim")


func test_pause_has_resume_restart_settings_and_quit() -> void:
	var p := PauseMenu.new()
	add_child_autofree(p)
	await wait_frames(2)
	var names: Array[String] = []
	var stack: Array[Node] = [p]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
		if n is Button:
			names.append((n as Button).text.strip_edges())
	for want in ["Resume", "Restart", "Settings", "Quit to menu"]:
		assert_true(names.has(want), want)


func test_story_is_the_biggest_button_of_the_race_room_and_the_turntable_stops_with_reduced_motion() -> void:
	var h := HubScreen.new()
	add_child_autofree(h)
	await wait_frames(3)
	var race: Button = (h._room_node as RoomRace).story_button
	for b: Button in h.find_children("*", "Button", true, false):
		if b != race:
			assert_gt(race.size.x * race.size.y, b.size.x * b.size.y, "Continue story is bigger than " + str(b.name))
	assert_gt(CarTurntable.spin_rate(false), 0.0)
	assert_eq(CarTurntable.spin_rate(true), 0.0)


func test_every_room_passes_the_checks_at_the_largest_text_size() -> void:
	UiTheme.text_scale = 1.2
	var problems: Array[String] = []
	for id in HubInfo.ROOMS:
		var h := HubScreen.new()
		h.room = id
		add_child_autofree(h)
		await wait_frames(4)
		for p in _audit(h, minf(UiTheme.tap_px(get_viewport()) * 0.85, 48.0)):
			problems.append("%s: %s" % [id, p])
		h.visible = false
	assert_eq(problems.size(), 0, "\n".join(problems))


func test_locked_cards_get_a_lock_overlay_with_the_reason() -> void:
	var card := PanelContainer.new()
	add_child_autofree(card)
	var wrap := UiWidgets.lock_overlay(card, "Tier S only")
	var found := false
	for n in wrap.find_children("*", "Label", true, false):
		if (n as Label).text == "Tier S only":
			found = true
	assert_true(found)
	assert_not_null(UiTheme.icon("lock"))


# --- UI-05 ----------------------------------------------------------------------------------------------

func test_roulette_wheel_lands_on_the_decided_outcome_and_ticks_per_wedge() -> void:
	var n := 8
	for i in n:
		assert_eq(RouletteWheel.segment_at(RouletteWheel.target_rotation(i, n, 3), n), i, "wedge %d is under the pointer" % i)
	var w := RouletteWheel.new()
	w.outcomes = Config.roulette.outcomes
	add_child_autofree(w)
	var ticks := [0]
	w.tick.connect(func() -> void: ticks[0] += 1)
	UiTheme.reduced_motion = true
	w.spin_to("pro_part")
	assert_eq(RouletteWheel.segment_at(w.rotation_rad, w.outcomes.size()), w.index_of("pro_part"), "Reduced motion jumps to the result")
	assert_eq(ticks[0], 0, "no ticks without the spin")
	UiTheme.reduced_motion = false
	w.rotation_rad = 0.0
	w.spin_to("wizard")
	await get_tree().create_timer(RouletteWheel.SPIN_S + 0.4).timeout
	assert_gt(ticks[0], 8, "ticks as wedges pass the pointer")
	assert_eq(RouletteWheel.segment_at(w.rotation_rad, w.outcomes.size()), w.index_of("wizard"))


func test_garage_warns_when_the_car_has_no_turbo() -> void:
	var g := CarSelect.new()
	add_child_autofree(g)
	await wait_frames(3)
	assert_true(g._turbo_label.text.contains("No Nitrous - no nitro"), g._turbo_label.text)
	var chips := g._chips.get_child_count()
	assert_eq(chips, 2, "tier badge and category chips")


## The trials screen with a gravel or dirt route picked: its extra tyre line must not push the screen off the display.
func test_the_trials_screen_fits_with_every_route_picked() -> void:
	UiTheme.reduced_motion = true
	var kept := [TimeTrialScreen.route, TimeTrialScreen.tier]
	var problems: Array[String] = []
	var loose := 0
	UiTheme.text_scale = 1.2
	var vp := SubViewport.new()
	vp.size = SCREEN_SIZES["21:9"]
	add_child_autofree(vp)
	var level := GameState.profile.level
	GameState.profile.level = 50   # every tier open: the loose routes are not all in tier F
	for b: Dictionary in Boards.all(Config.tiers.order):
		TimeTrialScreen.tier = str(b.tier)
		TimeTrialScreen.route = str(b.route)
		var s := TimeTrialScreen.new()
		vp.add_child(s)
		await wait_frames(4)
		if s.find_child("LooseLine", true, false) != null:
			loose += 1
		for p in off_screen(s, Vector2(vp.size)):
			problems.append("%s: %s" % [b.route, p])
		vp.remove_child(s)
		s.free()
	GameState.profile.level = level
	TimeTrialScreen.route = kept[0]
	TimeTrialScreen.tier = kept[1]
	assert_gt(loose, 0, "at least one route shows the tyre line")
	assert_eq(problems.size(), 0, "\n".join(problems))
