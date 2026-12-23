class_name ResultsScreen
extends CanvasLayer
## Results (UI mockup, screen 11): the event line, a big place readout (1ST), stars, a stats row (score count-up, time, best
## lap), the Drift Dollar breakdown (place, drift, first win, clean race) with the total, the XP bar, a level-up card, and RETRY /
## CONTINUE. show_race() takes the structured data of a race; show_results() keeps the simple title + lines form used by Pursuit,
## quests and the tutorial. Count-ups take at most feedback.results.count_up_s and a tap anywhere shows the final values;
## Reduced motion shows the final values at once. RETRY emits `retry`, CONTINUE emits `menu`.

signal retry
signal menu
signal replay

var can_replay := false     # GDM-21: set before show_*(); adds WATCH REPLAY

var _stars: StarRow
var _score_label: Label
var _dd_label: Label
var _xp_bar: ProgressBar
var _xp_label: Label
var _data: Dictionary = {}
var _t := 0.0
var _count_dur := 1.5
var _skipped := false
var _segments: Array[Dictionary] = []
var _flash_pending := false
var _dim: ColorRect
var _column: VBoxContainer


## Simple results: a title and text lines on a card (non-race modes).
func show_results(title: String, lines: Array[String], flash: bool = false) -> void:
	_build_shell()
	_column.add_child(UiWidgets.label(title, 48, &"Hero"))
	(_column.get_child(0) as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	(_column.get_child(0) as Label).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var card := UiWidgets.panel()
	var body := UiWidgets.label("\n".join(lines), 32)
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	card.add_child(body)
	_column.add_child(card)
	_buttons()
	_finish_build(flash)


## Race results. data: title, place, total, header, stars, score, dd, place_dd, drift_dd, first_win_dd, clean (bool), clean_dd,
## xp, style_mult, level_before, xp_before, xp_after, levels (Array of {level, dd, gold, tickets}), unlocks (Array[String]),
## lines (Array[String]: time, best lap, penalties), time_text, best_text.
func show_race(data: Dictionary, flash: bool = false) -> void:
	_data = data
	_build_shell()
	var cfg: Dictionary = Config.feedback.get("results", {})
	_count_dur = float(cfg.get("count_up_s", 1.5))
	var head := VBoxContainer.new()
	head.add_theme_constant_override("separation", 0)
	_column.add_child(head)
	var ev := UiWidgets.label(str(data.get("header", "")), 32, &"Bold", UiTheme.MUTED)
	ev.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.add_child(ev)
	var place := int(data.get("place", 0))
	var place_text := ("%d%s" % [place, RaceHud.ordinal(place)]).to_upper() if place > 0 else str(data.title).to_upper()
	var big := Label.new()
	big.text = place_text
	big.theme_type_variation = &"Hero"
	big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	big.add_theme_font_size_override("font_size", UiTheme.fs_hero())
	big.add_theme_color_override("font_color", UiTheme.GOLD)
	head.add_child(big)
	_stars = StarRow.new()
	_stars.custom_minimum_size = Vector2(540, 150)
	_stars.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_stars.earned = int(data.stars)
	_stars.pop_s = float(cfg.get("star_pop_s", 0.18))
	_stars.gap_s = float(cfg.get("star_gap_s", 0.22))
	_column.add_child(_stars)
	# stats row
	var stats := HBoxContainer.new()
	stats.alignment = BoxContainer.ALIGNMENT_CENTER
	stats.add_theme_constant_override("separation", 48)
	_column.add_child(stats)
	_score_label = _stat(stats, "SCORE", UiTheme.TEXT)
	_stat(stats, "TIME", UiTheme.TEXT).text = str(data.get("time_text", "-"))
	_stat(stats, "BEST LAP", UiTheme.CYAN_TEXT).text = str(data.get("best_text", "-"))
	# breakdown
	var panel := UiWidgets.panel()
	var pcol := VBoxContainer.new()
	pcol.add_theme_constant_override("separation", 20)
	panel.add_child(pcol)
	var brk := GridContainer.new()
	brk.columns = 3
	brk.add_theme_constant_override("h_separation", 24)
	brk.add_theme_constant_override("v_separation", 16)
	pcol.add_child(brk)
	_brk_row(brk, "Place", "", "+%s" % UiWidgets._num(int(data.place_dd)), UiTheme.TEXT)
	_brk_row(brk, "Drift", "", "+%s" % UiWidgets._num(int(data.drift_dd)), UiTheme.TEXT)
	if int(data.get("first_win_dd", 0)) > 0:
		_brk_row(brk, "First win", "NEW", "+%s" % UiWidgets._num(int(data.first_win_dd)), UiTheme.TEXT)
	if bool(data.get("clean", false)):
		var ck := HBoxContainer.new()
		ck.add_theme_constant_override("separation", 12)
		var cti := TextureRect.new()
		cti.texture = UiTheme.icon("check")
		cti.custom_minimum_size = Vector2(40, 40)
		cti.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		cti.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		cti.modulate = UiTheme.GREEN_TEXT
		cti.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ck.add_child(cti)
		ck.add_child(UiWidgets.label("Clean race", 32, &"Bold", UiTheme.GREEN_TEXT))
		brk.add_child(ck)
		brk.add_child(UiWidgets.label("no wall · no bump", 22, &"Muted"))
		var cv := UiWidgets.label("+10%% · +%s" % UiWidgets._num(int(data.clean_dd)), 32, &"Bold", UiTheme.GREEN_TEXT)
		cv.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		brk.add_child(cv)
	var rule := ColorRect.new()
	rule.color = UiTheme.LINE
	rule.custom_minimum_size = Vector2(0, 3)
	pcol.add_child(rule)
	var trow := HBoxContainer.new()
	pcol.add_child(trow)
	var tl := UiWidgets.label("Total", 48, &"Heading")
	tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	trow.add_child(tl)
	var total_pill := UiWidgets.pill("", "dd", 96, 48)
	_dd_label = (total_pill.get_child(0) as HBoxContainer).get_child(1) as Label
	trow.add_child(total_pill)
	_column.add_child(panel)
	# XP bar
	var xcol := VBoxContainer.new()
	xcol.add_theme_constant_override("separation", 12)
	_column.add_child(xcol)
	var xrow := HBoxContainer.new()
	xcol.add_child(xrow)
	_xp_label = UiWidgets.label("", 32, &"Bold")
	_xp_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	xrow.add_child(_xp_label)
	var xp_txt := "+%d XP" % int(data.xp)
	if float(data.get("style_mult", 1.0)) > 1.001:
		xp_txt += "  style x%.2f" % float(data.style_mult)
	xrow.add_child(UiWidgets.label(xp_txt, 32, &"Bold", UiTheme.CYAN_TEXT))
	_xp_bar = UiWidgets.bar(0.0, null, 32)
	xcol.add_child(_xp_bar)
	# level-up and tier unlocks
	for up: Dictionary in data.get("levels", []):
		_column.add_child(_level_card(up, data))
	_buttons()
	_segments = ResultsCalc.xp_segments(int(data.level_before), int(data.xp_before), int(data.xp_after), (data.get("levels", []) as Array).size(), func(l: int) -> int: return Economy.xp_to_next(l, Config.economy))
	_flash_pending = flash
	_finish_build(false)
	_apply(0.0)
	if UiTheme.reduced_motion:
		_skip()


func _stat(parent: Control, caption: String, color: Color) -> Label:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(col)
	var c := UiWidgets.label(caption, 22, &"Bold", UiTheme.MUTED)
	c.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(c)
	var v := UiWidgets.label("", 48, &"Heading", color)
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(v)
	return v


func _brk_row(grid: GridContainer, name_text: String, mid: String, value: String, color: Color) -> void:
	grid.add_child(UiWidgets.label(name_text, 32, &"Muted"))
	grid.add_child(UiWidgets.label(mid, 22, &"Bold", UiTheme.GOLD))
	var v := UiWidgets.label(value, 32, &"Bold", color)
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_child(v)


func _level_card(up: Dictionary, data: Dictionary) -> Control:
	var card := UiWidgets.panel(UiTheme.GOLD)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	card.add_child(row)
	row.add_child(UiWidgets.label(str(int(up.level)), 96, &"Hero", UiTheme.GOLD))
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(col)
	col.add_child(UiWidgets.label("Level up!", 48, &"Heading"))
	var cap := "+%d DD  ·  +1 parts package" % int(up.dd)
	if int(up.get("gold", 0)) > 0:
		cap += "  ·  +%d Gold  ·  +%d ticket" % [int(up.gold), int(up.get("tickets", 0))]
	for tier in data.get("unlocks", []):
		if Config.tier_unlock_level(str(tier)) == int(up.level):
			cap = "Tier %s unlocked · new cars in Garage" % tier
	var cl := UiWidgets.label(cap, 22, &"Muted")
	cl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(cl)
	for tier in data.get("unlocks", []):
		if Config.tier_unlock_level(str(tier)) == int(up.level):
			row.add_child(UiWidgets.tier_badge(str(tier), 88))
	return card


# --- layout ---------------------------------------------------------------------------------------------

func _build_shell() -> void:
	layer = 30
	_dim = ColorRect.new()
	_dim.color = UiTheme.BG
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dim.gui_input.connect(_on_tap)
	add_child(_dim)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var inset := SafeArea.insets(get_viewport())
	margin.add_theme_constant_override("margin_left", 48 + int(inset.x))
	margin.add_theme_constant_override("margin_right", 48 + int(inset.z))
	margin.add_theme_constant_override("margin_top", 40 + int(inset.y))
	margin.add_theme_constant_override("margin_bottom", 40 + int(inset.w))
	add_child(margin)
	_column = VBoxContainer.new()
	_column.alignment = BoxContainer.ALIGNMENT_CENTER
	_column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_column.add_theme_constant_override("separation", 24)
	margin.add_child(_column)
	margin.theme = UiTheme.get_theme()


func _buttons() -> void:
	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_column.add_child(sp)
	if can_replay:
		var w := UiWidgets.button("WATCH REPLAY", "secondary", UiTheme.BTN_SECONDARY, 48)
		w.pressed.connect(func() -> void: replay.emit())
		_column.add_child(w)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	_column.add_child(row)
	var r := UiWidgets.button("RETRY", "secondary", UiTheme.BTN_PRIMARY, 48)
	r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.pressed.connect(func() -> void: retry.emit())
	row.add_child(r)
	var c := UiWidgets.button("CONTINUE", "primary", UiTheme.BTN_PRIMARY, 48)
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.size_flags_stretch_ratio = 1.4
	c.pressed.connect(func() -> void: menu.emit())
	row.add_child(c)


func _finish_build(flash: bool) -> void:
	UiTheme.finalize(_column)
	ScreenTransition.enter(self, "rise", UiTheme.reduced_motion)
	if flash and not UiTheme.reduced_motion:   # level-up screen flash
		_flash(Config.feedback.vfx.levelup_flash_s)


func _flash(secs: float) -> void:
	var fl := ColorRect.new()
	fl.color = UiTheme.FLASH
	fl.set_anchors_preset(Control.PRESET_FULL_RECT)
	fl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fl)
	var tw := fl.create_tween()
	tw.tween_property(fl, "color:a", 0.0, float(secs))
	tw.tween_callback(fl.queue_free)


