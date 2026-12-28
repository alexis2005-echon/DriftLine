class_name ResultsScreen
extends CanvasLayer
## UI-25 results in steps over a picture of the best moment: place, then time, score and best speed counting up; then stars and
## the leaderboard; then Drift Dollars and XP; then CONTINUE, RESTART and REPLAY ease in at the bottom. A tap jumps to the next
## step; Reduced motion shows everything at once. show_race() takes the structured data of a race; show_results() is the
## simple title + lines card of quests and the tutorial. Timings: feedback.results. RESTART emits `retry`, CONTINUE `menu`.

signal retry
signal menu
signal replay
signal photo             # UI-26

const SIDE_W := 960.0      # landscape: place, payout and buttons stand beside the board

var can_replay := false     # GDM-21: set before show_*(); adds REPLAY

var _stars: StarRow
var _score_label: Label
var _dd_label: Label
var _xp_bar: ProgressBar
var _xp_label: Label
var _data: Dictionary = {}
var _cfg: Dictionary = {}
var _t := 0.0
var _place: Label
var _header: Label
var _first: VBoxContainer       # step 1
var _second: VBoxContainer      # step 2 on
var _stats: Array = []
var _stat_labels: Array[Label] = []
var _board: VBoxContainer
var _details: Control
var _reward_box: VBoxContainer
var _acts: BoxContainer
var _side: VBoxContainer        # race results only
var _photo: TextureRect
var _veil: ColorRect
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


