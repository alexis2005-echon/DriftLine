class_name RaceHud
extends CanvasLayer
## Race HUD (UI-02, UI-03, UI-22), landscape. Top left: one see-through bar (place, laps or distance, time, pause) with the
## message slot under it, which shows one thing at a time. Top right: the map without a background. In the middle: the
## curve arrow and the drift score over the road. At the bottom: the race buttons, with the speed between the thumbs. Built inside the OS safe area. The race buttons are
## pictures (TouchControls) whose fingers RaceInput reads, so no Control in the bottom 35% may take a touch; only the pause
## button in the bar is a Button.

signal pause_pressed
signal skip_pressed
signal view_pressed

const SIGHT_NONE := 0      # GDM-15: what the nearest rival ahead knows about the player
const SIGHT_SEES := 1
const SIGHT_LOST := 2
const MAP_W := 326
const MAP_H := 280
const BAR_W := 860             # the bar and the slot under it: the middle of the screen stays free
const SLOT_H := 152
const ROW_GAP := 26
const TOTAL_S := 2.0       # the drift total stays this long after a drift

var left_handed := false         # pause, map and headlight side

var _root: Control
var _col: VBoxContainer
var _bar: PanelContainer
var _dividers: Array[ColorRect] = []
var _bar_row: HBoxContainer
var _cells: HBoxContainer       # everything in the bar but the pause button
var _place: Label               # place, or the time left in Pursuit
var _place_sub: Label
var _place_of: Label
var _mid: Label
var _mid_right: Label
var _mid_bar: SegBar
var _escape: SegBar
var _time: Label                # race time, or the gap in Pursuit
var _penalty: Label
var _pause: Button
var _row: HBoxContainer
var _corner: HBoxContainer      # game time and view button, under the map
var _slot_col: VBoxContainer
var _slot: Control
var _wanted := {}               # slot message -> does it want to show
var _info: Label                # quest and test drive text
var _right: VBoxContainer
var _map: MiniMap
var _chip_time: Label           # ENV-10
var _view: Button
var _alert: PanelContainer        # GDM-31: roadblock, spikes, heat: the most urgent message
var _alert_text: Label
var _alert_left := 0.0
var _mark: SuspectMark            # pursuit: the health over the suspect, or the way to it
var _hunted: Label                # race pursuit: who is still driving
var _heat: PanelContainer         # three blue and red lamps under the message slot
var _heat_lamps: Array[TextureRect] = []
var _heat_n := 0
var _heat_t := 0.0
var _beside: Array[Control] = []   # GDM-34: a car beside the player that the camera cannot see, left and right
var _behind: PanelContainer        # GDM-31: how far back the police are
var _behind_text: Label
var _arrow: CurveArrow          # UI-22
var _notes := CurveNotes.new()
var _track: Track
var _arrow_on := false
var _centre: VBoxContainer
var _score: Label
var _total: PanelContainer
var _total_text: Label
var _total_left := 0.0
var _combo: PanelContainer      # combo pill: xN badge, COMBO, 5-step meter
var _combo_x: Label
var _combo_steps: Array[ColorRect] = []
var _banner: PanelContainer
var _banner_icon: TextureRect
var _banner_text: Label
var _banner_sub: Label
var _steer_hint: PanelContainer
var _hint_left := 8.0
var _pop_icons: Array[TextureRect] = []
var _hint_panel: PanelContainer
var _hint: Label
var _skip: Button
var _big: Label
var _gauge: SpeedGauge
var tyre_set := {}           # the tyres on the car, set by the race; {} = no wear in this mode
var tyre_road := ""          # the road type the event is worn on
var _slowed: PanelContainer
var _slowed_left := 0.0
var _slip_chip: PanelContainer   # GDM-19
var _slip_bar: SegBar
var _slip_word: Label
var _controls: TouchControls   # GDM-03 race buttons
var _sight: PanelContainer     # "Sees you" / "Lost you" over the nearest rival ahead
var _sight_text: Label
var _sight_state := SIGHT_NONE
var _rival: PanelContainer      # GDM-27: driver and type of the nearest rival ahead
var _rival_face: TextureRect
var _rival_name: Label
var _rival_icon: TextureRect
var _rival_type: Label
var _rival_bar: SegBar
var _rival_id := ""
var _hidden: PanelContainer
var _hidden_text: Label
var _hidden_left := 0.0
var _radio: PanelContainer      # GDM-16: a line from the story's cast, least urgent of the messages
var _radio_who: Label
var _radio_text: Label
var _radio_left := 0.0
var _pool := PopupPool.new()
var _pop_labels: Array[Label] = []
var _last_banked := 0.0
var _banner_left := 0.0
var _acc := 0.0
var _car: CarController
var _pursuit := false