# --- count-up -------------------------------------------------------------------------------------------

func _on_tap(ev: InputEvent) -> void:
	if (ev is InputEventMouseButton and ev.pressed) or (ev is InputEventScreenTouch and ev.pressed):
		_skip()


## Shows every final value now (a tap, or Reduced motion).
func _skip() -> void:
	if _skipped:
		return
	_skipped = true
	_t = 1.0e6
	_stars.instant = true
	_apply(_t)
	set_process(false)
	if _flash_pending and not UiTheme.reduced_motion:
		_flash_pending = false


func _process(dt: float) -> void:
	if _data.is_empty():
		return
	_t += dt
	_apply(_t)
	var xp_total := float(Config.feedback.get("results", {}).get("xp_fill_s", 1.0))
	if _t > maxf(_count_dur, xp_total) + 0.2:
		set_process(false)


func _apply(t: float) -> void:
	if _data.is_empty():
		return
	_score_label.text = UiWidgets._num(ResultsCalc.count_value(int(_data.score), t, _count_dur))
	_dd_label.text = UiWidgets._num(ResultsCalc.count_value(int(_data.dd), t, _count_dur))
	var dur := maxf(float(Config.feedback.get("results", {}).get("xp_fill_s", 1.0)), 0.01)
	var k := clampf(t / dur, 0.0, 1.0)
	var n := _segments.size()
	var seg_i := mini(int(k * n), n - 1)
	var local := clampf(k * n - seg_i, 0.0, 1.0) if k < 1.0 else 1.0
	var seg: Dictionary = _segments[seg_i]
	_xp_bar.value = lerpf(float(seg.from), float(seg.to), local)
	_xp_label.text = "Level %d" % (int(_data.level_before) + seg_i)
	if seg_i > 0 and _flash_pending and not UiTheme.reduced_motion:
		_flash_pending = false
		_flash(float(Config.feedback.vfx.levelup_flash_s))