## Race results, in steps (UI-25). data: title, place, header, stars, stats ([{label, value, kind}], kind time | points |
## speed), board (ResultsCalc.board rows with "name", empty for a Pursuit), score, time_text, dd, place_dd, drift_dd,
## first_win_dd, clean (bool), clean_dd, xp, style_mult, level_before, xp_before, xp_after, levels (Array of {level, dd, gold,
## tickets}), goals ([{text, done, note}], star_bits, items, next: a story event, GDM-22), trial (GDM-18: runs, next_medal),
## unlocks (Array[String]), lines (Array[String]: best lap, penalties).
func show_race(data: Dictionary, flash: bool = false) -> void:
	_data = data
	_cfg = Config.feedback.get("results", {})
	_count_dur = float(_cfg.get("count_up_s", 0.9))
	_build_shell()
	_build_photo()
	var cols := UiWidgets.columns(_column, SIDE_W, 48)
	for c: Control in [cols[0].get_parent(), cols[0], cols[1]]:
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE   # a tap goes through to the next step
	var main := cols[0]
	_side = cols[1]
	var place := int(data.get("place", 0))
	var big := Label.new()
	big.text = "%d%s" % [place, RaceHud.ordinal(place)] if place > 0 else str(data.title)
	big.theme_type_variation = &"Hero"
	big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	big.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if place <= 0 else TextServer.AUTOWRAP_OFF
	big.add_theme_font_size_override("font_size", UiTheme.fs_hero() if place > 0 else UiTheme.fs(96))
	big.add_theme_color_override("font_color", UiTheme.GOLD)
	big.add_theme_constant_override("outline_size", UiTheme.OUTLINE * 6)
	big.add_theme_color_override("font_outline_color", UiTheme.INK)
	_side.add_child(big)
	_place = big
	_header = UiWidgets.label(str(data.get("header", "")), 32, &"Bold")
	_header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_header.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_side.add_child(_header)
	var push := Control.new()
	push.size_flags_vertical = Control.SIZE_EXPAND_FILL
	push.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_side.add_child(push)
	# step 1: the three numbers, big, over the lower part of the picture
	_first = VBoxContainer.new()
	_first.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_first.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_first.alignment = BoxContainer.ALIGNMENT_END
	_first.add_theme_constant_override("separation", 24)
	main.add_child(_first)
	_stats = data.get("stats", [{"label": "Time", "text": str(data.get("time_text", "-"))}, {"label": "Score", "value": int(data.score), "kind": "points"}])
	for st: Dictionary in _stats:
		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_first.add_child(row)
		var cap := UiWidgets.label(str(st.label), 48, &"Bold")
		cap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cap.size_flags_vertical = Control.SIZE_SHRINK_END
		row.add_child(cap)
		var v := UiWidgets.label("", 96, &"Hero")
		row.add_child(v)
		_stat_labels.append(v)
		if st.get("kind", "") == "points":
			_score_label = v
	if _score_label == null:
		_score_label = _stat_labels[0]
	for l in data.get("lines", []):
		var ll := UiWidgets.label(str(l), 32, &"Bold")
		ll.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_first.add_child(ll)
	# step 2 and 3
	_second = VBoxContainer.new()
	_second.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_second.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_second.add_theme_constant_override("separation", 20)
	_second.visible = false
	main.add_child(_second)
	var tally := HBoxContainer.new()
	tally.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tally.add_theme_constant_override("separation", 32)
	_second.add_child(tally)
	_stars = StarRow.new()
	_stars.custom_minimum_size = Vector2(420, 116)
	_stars.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_stars.earned = int(data.stars)
	_stars.pop_s = float(_cfg.get("star_pop_s", 0.18))
	_stars.gap_s = float(_cfg.get("star_gap_s", 0.22))
	tally.add_child(_stars)
	var small := HBoxContainer.new()
	small.mouse_filter = Control.MOUSE_FILTER_IGNORE
	small.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tally.add_child(small)
	for st: Dictionary in _stats:
		_stat(small, str(st.label), UiTheme.TEXT).text = _stat_text(st, INF)
	_board = VBoxContainer.new()
	_board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_board.add_theme_constant_override("separation", 10)
	_second.add_child(_board)
	if data.has("goals"):   # GDM-22: the three goals take the leaderboard's place, which moves under DETAILS
		_stars.bits = int(data.star_bits)
		for g: Dictionary in data.goals:
			_board.add_child(_goal_row(g))
	elif data.has("rows"):   # GDM-30, GDM-29: [text, value, good]
		_stars.visible = int(data.stars) >= 0
		for r: Array in data.rows:
			_board.add_child(TougeCard.row(r))
	elif data.get("trial", false):
		_trial_rows(data)
	else:
		for r: Dictionary in data.get("board", []):
			_board.add_child(_board_row(r))
	_details = _breakdown()
	_details.visible = _board.get_child_count() == 0
	_second.add_child(_details)
	_side.add_child(_rewards())
	_reward_box.visible = false
	_buttons()
	if can_replay:
		_add_photo_button()
	_segments = ResultsCalc.xp_segments(int(data.level_before), int(data.xp_before), int(data.xp_after), (data.get("levels", []) as Array).size(), func(l: int) -> int: return Economy.xp_to_next(l, Config.economy))
	_flash_pending = flash
	UiTheme.finalize(_column)
	ScreenTransition.enter(self, "rise", UiTheme.reduced_motion)
	_apply()
	if UiTheme.reduced_motion:
		_skip()


## UI-25: the picture behind the numbers. Null keeps the plain backdrop.
func set_photo(tex: Texture2D) -> void:
	if _photo == null or tex == null:
		return
	_photo.texture = tex
	if _skipped and _photo_btn != null:
		_photo_btn.visible = true
	if UiTheme.reduced_motion:
		_photo.modulate.a = 1.0
		return
	_photo.pivot_offset = _photo.size * 0.5
	_photo.scale = Vector2.ONE * 1.12
	var tw := create_tween().set_parallel()
	tw.tween_property(_photo, "modulate:a", 1.0, 0.35)
	tw.tween_property(_photo, "scale", Vector2.ONE, 14.0).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)


func _build_photo() -> void:
	_photo = TextureRect.new()
	_photo.set_anchors_preset(Control.PRESET_FULL_RECT)
	_photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_photo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_photo.modulate.a = 0.0
	_dim.add_child(_photo)
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.3, 0.5, 0.85])
	g.colors = PackedColorArray([UiTheme.faded(UiTheme.BG, 0.75), UiTheme.faded(UiTheme.BG, 0.0), UiTheme.faded(UiTheme.BG, 0.0), UiTheme.faded(UiTheme.BG, 0.88)])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.width = 8
	gt.height = 256
	gt.fill_to = Vector2(0, 1)
	var grad := TextureRect.new()
	grad.texture = gt
	grad.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	grad.set_anchors_preset(Control.PRESET_FULL_RECT)
	grad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dim.add_child(grad)
	_veil = ColorRect.new()
	_veil.color = UiTheme.faded(UiTheme.BG, 0.78)
	_veil.modulate.a = 0.0
	_veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dim.add_child(_veil)