func _ready() -> void:
	layer = 9
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	var inset := SafeArea.insets(get_viewport())
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 32 + int(inset.x))
	margin.add_theme_constant_override("margin_right", 32 + int(inset.z))
	margin.add_theme_constant_override("margin_top", 24 + int(inset.y))
	margin.add_theme_constant_override("margin_bottom", 16 + int(inset.w))
	_root.add_child(margin)
	# --- two columns: the bar and the message slot | the map
	_row = HBoxContainer.new()
	_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_row.add_theme_constant_override("separation", ROW_GAP)
	margin.add_child(_row)
	_col = VBoxContainer.new()
	_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_col.add_theme_constant_override("separation", ROW_GAP)
	_row.add_child(_col)
	_make_bar()
	_make_hint()
	_slot_col = VBoxContainer.new()
	_slot_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_slot_col.custom_minimum_size = Vector2(BAR_W, 0)
	_slot_col.add_theme_constant_override("separation", 16)
	_col.add_child(_slot_col)
	_slot = Control.new()
	_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_slot.custom_minimum_size = Vector2(0, SLOT_H)
	_slot_col.add_child(_slot)
	_info = _label(_slot_col, 32, HORIZONTAL_ALIGNMENT_LEFT)
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info.visible = false
	_right = VBoxContainer.new()
	_right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_right.add_theme_constant_override("separation", 10)
	_right.size_flags_vertical = Control.SIZE_SHRINK_BEGIN   # the race buttons come right under it
	_row.add_child(_right)
	_map = MiniMap.new()
	_map.bare = true
	_map.custom_minimum_size = Vector2(MAP_W, MAP_H)
	_right.add_child(_map)
	_corner = HBoxContainer.new()
	_corner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_corner.alignment = BoxContainer.ALIGNMENT_CENTER
	_corner.add_theme_constant_override("separation", 16)
	_right.add_child(_corner)
	_chip_time = _clock(_corner)
	_chip_time.get_parent().size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_view = UiWidgets.icon_btn("camera")   # GDM-34
	_view.pressed.connect(func() -> void: view_pressed.emit())
	_corner.add_child(_view)

	# --- over the road: the curve arrow, then the drift score and combo
	_arrow = CurveArrow.new()
	_arrow.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_arrow.offset_top = inset.y + 24.0
	_arrow.offset_bottom = _arrow.offset_top + CurveArrow.SIZE_PX
	_root.add_child(_arrow)
	_mark = SuspectMark.new()
	_mark.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(_mark)
	_hunted = UiWidgets.label("", 32, &"Bold")
	_hunted.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	_hunted.offset_left = 48.0
	_hunted.offset_top = -200.0
	_hunted.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hunted.visible = false
	_root.add_child(_hunted)
	_centre = VBoxContainer.new()
	_centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_centre.add_theme_constant_override("separation", 4)
	_col.add_child(_centre)   # at the left, under the message slot: never over the road
	_score = _label(_centre, 64, HORIZONTAL_ALIGNMENT_LEFT)
	_score.theme_type_variation = &"Hero"
	_score.add_theme_color_override("font_color", UiTheme.GOLD)
	_combo = _make_combo()
	_centre.add_child(_combo)
	_total = _pill(UiTheme.MAP_BG, UiTheme.MAP_BG, UiTheme.RADIUS_CARD)
	_total.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_total_text = UiWidgets.label("", 32, &"Bold")
	_total.add_child(_total_text)
	_centre.add_child(_total)

	# --- bottom: the race buttons and the speed between the thumbs (display only)
	_controls = TouchControls.new()
	_root.add_child(_controls)
	_gauge = SpeedGauge.new()
	_root.add_child(_gauge)
	_hint_left = float(Config.feedback.get("controls", {}).get("hint_s", 8.0))
	_make_messages()
	_make_sight()
	_controls.resized.connect(_place_controls)

	# --- popups (UI-03): fixed pool of labels where the drift score is, never over the race buttons
	_pool.configure(Config.feedback.get("popups", {}))
	for i in _pool.slots.size():
		var pl := Label.new()
		pl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pl.anchor_left = 0.0
		pl.anchor_right = 0.0
		pl.anchor_top = 0.0
		pl.anchor_bottom = 0.0
		pl.visible = false
		_outline(pl)
		_root.add_child(pl)
		_pop_labels.append(pl)
		var ic := _icon_rect("burst", UiTheme.TEXT, 0)   # colour is never the only carrier: burst, diamond or a triangle with !
		ic.visible = false
		_root.add_child(ic)
		_pop_icons.append(ic)

	_big = Label.new()
	_big.set_anchors_preset(Control.PRESET_CENTER)
	_big.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_big.grow_vertical = Control.GROW_DIRECTION_BOTH
	_big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_big.add_theme_font_size_override("font_size", UiTheme.fs(120))
	_outline(_big)
	_big.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_big)
	apply_handedness(left_handed)
	_refresh_slot()
	_root.theme = UiTheme.get_theme()


## Place | laps or distance | time | pause, on one see-through strip in the top corner.
func _make_bar() -> void:
	_bar = PanelContainer.new()
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = UiTheme.HUD_GLASS
	sb.set_corner_radius_all(UiTheme.RADIUS_CARD)
	sb.set_content_margin_all(8)
	_bar.add_theme_stylebox_override("panel", sb)
	_bar.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN   # only the pause button until there is something to show
	_col.add_child(_bar)
	_bar_row = HBoxContainer.new()
	_bar_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar_row.add_theme_constant_override("separation", 20)
	_bar.add_child(_bar_row)
	_cells = HBoxContainer.new()
	_cells.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cells.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cells.add_theme_constant_override("separation", 28)
	_cells.visible = false
	_bar_row.add_child(_cells)

	var pl := HBoxContainer.new()
	pl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pl.add_theme_constant_override("separation", 4)
	_cells.add_child(pl)
	_bar.draw.connect(_draw_dividers)
	_cells.sort_children.connect(_bar.queue_redraw, CONNECT_DEFERRED)
	_cells.visibility_changed.connect(_bar.queue_redraw)
	var pad := Control.new()
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.custom_minimum_size = Vector2(12, 0)
	pl.add_child(pad)
	_place = UiWidgets.label("", 96, &"Heading")
	_place.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_place.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pl.add_child(_place)
	_place_sub = UiWidgets.label("", 48, &"Heading")
	_place_of = UiWidgets.label("", 32, &"Bold", UiTheme.MUTED)
	var small := VBoxContainer.new()
	small.mouse_filter = Control.MOUSE_FILTER_IGNORE
	small.alignment = BoxContainer.ALIGNMENT_CENTER
	small.add_theme_constant_override("separation", -10)
	small.add_child(_place_sub)
	small.add_child(_place_of)
	pl.add_child(small)

	_cells.add_child(_divider())
	var mid := VBoxContainer.new()
	mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.alignment = BoxContainer.ALIGNMENT_CENTER
	mid.add_theme_constant_override("separation", 10)
	_cells.add_child(mid)
	var words := HBoxContainer.new()
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mid.add_child(words)
	_mid = UiWidgets.label("", 32, &"Bold")
	_mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_child(_mid)
	_mid_right = UiWidgets.label("", 32, &"Bold")
	words.add_child(_mid_right)
	_mid_bar = SegBar.new(20)
	mid.add_child(_mid_bar)
	_escape = SegBar.new(10)
	_escape.color = UiTheme.BAR_ESCAPE
	_escape.visible = false
	mid.add_child(_escape)

	_cells.add_child(_divider())
	var tm := VBoxContainer.new()
	tm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tm.alignment = BoxContainer.ALIGNMENT_CENTER
	tm.custom_minimum_size = Vector2(190, 0)   # the bar does not shift as the digits change
	tm.add_theme_constant_override("separation", -8)
	_cells.add_child(tm)
	_time = UiWidgets.label("", 48, &"Heading")
	_time.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tm.add_child(_time)
	_penalty = UiWidgets.label("", 32, &"Bold", UiTheme.WARN_TEXT)
	_penalty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_penalty.visible = false
	tm.add_child(_penalty)

	_pause = UiWidgets.icon_btn("pause")
	_pause.pressed.connect(func() -> void: pause_pressed.emit())
	_bar_row.add_child(_pause)