var _photo_btn: Button


## The camera in the corner: photo mode at the best moment. Only this button opens it (UI-26); a tap anywhere else only steps.
func _add_photo_button() -> void:
	_photo_btn = UiWidgets.icon_btn("camera")
	_photo_btn.name = "Photo"
	_photo_btn.tooltip_text = "Photo mode"
	var inset := SafeArea.insets(get_viewport())
	_photo_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_photo_btn.offset_left = -UiTheme.BTN_SECONDARY - 40.0 - inset.z
	_photo_btn.offset_right = -40.0 - inset.z
	_photo_btn.offset_top = 40.0 + inset.y
	_photo_btn.offset_bottom = _photo_btn.offset_top + UiTheme.BTN_SECONDARY
	_photo_btn.visible = false
	_photo_btn.theme = UiTheme.get_theme()
	_photo_btn.pressed.connect(func() -> void: photo.emit())
	add_child(_photo_btn)


func _stat_text(st: Dictionary, t: float) -> String:
	if st.has("text"):
		return str(st.text)
	var k := 1.0 - pow(1.0 - clampf(t / maxf(_count_dur, 0.01), 0.0, 1.0), 3.0)
	match str(st.get("kind", "")):
		"time":
			return RaceHud.fmt_time(float(st.value) * k)
		"speed":
			return "%d km/h" % roundi(float(st.value) * k)
	return UiWidgets._num(ResultsCalc.count_value(int(st.value), t, _count_dur))


## A star goal: met or not, and what happened.
func _goal_row(g: Dictionary) -> PanelContainer:
	var pc := _row_box(UiTheme.PANEL)
	var row := pc.get_child(0) as HBoxContainer
	var ic := TextureRect.new()
	ic.texture = UiTheme.icon("star")
	ic.modulate = UiTheme.GOLD if g.done else UiTheme.LINE
	ic.custom_minimum_size = Vector2(56, 56)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(ic)
	var t := UiWidgets.label(str(g.text), 32, &"Bold")
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(t)
	row.add_child(UiWidgets.label(str(g.note), 32, &"Bold", UiTheme.GREEN_TEXT if g.done else UiTheme.WARN_TEXT))
	return pc


## The best times on the board and the next medal.
func _trial_rows(data: Dictionary) -> void:
	if str(data.next_medal) != "":
		var pc := _row_box(UiTheme.PANEL)
		pc.get_child(0).add_child(UiWidgets.label("Next medal", 32, &"Muted"))
		var v := UiWidgets.label(str(data.next_medal), 32, &"Bold", UiTheme.GOLD)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		pc.get_child(0).add_child(v)
		_board.add_child(pc)
	for line: String in data.get("runs", []):
		var pc := _row_box(UiTheme.PANEL)
		pc.get_child(0).add_child(UiWidgets.label(line, 32, &"Bold"))
		_board.add_child(pc)


func _row_box(fill: Color) -> PanelContainer:
	var pc := PanelContainer.new()
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.set_corner_radius_all(UiTheme.RADIUS)
	sb.content_margin_left = 28
	sb.content_margin_right = 28
	sb.content_margin_top = 18
	sb.content_margin_bottom = 18
	pc.add_theme_stylebox_override("panel", sb)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 24)
	pc.add_child(row)
	return pc


## The player's row is orange with dark text; a rival still on the road shows "about".
func _board_row(r: Dictionary) -> PanelContainer:
	var me := int(r.car) == 0
	var pc := PanelContainer.new()
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = UiTheme.ORANGE if me else UiTheme.PANEL
	sb.set_corner_radius_all(UiTheme.RADIUS)
	sb.content_margin_left = 28
	sb.content_margin_right = 28
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
	pc.add_theme_stylebox_override("panel", sb)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 24)
	pc.add_child(row)
	var ink := UiTheme.INK if me else UiTheme.TEXT
	var n := UiWidgets.label(str(int(r.place)), 48, &"Heading", ink)
	n.custom_minimum_size = Vector2(56, 0)
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	row.add_child(n)
	var who := UiWidgets.label(str(r.name), 32, &"Bold", ink)
	who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	who.clip_text = true
	row.add_child(who)
	var about := "about " if bool(r.about) else ""
	var txt := about + RaceHud.fmt_time(float(r.time)) if int(r.place) == 1 else "%s+%.1f s" % [about, float(r.gap)]
	if r.get("dnf", false):
		txt = "DNF"
	row.add_child(UiWidgets.label(txt, 32, &"Bold", ink))
	return pc


## Drift Dollars, XP and level-ups. DETAILS swaps the leaderboard for the full payout.
func _rewards() -> Control:
	_reward_box = VBoxContainer.new()
	_reward_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_reward_box.add_theme_constant_override("separation", 16)
	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_theme_constant_override("separation", 24)
	_reward_box.add_child(top)
	var pill := UiWidgets.pill("", "dd", 96, 48)
	_dd_label = (pill.get_child(0) as HBoxContainer).get_child(1) as Label
	pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(pill)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(gap)
	if _board.get_child_count() > 0 and not _data.get("trial", false):
		var d := UiWidgets.button("DETAILS", "secondary", UiTheme.BTN_SECONDARY, 32)
		d.name = "Details"
		d.pressed.connect(func() -> void:
			_details.visible = not _details.visible
			_board.visible = not _details.visible
			d.text = ("GOALS" if _data.has("goals") else ("RESULT" if _data.has("rows") else "LEADERBOARD")) if _details.visible else "DETAILS")
		top.add_child(d)
	var xrow := HBoxContainer.new()
	xrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_reward_box.add_child(xrow)
	_xp_label = UiWidgets.label("", 32, &"Bold")
	_xp_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	xrow.add_child(_xp_label)
	var xp_txt := "+%d XP" % int(_data.xp)
	if float(_data.get("style_mult", 1.0)) > 1.001:
		xp_txt += ", style x%.2f" % float(_data.style_mult)
	xrow.add_child(UiWidgets.label(xp_txt, 32, &"Bold", UiTheme.CYAN_TEXT))
	_xp_bar = UiWidgets.bar(0.0, null, 24)
	_reward_box.add_child(_xp_bar)
	if int(_data.get("gold", 0)) > 0:
		top.add_child(UiWidgets.pill("+%d" % int(_data.gold), "au", 96, 48))
		top.move_child(top.get_child(-1), 1)
	if not (_data.get("items", []) as Array).is_empty():   # what a King or a full chapter gives
		var won := UiWidgets.panel(UiTheme.GOLD)
		var wl := UiWidgets.label("You won: %s" % ", ".join(_data.items), 32, &"Bold")
		wl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		won.add_child(wl)
		_reward_box.add_child(won)
	var ups: Array = _data.get("levels", [])
	if not ups.is_empty():   # several at once show as the last one
		_reward_box.add_child(_level_card(ups[-1], _data))
	return _reward_box


## The full payout: place, drift, first win, clean race, total.
func _breakdown() -> Control:
	var panel := UiWidgets.panel()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var brk := GridContainer.new()
	brk.mouse_filter = Control.MOUSE_FILTER_IGNORE
	brk.columns = 3
	brk.add_theme_constant_override("h_separation", 24)
	brk.add_theme_constant_override("v_separation", 16)
	panel.add_child(brk)
	_brk_row(brk, str(_data.get("pay_label", "Place")), "", "+%s" % UiWidgets._num(int(_data.place_dd)), UiTheme.TEXT)
	_brk_row(brk, "Drift", "", "+%s" % UiWidgets._num(int(_data.drift_dd)), UiTheme.TEXT)
	if int(_data.get("first_win_dd", 0)) > 0:
		_brk_row(brk, "First win", "NEW", "+%s" % UiWidgets._num(int(_data.first_win_dd)), UiTheme.TEXT)
	if int(_data.get("story_dd", 0)) > 0:
		_brk_row(brk, "Story", "", "+%s" % UiWidgets._num(int(_data.story_dd)), UiTheme.TEXT)
	if bool(_data.get("clean", false)):
		_brk_row(brk, "Clean race", "+10%", "+%s" % UiWidgets._num(int(_data.clean_dd)), UiTheme.GREEN_TEXT)
	if _data.has("weather"):
		_brk_row(brk, str(_data.weather.name), "+%d%%" % roundi(float(_data.weather.pct) * 100.0) if _data.weather.earned else "Top three only", "+%s" % UiWidgets._num(int(_data.weather.dd)), UiTheme.CYAN_TEXT)
	_brk_row(brk, "Total", "", UiWidgets._num(int(_data.dd)), UiTheme.GOLD)
	return panel