func _divider() -> ColorRect:
	var c := ColorRect.new()
	c.color = UiTheme.HUD_TRACK
	c.custom_minimum_size = Vector2(4, 72)
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.self_modulate.a = 0.0   # keeps its place; _draw_dividers paints it
	_dividers.append(c)
	return c


func _draw_dividers() -> void:
	var back := _bar.get_global_transform().affine_inverse()
	for d in _dividers:
		if d.is_visible_in_tree():
			_bar.draw_rect(back * d.get_global_rect(), d.color)


## Tutorial hint strip with SKIP, under the bar. It pushes the slot and the map down.
func _make_hint() -> void:
	_hint_panel = PanelContainer.new()
	_hint_panel.visible = false
	_col.add_child(_hint_panel)
	var hrow := HBoxContainer.new()
	_hint_panel.add_child(hrow)
	_hint = Label.new()
	_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.add_theme_font_size_override("font_size", UiTheme.fs(34))
	hrow.add_child(_hint)
	_skip = Button.new()
	_skip.text = "SKIP"
	_skip.focus_mode = Control.FOCUS_NONE
	_skip.add_theme_font_size_override("font_size", UiTheme.fs(32))
	_skip.pressed.connect(func() -> void: skip_pressed.emit())
	hrow.add_child(_skip)


func _clock(parent: Control) -> Label:
	var pc := _pill(UiTheme.HUD_GLASS, UiTheme.HUD_GLASS, UiTheme.RADIUS)
	pc.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	parent.add_child(pc)
	var l := UiWidgets.label("", 28, &"Bold")
	pc.add_child(l)
	return l


func _icon_rect(icon_name: String, tint: Color, px: int) -> TextureRect:
	var t := TextureRect.new()
	t.texture = UiTheme.icon(icon_name)
	t.modulate = tint
	t.custom_minimum_size = Vector2(px, px)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


# --- the message slot: one message at a time, the most urgent first -------------------------------------------

## The messages in the slot, most urgent first: checkpoint and lap banner, HIDDEN, SLOWED, slipstream, steering hint.
func _make_messages() -> void:
	_alert = _message(UiTheme.WARN)
	_alert_text = UiWidgets.label("", 40, &"Heading")
	_alert_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_alert_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_alert_text.add_theme_constant_override("line_spacing", -10)
	_alert.get_child(0).add_child(_alert_text)
	_banner = _message(UiTheme.checkpoint_color())
	var brow := _banner.get_child(0) as HBoxContainer
	_banner_icon = _icon_rect("check", UiTheme.TEXT, 56)
	brow.add_child(_banner_icon)
	_banner_text = UiWidgets.label("", 48, &"Heading")
	_banner_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_banner_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_banner_text.add_theme_constant_override("line_spacing", -12)
	brow.add_child(_banner_text)
	_banner_sub = UiWidgets.label("", 32, &"Bold")
	brow.add_child(_banner_sub)

	_hidden = _message(UiTheme.CYAN_TEXT)
	_hidden_text = UiWidgets.label("HIDDEN", 48, &"Heading")
	_hidden.get_child(0).add_child(_hidden_text)

	_slowed = _message(UiTheme.WARN)   # a triangle and the word, so it never relies on colour
	_slowed.get_child(0).add_child(_icon_rect("tri", UiTheme.penalty_color(), 56))
	_slowed.get_child(0).add_child(UiWidgets.label("SLOWED", 48, &"Heading", UiTheme.penalty_color()))

	_slip_chip = _message(UiTheme.HUD_GLASS)   # GDM-19: the word and a fill bar
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 12)
	_slip_chip.get_child(0).add_child(box)
	_slip_word = UiWidgets.label("SLIPSTREAM", 32, &"Bold", UiTheme.CYAN_TEXT)
	box.add_child(_slip_word)
	_slip_bar = SegBar.new(20)
	_slip_bar.color = UiTheme.CYAN_TEXT
	box.add_child(_slip_bar)

	_steer_hint = _message(UiTheme.HUD_GLASS)
	var hint := UiWidgets.label("Hold an arrow to steer\nHold HANDBRAKE to drift", 32, &"Bold")
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_steer_hint.get_child(0).add_child(hint)

	_radio = _message(UiTheme.HUD_GLASS)
	var words := VBoxContainer.new()
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_theme_constant_override("separation", 0)
	_radio.get_child(0).add_child(words)
	_radio_who = UiWidgets.label("", 28, &"Bold")
	words.add_child(_radio_who)
	_radio_text = UiWidgets.label("", 28, &"Bold")
	_radio_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_radio_text.add_theme_constant_override("line_spacing", -4)
	words.add_child(_radio_text)


## An empty message that fills the slot; its content goes in the row inside it.
func _message(edge: Color) -> PanelContainer:
	var pc := _pill(UiTheme.MAP_BG, edge, UiTheme.RADIUS_CARD)
	pc.set_anchors_preset(Control.PRESET_FULL_RECT)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 20)
	pc.add_child(row)
	_slot.add_child(pc)
	_wanted[pc] = false
	return pc


func _want(message: PanelContainer, on: bool) -> void:
	if _wanted[message] != on:
		_wanted[message] = on
		_refresh_slot()


func _refresh_slot() -> void:
	var taken := false
	for pc: PanelContainer in _wanted:   # dictionaries keep their order: most urgent first
		pc.visible = _wanted[pc] and not taken
		taken = taken or _wanted[pc]


func _label(parent: Control, size: int, align: int) -> Label:
	var l := Label.new()
	l.horizontal_alignment = align as HorizontalAlignment
	l.add_theme_font_size_override("font_size", UiTheme.fs(size))
	_outline(l)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


## ENV-10: the game time, "HH:MM", under the map.
func set_time(text: String) -> void:
	_chip_time.text = text
	_chip_time.get_parent().visible = true


## Screen rectangle of the mini-map (the pause menu keeps it visible).
func minimap_rect() -> Rect2:
	return _map.get_global_rect() if _map != null else Rect2()


## The combo pill: an xN badge in the combo cue colour, the word COMBO over a 5-step meter, so the count never relies on
## colour. Two lines, so it fits between the side columns of the top row at every text size.
func _make_combo() -> PanelContainer:
	var pc := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = UiTheme.MAP_BG
	sb.border_color = UiTheme.combo_color()
	sb.set_border_width_all(4)
	sb.set_corner_radius_all(40)
	sb.content_margin_left = 12
	sb.content_margin_right = 28
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	pc.add_theme_stylebox_override("panel", sb)
	pc.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pc.visible = false
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pc.add_child(row)
	var badge := PanelContainer.new()
	var bsb := StyleBoxFlat.new()
	bsb.bg_color = UiTheme.combo_color()
	bsb.set_corner_radius_all(30)
	bsb.content_margin_left = 20
	bsb.content_margin_right = 20
	badge.add_theme_stylebox_override("panel", bsb)
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_combo_x = UiWidgets.label("x1", 36, &"Heading", UiTheme.INK)
	badge.add_child(_combo_x)
	row.add_child(badge)
	var word := VBoxContainer.new()
	word.add_theme_constant_override("separation", 4)
	word.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(word)
	word.add_child(UiWidgets.label("COMBO", 28, &"Heading"))
	var meter := HBoxContainer.new()
	meter.add_theme_constant_override("separation", 6)
	meter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in 5:
		var seg := ColorRect.new()
		seg.custom_minimum_size = Vector2(24, 10)
		seg.color = UiTheme.HUD_EDGE
		seg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		meter.add_child(seg)
		_combo_steps.append(seg)
	word.add_child(meter)
	return pc


func _set_combo(n: int) -> void:
	_combo.visible = n > 0
	_combo_x.text = "x%d" % n
	for i in _combo_steps.size():
		_combo_steps[i].color = UiTheme.combo_color() if i < n else UiTheme.HUD_EDGE


func _outlined(l: Label) -> Label:
	_outline(l)
	return l


func _outline(l: Label) -> void:
	l.add_theme_color_override("font_outline_color", UiTheme.INK)
	l.add_theme_constant_override("outline_size", 10)


## Left-handed layout: the bar, the map and the race buttons are the mirror image.
func apply_handedness(left: bool) -> void:
	left_handed = left
	if _row == null:
		return
	_bar_row.move_child(_pause, 0 if left else -1)
	_row.move_child(_right, 0 if left else -1)
	for c: Control in [_bar, _slot_col]:
		c.size_flags_horizontal = Control.SIZE_SHRINK_END if left else Control.SIZE_SHRINK_BEGIN
	_place_controls()


## The drift score stays at the left, clear of the road; a left-handed layout has buttons there, so it moves in.
func _place_score() -> void:
	_centre.custom_minimum_size.x = BAR_W
	var side := Control.SIZE_SHRINK_END if left_handed else Control.SIZE_SHRINK_BEGIN   # mirrored with the bar
	for c: Control in [_centre, _score, _combo, _total]:
		c.size_flags_horizontal = side


func _place_controls() -> void:
	_place_score()
	_controls.fit(left_handed)
	var l := _controls.layout
	var box: Rect2 = l.defaults.get("gauge", l.gauge)
	var k := l.gauge.size.x / maxf(box.size.x, 1.0)   # scaled, not stretched: the type on it keeps its shape
	_gauge.position = l.gauge.position
	_gauge.size = box.size
	_gauge.scale = Vector2(k, k)
	_gauge.modulate.a = float(l.visibility.get("gauge", 1.0))
	# the map stays in its column; the player's own place is a move and a scale of the picture
	var m := l.map.size.x / maxf(l.map_default.size.x, 1.0)
	_map.offset_transform_enabled = l.map != l.map_default
	_map.offset_transform_position = l.map.get_center() - l.map_default.get_center()
	_map.offset_transform_scale = Vector2(m, m)
	_map.modulate.a = float(l.visibility.get("map", 1.0))


## The control type and the player's own layout for it (Controls and Parts pages 2 and 3).
func apply_controls(type: String, follow: bool, layouts: Dictionary) -> void:
	var l := _controls.layout
	l.type = type
	l.follow = follow
	var own: Variant = layouts.get(type, {})
	l.custom = own if own is Dictionary else {}
	if _row != null:
		_place_controls()
		_controls.queue_redraw()


## The buttons and the fingers share one layout.
func use_input(input: RaceInput) -> void:
	_controls.input = input
	input.layout = _controls.layout


## GDM-15: the tag over a rival. Display only.
func _make_sight() -> void:
	_sight = _pill(UiTheme.GOLD, UiTheme.GOLD, 32)
	_sight_text = UiWidgets.label("", 32, &"Heading", UiTheme.INK)
	_sight.add_child(_sight_text)
	_root.add_child(_sight)
	_make_rival()


func _make_rival() -> void:
	_rival = _pill(UiTheme.faded(UiTheme.BG, 0.8), UiTheme.faded(UiTheme.LINE, 0.8), UiTheme.RADIUS)
	var sb := _rival.get_theme_stylebox("panel") as StyleBoxFlat
	sb.content_margin_left = 10
	sb.set_border_width_all(2)
	_root.add_child(_rival)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 14)
	_rival.add_child(row)
	_rival_face = UiWidgets.icon_rect("", UiTheme.TEXT, 88)
	row.add_child(_rival_face)
	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 0)
	row.add_child(col)
	_rival_name = UiWidgets.label("", 32, &"Bold")
	col.add_child(_rival_name)
	var line := HBoxContainer.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_theme_constant_override("separation", 8)
	col.add_child(line)
	_rival_icon = UiWidgets.icon_rect("", UiTheme.GOLD, 32)
	line.add_child(_rival_icon)
	_rival_type = UiWidgets.label("", 28, &"Bold", UiTheme.GOLD)
	line.add_child(_rival_type)
	_rival_bar = SegBar.new()
	_rival_bar.custom_minimum_size = Vector2(0, 14)
	_rival_bar.color = UiTheme.WARN
	col.add_child(_rival_bar)