func _stat(parent: Control, caption: String, color: Color) -> Label:
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 0)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(col)
	var c := UiWidgets.label(caption, 28, &"Bold", UiTheme.MUTED)
	c.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(c)
	var v := UiWidgets.label("", 48, &"Heading", color)
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(v)
	return v


func _brk_row(grid: GridContainer, name_text: String, mid: String, value: String, color: Color) -> void:
	grid.add_child(UiWidgets.label(name_text, 32, &"Muted"))
	grid.add_child(UiWidgets.label(mid, 28, &"Bold", UiTheme.GOLD))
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
	var cap := "+%d DD, +1 parts package" % int(up.dd)
	if int(up.get("gold", 0)) > 0:
		cap += ", +%d Gold, +%d ticket" % [int(up.gold), int(up.get("tickets", 0))]
	for tier in data.get("unlocks", []):
		if Config.tier_unlock_level(str(tier)) == int(up.level):
			cap = "Tier %s unlocked, new cars in the shop" % tier
	var cl := UiWidgets.label(cap, 28, &"Muted")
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


## CONTINUE, then RESTART and REPLAY below everything else: one row beside a race board, stacked under a plain card.
func _buttons() -> void:
	var beside := _side != null
	if not beside:
		var sp := Control.new()
		sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
		sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_column.add_child(sp)
	_acts = BoxContainer.new()
	_acts.vertical = not beside
	_acts.visible = not beside
	_acts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_acts.add_theme_constant_override("separation", 24)
	(_side if beside else _column).add_child(_acts)
	var c := UiWidgets.button(str(_data.get("next", "CONTINUE")), "primary", UiTheme.BTN_PRIMARY, 48)
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.pressed.connect(func() -> void: menu.emit())
	_acts.add_child(c)
	var row: BoxContainer = _acts
	if not beside:
		row = HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", 24)
		_acts.add_child(row)
	var r := UiWidgets.button(str(_data.get("again", "RESTART")), "secondary", UiTheme.BTN_SECONDARY, 48)
	r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.pressed.connect(func() -> void: retry.emit())
	row.add_child(r)
	if can_replay:
		var w := UiWidgets.button("REPLAY", "secondary", UiTheme.BTN_SECONDARY, 48)
		w.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		w.pressed.connect(func() -> void: replay.emit())
		row.add_child(w)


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


# --- the steps ------------------------------------------------------------------------------------------

func _on_tap(ev: InputEvent) -> void:
	if (ev is InputEventMouseButton and ev.pressed) or (ev is InputEventScreenTouch and ev.pressed):
		next_step()


## 0 numbers counting, 1 numbers done, 2 leaderboard, 3 buttons.
func step() -> int:
	if _t >= _at("buttons_s"):
		return 3
	if _t >= _at("board_s"):
		return 2
	return 1 if _t >= _stats_done() else 0


func _at(key: String) -> float:
	return float(_cfg.get(key, 0.0))


func _stats_done() -> float:
	return _at("stat_first_s") + _at("stat_gap_s") * maxi(_stats.size() - 1, 0) + _count_dur


## A tap: first the final numbers, then the leaderboard, then everything.
func next_step() -> void:
	if _data.is_empty() or _skipped:
		return
	match step():
		0:
			_t = _stats_done()
		1:
			_t = _at("board_s")
		_:
			_skip()
			return
	_apply()