## who: a driver of data/rivals.json, {} hides it. pressure 0..1, below 0 for a rival that has none. at: the point over the car.
func set_rival(who: Dictionary, pressure: float, at: Vector2) -> void:
	_rival.visible = not who.is_empty()
	if who.is_empty():
		_rival_id = ""
		return
	if _rival_id != who.id:
		_rival_id = who.id
		var type := Rivals.type_of(who.type)
		_rival_face.texture = Rivals.portrait(who.id)
		_rival_name.text = who.name
		_rival_icon.texture = UiTheme.icon(type.icon)
		_rival_type.text = "Grudge %d, %s" % [who.grudge, type.name] if who.has("grudge") else str(type.name)
		_rival_bar.visible = pressure >= 0.0
		_rival.reset_size()
	_rival_bar.set_progress(maxf(pressure, 0.0))
	var room := (_root.size - _rival.size).max(Vector2.ZERO)
	_rival.position = (at - Vector2(_rival.size.x * 0.5, _rival.size.y)).clamp(Vector2.ZERO, room)


func _pill(bg: Color, edge: Color, radius: int) -> PanelContainer:
	var pc := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = edge
	sb.set_border_width_all(4)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 24
	sb.content_margin_right = 24
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	pc.add_theme_stylebox_override("panel", sb)
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pc.visible = false
	return pc


func alert_busy() -> bool:
	return _alert_left > 0.0


## The line on screen now, "" = none.
func alert_line() -> String:
	return _alert_text.text if alert_busy() else ""


## GDM-31: one line about the police, ONB-01: or a tip. tone: "red" (act now), "gold", "blue".
func alert(text: String, tone: String, seconds: float) -> void:
	_alert_text.text = text
	var sb := _alert.get_theme_stylebox("panel") as StyleBoxFlat
	sb.bg_color = {"red": UiTheme.ALERT_RED, "gold": UiTheme.ALERT_GOLD, "blue": UiTheme.ALERT_BLUE}[tone]
	sb.border_color = {"red": UiTheme.TEXT, "gold": UiTheme.GOLD, "blue": UiTheme.TEXT}[tone]
	_alert_left = seconds
	_want(_alert, true)


func set_police(cars: Array[CarController]) -> void:
	_map.police = cars
	_heat = _pill(UiTheme.HUD_GLASS, UiTheme.HUD_GLASS, UiTheme.RADIUS)
	_heat.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 12)
	_heat.add_child(row)
	row.add_child(UiWidgets.label("HEAT", 28, &"Bold"))
	for i in 3:
		var l := _icon_rect("disc", UiTheme.HUD_EDGE, 34)
		row.add_child(l)
		_heat_lamps.append(l)
	_slot_col.add_child(_heat)
	UiTheme.finalize(_heat)
	set_heat(0)


## Lit lamps carry the number; their colours only repeat red and blue lights.
func set_heat(n: int) -> void:
	_heat_n = n
	if _heat == null:
		return
	_heat.visible = n > 0
	for i in 3:
		_heat_lamps[i].modulate = (UiTheme.POLICE_RED if i % 2 == 0 else UiTheme.POLICE_BLUE) if i < n else UiTheme.HUD_EDGE


func set_hazard(h: RoadHazard) -> void:
	_map.hazard = h


func end_police() -> void:
	set_heat(0)
	_map.police = []
	_map.hazard = null
	_want(_alert, false)


func set_tools(left: Array, wait: float, busy: int) -> void:
	_controls.set_tools(left, wait, busy)


## A button only hears the first finger (the engine makes a mouse of that one). The camera button also takes a tap made
## while another finger is steering.
func _input(event: InputEvent) -> void:
	var t := event as InputEventScreenTouch
	if t != null and t.pressed and t.index > 0 and _view != null and _view.is_visible_in_tree() and _view.get_global_rect().has_point(t.position):
		view_pressed.emit()


## GDM-34: the speed is on the dashboard in the cockpit.
func set_view(view: String) -> void:
	_gauge.visible = view != "cockpit"


## left, right: metres to the nearest car beside or just behind on that side, below 0 = none. police: metres to the police
## behind, below 0 = none.
func set_around(left: float, right: float, police: float) -> void:
	if _beside.is_empty():
		if left < 0.0 and right < 0.0 and police < 0.0:
			return
		for k in 2:
			var t := _icon_rect("near_left" if k == 0 else "near_right", UiTheme.WARN, 0)
			t.set_anchors_preset(Control.PRESET_CENTER_LEFT if k == 0 else Control.PRESET_CENTER_RIGHT)
			t.offset_left = 8.0 if k == 0 else -104.0
			t.offset_right = t.offset_left + 96.0
			t.offset_top = -48.0
			t.offset_bottom = 48.0
			_root.add_child(t)
			_beside.append(t)
		_behind = _pill(UiTheme.MAP_BG, UiTheme.CYAN_TEXT, UiTheme.RADIUS)
		_behind_text = UiWidgets.label("", 28, &"Bold")
		_behind.add_child(_behind_text)
		_root.add_child(_behind)
		UiTheme.finalize(_behind)
	for k in 2:
		var d := left if k == 0 else right
		_beside[k].visible = d >= 0.0
		_beside[k].modulate.a = clampf(1.3 - d / 12.0, 0.35, 1.0)
	_behind.visible = police >= 0.0
	if police >= 0.0:
		_behind_text.text = "Police %d m" % roundi(police)
		_behind.reset_size()
		_behind.position = Vector2((_root.size.x - _behind.size.x) * 0.5, _controls.layout.gauge.position.y - _behind.size.y - 8.0)


func set_headlights(shown: bool, on: bool) -> void:
	_controls.set_headlights(shown, on)


## state: SIGHT_*. at: the screen point above the rival. Words carry the meaning; the colour only repeats it.
func set_sight(state: int, at: Vector2) -> void:
	if state != _sight_state:
		if state == SIGHT_LOST:
			_want(_hidden, true)
			_hidden_left = float(Config.feedback.get("headlights", {}).get("banner_s", 1.5))
		elif state == SIGHT_SEES:
			_want(_hidden, false)
		_sight_state = state
		_sight.visible = state != SIGHT_NONE
		if state != SIGHT_NONE:
			_sight_text.text = "Sees you" if state == SIGHT_SEES else "Lost you"
			var sb := _sight.get_theme_stylebox("panel") as StyleBoxFlat
			sb.bg_color = UiTheme.GOLD if state == SIGHT_SEES else UiTheme.CYAN_TEXT
			sb.border_color = sb.bg_color
			_sight.reset_size()
	if state != SIGHT_NONE:
		var room := (_root.size - _sight.size).max(Vector2.ZERO)
		at.y -= _rival.size.y + 8.0 if _rival.visible else 0.0
		_sight.position = (at - Vector2(_sight.size.x * 0.5, _sight.size.y)).clamp(Vector2.ZERO, room)


## s: the charge 0..1. sling: the slingshot 0..1, shown as its own word while it pulls.
func set_slipstream(s: float, sling: float = 0.0) -> void:
	_slip_word.text = "SLINGSHOT" if sling > 0.0 else "SLIPSTREAM"
	_slip_bar.set_progress(sling if sling > 0.0 else s)
	_want(_slip_chip, s > 0.0 or sling > 0.0)


## Wire the HUD to the player car, the track (mini-map, curve arrow) and the other cars.
func bind(car: CarController, track: Track, rivals: Array[CarController], suspects: bool) -> void:
	_car = car
	_track = track
	_map.suspect_color = UiTheme.SUSPECT if suspects else UiTheme.MUTED
	_map.suspects = suspects
	_map.bind(track, car, rivals)
	_notes.setup(track.main, Config.feedback.get("curve_arrow", {}))


## UI-22: the curve arrow runs in races with one road to follow, unless the player turned it off.
func set_curve_arrow(on: bool) -> void:
	_arrow_on = on
	if not on:
		_arrow.show_note({})


## The rival the player catches next: a different dot on the map.
func set_target(car: CarController) -> void:
	_map.target = car


func _process(dt: float) -> void:
	if _alert_left > 0.0:
		_alert_left -= dt
		if _alert_left <= 0.0:
			_want(_alert, false)
	if _hidden_left > 0.0:
		_hidden_left -= dt
		if _hidden_left <= 0.0:
			_want(_hidden, false)
	if _banner_left > 0.0:
		_banner_left -= dt
		if _banner_left <= 0.0:
			_big.text = ""
			_want(_banner, false)
	if _hint_left > 0.0 and _car != null and not _pursuit:
		_hint_left -= dt
		_want(_steer_hint, _hint_left > 0.0 and not _hint_panel.visible)   # the tutorial has its own hints
	if _radio_left > 0.0:
		_radio_left -= dt
		_want(_radio, _radio_left > 0.0)
	if _total_left > 0.0:
		_total_left -= dt
		_total.visible = _total_left > 0.0
	_pool.tick(dt)
	_draw_popups()
	if _slowed_left > 0.0:
		_slowed_left = maxf(_slowed_left - dt, 0.0)
		_want(_slowed, _slowed_left > 0.0)
	if _car == null:
		return
	var sim := _car.sim
	_acc += dt
	if _acc < 0.05:
		return
	_gauge.follow(sim.model.speed() * 3.6, _acc)
	_acc = 0.0
	var box := sim.model.gearbox
	_gauge.set_drive(box.revs, box.gear, box.upshifts, box.spool if box.push > 0.0 else -1.0)
	var tyre_left := -1
	if not tyre_set.is_empty():
		tyre_left = floori(clampf(1.0 - float(tyre_set.wear) - Tyres.race_wear(tyre_set, sim.slide_m, tyre_road), 0.0, 1.0) * 100.0)
	_gauge.set_car_state(-1.0 if sim.health == null else sim.health.health / float(CarHealth.config().max), tyre_left)
	var b := sim.nitrous   # no Nitrous part = no nitro button at all
	_controls.set_boost(b.equipped(), b.shots, b.left, b.is_active(), b.flash_left > 0.0)
	_draw_score(sim.scorer)
	if _arrow_on:
		_arrow.show_note(_notes.at(_track.main.s_of(sim.main_idx), sim.model.speed()))
	_map.queue_redraw()


## The points of the drift going on, with its combo. Banked: a popup says how good it was and the total shows for a moment.
func _draw_score(sc: DriftScorer) -> void:
	var on := sc.pending >= 1.0
	_score.visible = on
	if on:
		_score.text = "+%d" % int(sc.pending)
		_total_left = 0.0
		_total.visible = false
	_set_combo(sc.combo if on else 0)
	if sc.banked > _last_banked + 30.0:   # a drift chain was banked: OK / GREAT / PERFECT by its points
		var pts := sc.banked - _last_banked
		var tier := PopupPool.drift_tier(pts, Config.feedback.get("popups", {}))
		popup(tier, "%s +%d" % [tier, int(pts)])
		_total_text.text = "Drift total %s" % UiWidgets._num(int(sc.banked))
		_total_left = TOTAL_S
	_last_banked = sc.banked


## UI-03: shows one popup (OK / GREAT / PERFECT for drifts, SLOWED / BUMP for penalties).
func popup(kind: String, text: String) -> void:
	var i := _pool.push(kind, text)
	var st := PopupPool.style(kind, UiTheme.colorblind)
	var l := _pop_labels[i]
	l.text = text
	l.add_theme_font_size_override("font_size", UiTheme.fs(int(st.size)))
	l.add_theme_color_override("font_color", st.color)
	l.visible = true
	var ic := _pop_icons[i]
	ic.texture = UiTheme.icon(PopupPool.shape(kind))
	ic.modulate = st.color
	ic.visible = true


## SLOWED in the message slot (wall contact, 0.4 s).
func tag_slowed() -> void:
	_slowed_left = float(Config.feedback.get("popups", {}).get("slowed_tag_s", 0.4))
	_want(_slowed, true)