## Every final value and every part now (Reduced motion, or the last tap).
func _skip() -> void:
	if _skipped:
		return
	_skipped = true
	_t = 1.0e6
	_stars.instant = true
	_flash_pending = false
	_apply()
	if _photo_btn != null and _photo.texture != null:
		_photo_btn.visible = true
	set_process(false)


func _process(dt: float) -> void:
	if _data.is_empty():
		return
	_t += dt
	_apply()
	if _photo_btn != null and not _photo_btn.visible and step() >= 1 and _photo.texture != null:
		_photo_btn.visible = true
	if _t > _at("buttons_s") + 2.0:
		set_process(false)


## 0..1 ease of a part that starts at `from`; back = a small overshoot.
func _ease(from: float, back: bool = false) -> float:
	if _skipped:
		return 1.0
	var k := clampf((_t - from) / maxf(_at("ease_s"), 0.01), 0.0, 1.0)
	return Tween.interpolate_value(0.0, 1.0, k, 1.0, Tween.TRANS_BACK if back else Tween.TRANS_CUBIC, Tween.EASE_OUT)


## Fades a part in and lets it slide up; drawn offset only, so containers and taps ignore it.
func _part(c: Control, from: float, rise: float, back: bool = false) -> void:
	var k := _ease(from, back)
	c.modulate.a = clampf(k, 0.0, 1.0)
	c.offset_transform_enabled = k != 1.0
	c.offset_transform_visual_only = true
	c.offset_transform_position = Vector2(0, (1.0 - k) * rise)


func _apply() -> void:
	if _data.is_empty():
		return
	var lk := _ease(0.05, true)
	_place.offset_transform_enabled = lk != 1.0
	_place.offset_transform_visual_only = true
	_place.offset_transform_scale = Vector2.ONE * lerpf(1.6, 1.0, lk)
	_place.modulate.a = clampf(lk, 0.0, 1.0)
	for i in _stats.size():
		var from := _at("stat_first_s") + _at("stat_gap_s") * i
		_stat_labels[i].text = _stat_text(_stats[i], _t - from)
		_part(_stat_labels[i].get_parent() as Control, from, 60.0)
	var second := _t >= _at("board_s")
	if second != _second.visible:
		_second.visible = second
		_first.visible = not second
		_header.visible = not second
		_reward_box.visible = second
		_acts.visible = second
		_place.add_theme_font_size_override("font_size", UiTheme.fs(96) if second else (UiTheme.fs_hero() if int(_data.get("place", 0)) > 0 else UiTheme.fs(96)))
		_stars.reveal_t = 0.0
	_veil.modulate.a = _ease(_at("board_s")) if second else 0.0
	if not second:
		return
	var rows := _board.get_children()
	for i in rows.size():        # from last to first
		_part(rows[i] as Control, _at("board_s") + 0.1 + _at("row_gap_s") * (rows.size() - 1 - i), 70.0)
	_part(_reward_box, _at("rewards_s"), 40.0)
	_part(_acts, _at("buttons_s"), 120.0, true)
	_set_live(_acts, _t >= _at("buttons_s"))
	var t := _t - _at("rewards_s")
	_dd_label.text = UiWidgets._num(ResultsCalc.count_value(int(_data.dd), t, _count_dur))
	var k := clampf(t / maxf(_at("xp_fill_s"), 0.01), 0.0, 1.0)
	var n := _segments.size()
	var seg_i := mini(int(k * n), n - 1)
	var local := clampf(k * n - seg_i, 0.0, 1.0) if k < 1.0 else 1.0
	var seg: Dictionary = _segments[seg_i]
	_xp_bar.value = lerpf(float(seg.from), float(seg.to), local)
	_xp_label.text = "Level %d" % (int(_data.level_before) + seg_i)
	if seg_i > 0 and _flash_pending and not UiTheme.reduced_motion:
		_flash_pending = false
		_flash(float(Config.feedback.vfx.levelup_flash_s))


## Buttons that have not come in yet let a tap through to the next step.
func _set_live(box: Control, on: bool) -> void:
	for b in box.find_children("*", "Button", true, false):
		(b as Button).mouse_filter = Control.MOUSE_FILTER_STOP if on else Control.MOUSE_FILTER_IGNORE