func _draw_popups() -> void:
	var float_px := float(_pool.cfg.get("float_px", 90.0))
	for i in _pool.slots.size():
		var l := _pop_labels[i]
		var ic := _pop_icons[i]
		if not _pool.slots[i].active:
			l.visible = false
			ic.visible = false
			continue
		var pose := _pool.pose(i, UiTheme.reduced_motion)
		var at := _centre.global_position - _root.global_position
		var tw := l.get_minimum_size().x * float(pose.scale)
		var isz := clampf(l.size.y * 0.8, 48.0, 90.0) * float(pose.scale)
		l.size = l.get_minimum_size()
		var x := at.x + BAR_W - l.size.x if left_handed else at.x + isz + 16.0
		l.position = Vector2(x, at.y + 60.0 + float_px + float(i) * 8.0 - float(pose.rise) * float_px)
		l.pivot_offset = Vector2(0.0, l.size.y * 0.5)
		l.scale = Vector2.ONE * float(pose.scale)
		l.modulate.a = float(pose.alpha)
		l.visible = true
		# the shape sits to the left of the text
		ic.size = Vector2(isz, isz)
		ic.position = Vector2(l.position.x - isz - 16.0, l.position.y + (l.size.y - isz) * 0.5)
		ic.modulate.a = float(pose.alpha)
		ic.visible = true


## Quest and test drive text under the message slot.
func set_text(t: String) -> void:
	_info.text = t
	_info.visible = t != ""


func set_pursuit(on: bool) -> void:
	_pursuit = on
	_escape.visible = on
	_mid_bar.color = UiTheme.BAR_BUST if on else UiTheme.GOLD


## Persistent big text (countdown). Empty string clears it unless a banner is showing.
func show_big(text: String) -> void:
	if _banner_left <= 0.0:
		_big.text = text


func banner(text: String, seconds: float = 1.2, color: Color = UiTheme.TEXT) -> void:
	# short words (CHECKPOINT, LAP, FINAL LAP, GO!) go in the message slot; the countdown uses show_big()
	var sub := ""
	var head := text
	if text.contains("  "):
		head = text.get_slice("  ", 0)
		sub = text.get_slice("  ", 1)
	_banner_text.text = head
	_banner_sub.text = sub
	var checkpoint := head.begins_with("CHECKPOINT") and not head.contains("MISSED")
	_banner_icon.texture = UiTheme.icon("check" if checkpoint else ("tri" if head.contains("WRONG") or head.contains("MISSED") or head.contains("NOT COUNTED") else "flag"))
	var edge := UiTheme.checkpoint_color() if checkpoint else (UiTheme.penalty_color() if _banner_icon.texture == UiTheme.icon("tri") else UiTheme.combo_color())
	_banner_icon.modulate = edge
	var sb := _banner.get_theme_stylebox("panel") as StyleBoxFlat
	sb.border_color = edge
	_banner_sub.visible = sub != ""
	_want(_banner, true)
	_big.text = ""
	_banner_left = seconds


## GDM-16: one radio line in the message slot, 3.5 s. Anything about driving goes first.
func radio(who: Dictionary, text: String) -> void:
	_radio_who.text = str(who.name)
	_radio_who.add_theme_color_override("font_color", UiTheme.readable(Color.html(str(who.color))))
	_radio_text.text = text
	_radio_left = 3.5
	_hint_left = 0.0
	_want(_steer_hint, false)
	_want(_radio, true)


## GDM-18: the bar of a run against the clock: the lap, its time and the next medal.
func update_trial(lap: int, laps: int, time_s: float, goal: String, done: float, to_go_m: float) -> void:
	_show_cells()
	_place.add_theme_font_size_override("font_size", UiTheme.fs(48))
	_place.text = TimeTrialRule.time_text(time_s)
	_place_sub.text = ""
	_place_of.text = ""
	_mid.text = "Lap %d of %d" % [lap, laps] if laps > 0 else "%d m to go" % (ceili(maxf(to_go_m, 0.0) / 10.0) * 10)
	_mid_bar.set_progress(done)
	_time.text = goal
	_time.add_theme_font_size_override("font_size", UiTheme.fs(32))


## GDM-30. margin: + = the player is ahead (m). The bar fills towards the gap that wins at once: red when that is the rival.
func update_touge(run: int, leads: bool, margin: float, win_gap: float, to_go_m: float, rival: String) -> void:
	_show_cells()
	_place.add_theme_font_size_override("font_size", UiTheme.fs(48))
	_place.text = TougeRules.signed(margin)
	_place_sub.text = ""
	_place_of.text = ""
	_mid.text = "Run %d. %s" % [run + 1, "Keep %s behind" % rival if leads else "Catch %s" % rival]
	_mid_bar.color = UiTheme.GREEN if margin >= 0.0 else (UiTheme.WARN if margin < -win_gap * 0.5 else UiTheme.GOLD)
	_mid_bar.set_progress(absf(margin) / win_gap)
	_time.add_theme_font_size_override("font_size", UiTheme.fs(32))
	_time.text = "%d m to go" % (ceili(maxf(to_go_m, 0.0) / 10.0) * 10)


## Big Rework page 11: the score, the multiplier, and how close, at what angle and on what line the player follows.
func update_tandem(points: int, mult: int, gap: float, angle_ok: bool, line_ok: bool, close: float, to_go_m: float, lead: String) -> void:
	_show_cells()
	_place.add_theme_font_size_override("font_size", UiTheme.fs(48))
	_place.text = UiWidgets._num(points)
	_place_sub.text = ""
	_place_of.text = ""
	_mid.text = "%s  %d m%s%s" % [lead.to_upper(), roundi(gap), "  SAME ANGLE" if angle_ok else "", "  SAME LINE" if line_ok else ""]
	_mid_bar.color = UiTheme.GREEN if close >= 1.0 else (UiTheme.GOLD if close > 0.0 else UiTheme.WARN)
	_mid_bar.set_progress(close)
	_time.add_theme_font_size_override("font_size", UiTheme.fs(32))
	_time.text = "x%d  %d m to go" % [mult, ceili(maxf(to_go_m, 0.0) / 10.0) * 10]


## GDM-29. combo_share: how much of the combo's time is left. gate: how much of the stretch to the next gate is done.
func update_highway(clock: float, points: int, combo: int, combo_share: float, gate: float, gate_m: float) -> void:
	_show_cells()
	_place.add_theme_font_size_override("font_size", UiTheme.fs(96))
	_place.add_theme_color_override("font_color", UiTheme.TEXT if clock > 5.0 else UiTheme.WARN_TEXT)
	_place.text = str(ceili(clock))
	_place_sub.text = "s"
	_place_of.text = ""
	_mid.text = "Gate in %d m" % (ceili(maxf(gate_m, 0.0) / 10.0) * 10)
	_mid_bar.color = UiTheme.CYAN_TEXT
	_mid_bar.set_progress(gate)
	_time.text = UiWidgets._num(points)
	_near_combo(combo, combo_share)


var _near: PanelContainer
var _near_x: Label
var _near_bar: SegBar


## xN and how long it still holds, in the message slot.
func _near_combo(combo: int, share: float) -> void:
	if _near == null:
		if combo <= 0:
			return
		_near = _message(UiTheme.GOLD)
		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", 20)
		_near.add_child(row)
		_near_x = UiWidgets.label("", 48, &"Heading", UiTheme.GOLD)
		row.add_child(_near_x)
		_near_bar = SegBar.new(16)
		_near_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_near_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(_near_bar)
		UiTheme.finalize(_near)
	if combo > 0:
		_near_x.text = "x%d" % combo
		_near_bar.set_progress(share)
	_want(_near, combo > 0)


## Tutorial hint strip (one short hint at a time) with a SKIP button.
func show_hint(text: String) -> void:
	_hint_panel.visible = text != ""
	_hint.text = text
	if text != "":
		_want(_steer_hint, false)


static func ordinal(n: int) -> String:
	if n % 100 >= 11 and n % 100 <= 13:
		return "th"
	return ["th", "st", "nd", "rd", "th", "th", "th", "th", "th", "th"][n % 10]


## done: how much of the race is behind the player, 0..1. to_go_m: distance left in a sprint.
func update_race(place: int, total: int, lap: int, laps: int, time_s: float, _best_s: float, penalty_s: float, done: float = 0.0, to_go_m: float = 0.0) -> void:
	_show_cells()
	_place.text = str(place)
	_place_sub.text = ordinal(place)
	_place_of.text = "of %d" % total
	if laps > 0:
		_mid.text = "Lap %d of %d" % [mini(lap, laps), laps]
		_mid_bar.set_progress(done, laps)
	else:
		_mid.text = "%d m to go" % (ceili(maxf(to_go_m, 0.0) / 10.0) * 10)
		_mid_bar.set_progress(done)
	_time.text = fmt_time(time_s + penalty_s)
	_penalty.visible = penalty_s > 0.0
	_penalty.text = "+%d s" % int(penalty_s)


## The car the health bar stands over (and the arrow points to); shown = false hides both.
func set_suspect(car: CarController, shown: bool) -> void:
	_mark.target = car if shown else null
	_mark.from = _car


## Hunt: the suspect is out of sight and was last here; Vector2.INF while it is in sight.
func set_lost(at: Vector2) -> void:
	_mark.at_override = at
	_map.lost_at = at


## Big Rework page 2, the race pursuit: how many are taken down, who is left and how far the leader has to go.
## names: [name, taken down] per racer.
func update_chase(taken: int, names: Array, to_go_m: float) -> void:
	_show_cells()
	_place.add_theme_font_size_override("font_size", UiTheme.fs(48))
	_place.text = "%d/%d" % [taken, names.size()]
	_mid.text = "Taken down"
	_mid_right.text = ""
	_mid_bar.set_progress(float(taken) / maxf(names.size(), 1.0))
	_escape.visible = false
	_time.add_theme_font_size_override("font_size", UiTheme.fs(32))
	_time.text = "%.1f km to go" % (to_go_m / 1000.0)
	var lines: Array[String] = []
	for n: Array in names:
		lines.append("%s  down" % n[0] if n[1] else str(n[0]))
	_hunted.text = "\n".join(lines)
	_hunted.visible = true


## Big Rework page 10, the cargo run: boxes on board, how close one is to going over, the way left and the clock.
func update_cargo(on_board: int, total: int, danger: float, drop_m: float, time_left: float) -> void:
	_show_cells()
	_place.add_theme_font_size_override("font_size", UiTheme.fs(48))
	_place.text = "%d/%d" % [on_board, total]
	_mid.text = "Boxes"
	_mid_right.text = "%d m" % int(drop_m)
	_mid_bar.color = UiTheme.GREEN if danger < 0.4 else (UiTheme.GOLD if danger < 0.75 else UiTheme.WARN)
	_mid_bar.set_progress(danger)
	_escape.visible = false
	_time.text = fmt_time(maxf(time_left, 0.0))


## Big Rework page 2, the hunt: the clock, the suspect's health (it never refills) and how close it is to getting away.
func update_pursuit(time_left: float, health: float, health_max: float, escape: float, dist: float) -> void:
	_show_cells()
	_place.add_theme_font_size_override("font_size", UiTheme.fs(48))
	_place.text = fmt_time(time_left)
	_mid.text = "Takedown"
	_mid_right.text = "%d" % ceili(health)
	_mid_bar.set_progress(clampf(health / maxf(health_max, 1.0), 0.0, 1.0))
	_escape.set_progress(escape)
	_time.text = "%d m" % int(dist)


func _show_cells() -> void:
	if not _cells.visible:
		_cells.visible = true
		_bar.custom_minimum_size.x = BAR_W


static func fmt_time(s: float) -> String:
	if not is_finite(s):   # never finished: wrecked
		return "DNF"
	var m := int(s / 60.0)
	return "%d:%04.1f" % [m, s - m * 60.0]


var _lines: SpeedLines
var _edges: EdgeGlow


## GDM-15 / GDM-19: the screen edges. Both 0..1 and already eased.
func set_edges(sling: float, dark: float) -> void:
	if _edges == null:
		if sling <= 0.0 and dark <= 0.0:
			return
		_edges = EdgeGlow.new()
		_root.add_child(_edges)
		_root.move_child(_edges, 0)
	_edges.show_amounts(sling, dark)


func set_speed_lines(on: bool, alpha: float = 1.0) -> void:
	if _lines == null:
		_lines = SpeedLines.new()
		_root.add_child(_lines)
		_root.move_child(_lines, 0)
	_lines.active = on
	_lines.modulate.a = alpha
