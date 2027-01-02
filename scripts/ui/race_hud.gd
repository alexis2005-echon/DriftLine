class_name RaceHud
extends CanvasLayer
## Race HUD (UI-02, UI-03, UI-22), landscape. Top left: one plate (place, laps or distance, time, pause) with the message
## slot under it, which shows one road-sign cue at a time. Top right: the map on a plate, the camera button and the game
## time. Top centre: the rear-view mirror with the corner sign on its right (left for left-handed players) and the drift
## score under it. At the bottom: the race buttons, with the speed between
## the thumbs. Over the road at most two rival labels. Built inside the OS safe area. The race buttons are
## pictures (TouchControls) whose fingers RaceInput reads, so no Control in the bottom 35% may take a touch; only the pause
## button in the bar is a Button.

signal pause_pressed
signal skip_pressed
signal view_pressed
signal siren_pressed

const SIGHT_NONE := 0      # GDM-15: what the nearest rival ahead knows about the player
const SIGHT_SEES := 1
const SIGHT_LOST := 2
const MAP_W := 300
const MAP_H := 250
const BAR_W := 750             # the bar and the slot under it: the middle of the screen stays free
const BAR_H := 136
const SLOT_H := 124
const ROW_GAP := 26
const EDGE := 28               # from the screen edge, past the safe area
const SCORE_TOP := 200         # under the mirror and the corner sign
const SIGN_GAP := 16           # between the mirror and the corner sign
const SIGN_ROOM := 460         # the widest corner sign, with large text
const TOTAL_S := 2.0       # the drift total stays this long after a drift

var left_handed := false         # pause, map and headlight side

var _root: Control
var _col: VBoxContainer
var _bar: PanelContainer
var _bar_row: HBoxContainer
var _cells: HBoxContainer       # everything in the bar but the pause button
var _place: Label               # place, or the time left in Pursuit
var _place_sub: Label
var _place_of: Label
var _mid: Label
var _mid_right: Label
var _mid_bar: SegBar
var _escape: SegBar
var _escape_row: HBoxContainer
var _time: Label                # race time, or the gap in Pursuit
var _penalty: Label
var _pause: Button
var _row: HBoxContainer
var _corner: HBoxContainer      # game time and view button, under the map
var _slot_col: VBoxContainer
var _score_row: HBoxContainer
var _slot: Control
var _wanted := {}               # slot message -> does it want to show
var _info: Label                # quest and test drive text
var _right: VBoxContainer
var _map: MiniMap
var _map_plate: PanelContainer
var _chip_time: Label           # ENV-10
var _view: Button
var _siren: Button
var _alert: PanelContainer        # GDM-31: roadblock, spikes, heat: the most urgent message
var _alert_text: Label
var _alert_icon: TextureRect
var _alert_left := 0.0
var _mark: SuspectMark            # pursuit: the health over the suspect, or the way to it
var _hunted: Label                # race pursuit: who is still driving
var _hunted_plate: PanelContainer
var _heat: PanelContainer         # three blue and red lamps under the message slot
var _heat_label: Label
var _heat_bar: ProgressBar
var _heat_lamps: Array[TextureRect] = []
var _heat_n := 0
var _heat_t := 0.0
var _beside: Array[Control] = []   # GDM-34: a car beside the player that the camera cannot see, left and right
var _behind: PanelContainer        # GDM-31: how far back the police are
var _behind_text: Label
var _arrow: CurveArrow          # UI-22
var _mirror: RearMirror
var _notes := CurveNotes.new()
var _track: Track
var _arrow_on := false
var _centre: VBoxContainer
var _tags: HBoxContainer       # tandem: same angle, same line
var _pen: PanelContainer        # the run of a touge, while there is no cue
var _pen_text: Label
var _cues := {}                 # tone -> its sign box, built once
var _inset := Vector4.ZERO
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
var _slip_icon: TextureRect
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
var _rival_state: Label
var _rival_compact := false
var _sight_on_card := false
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
	_inset = SafeArea.insets(get_viewport())
	var inset := _inset
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", EDGE + int(inset.x))
	margin.add_theme_constant_override("margin_right", EDGE + int(inset.z))
	margin.add_theme_constant_override("margin_top", EDGE + int(inset.y))
	margin.add_theme_constant_override("margin_bottom", EDGE + int(inset.w))
	_root.add_child(margin)
	# --- two columns: the bar and the message slot | the map
	_row = HBoxContainer.new()
	_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_row.add_theme_constant_override("separation", ROW_GAP)
	margin.add_child(_row)
	_col = VBoxContainer.new()
	_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_col.add_theme_constant_override("separation", 16)
	_row.add_child(_col)
	_make_bar()
	_make_hint()
	_score_row = HBoxContainer.new()
	_score_row.name = "ScoreRow"
	_score_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_score_row.add_theme_constant_override("separation", 18)
	_score_row.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_col.add_child(_score_row)
	_score = _label(_score_row, 56, HORIZONTAL_ALIGNMENT_LEFT)
	_score.theme_type_variation = &"Hero"
	_score.add_theme_color_override("font_color", UiTheme.WHITE)
	_score.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_combo = _make_combo()
	_combo.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_score_row.add_child(_combo)
	_total = _pill(UiTheme.MAP_BG, UiTheme.MAP_BG, UiTheme.RADIUS_CARD)
	_total.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_total.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_total_text = UiWidgets.label("", 32, &"Bold")
	_total.add_child(_total_text)
	_score_row.add_child(_total)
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
	_map_plate = _pill(UiTheme.hud_plate(), UiTheme.HUD_LINE, 18)
	_map_plate.add_theme_stylebox_override("panel", UiTheme.sign_box(UiTheme.hud_plate(), UiTheme.HUD_LINE, 3, 0, 18, 12, 12))
	_map_plate.visible = true
	_map_plate.custom_minimum_size = Vector2(MAP_W, MAP_H)
	_right.add_child(_map_plate)
	_map = MiniMap.new()
	_map.bare = true
	_map.custom_minimum_size = Vector2(MAP_W - 24, MAP_H - 24)   # it scales its roads to this
	_map_plate.add_child(_map)
	_corner = HBoxContainer.new()
	_corner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_corner.alignment = BoxContainer.ALIGNMENT_CENTER
	_corner.add_theme_constant_override("separation", 16)
	_right.add_child(_corner)
	_view = UiWidgets.icon_btn("camera")   # GDM-34
	_view.custom_minimum_size = Vector2(112, 112)
	_view.pressed.connect(func() -> void: view_pressed.emit())
	_corner.add_child(_view)
	_siren = Button.new()
	_siren.name = "SirenButton"
	_siren.text = "SIREN"
	_siren.custom_minimum_size = Vector2(104, 88)
	_siren.focus_mode = Control.FOCUS_NONE
	_siren.visible = false
	_siren.add_theme_font_size_override("font_size", UiTheme.fs(22))
	_siren.pressed.connect(func() -> void: siren_pressed.emit())
	_corner.add_child(_siren)
	_chip_time = _clock(_corner)
	_chip_time.get_parent().size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_hunted_plate = _pill(UiTheme.hud_plate(), UiTheme.HUD_LINE, 18)
	_hunted = UiWidgets.label("", 32, &"Bold")
	_hunted.visible = false
	_hunted_plate.add_child(_hunted)
	_right.add_child(_hunted_plate)

	# --- over the road, top centre: the mirror and the corner sign, then the drift score and combo under them
	_mirror = RearMirror.new()
	_mirror.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_mirror.offset_left = -RearMirror.SIZE.x * 0.5
	_mirror.offset_right = RearMirror.SIZE.x * 0.5
	_mirror.offset_top = inset.y + EDGE
	_mirror.offset_bottom = _mirror.offset_top + RearMirror.SIZE.y
	_root.add_child(_mirror)
	_arrow = CurveArrow.new()
	_arrow.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_arrow.offset_top = inset.y + EDGE
	_arrow.offset_bottom = _arrow.offset_top + CurveArrow.HEIGHT
	_root.add_child(_arrow)
	_mark = SuspectMark.new()
	_mark.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(_mark)
	_centre = VBoxContainer.new()
	_centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_centre.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_centre.offset_top = inset.y + EDGE + SCORE_TOP
	_centre.add_theme_constant_override("separation", 4)
	_root.add_child(_centre)
	_tags = HBoxContainer.new()
	_tags.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tags.alignment = BoxContainer.ALIGNMENT_CENTER
	_tags.add_theme_constant_override("separation", 12)
	_tags.visible = false
	for word: String in ["Same angle", "Same line"]:
		_tags.add_child(UiWidgets.chip(word, UiTheme.WHITE, UiTheme.OK_FILL, 30, "check"))
	_centre.add_child(_tags)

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
		var ic := _icon_rect("burst", UiTheme.WHITE, 0)   # colour is never the only carrier: burst, diamond or a triangle with !
		ic.visible = false
		_root.add_child(ic)
		_pop_icons.append(ic)

	_big = Label.new()   # the countdown, on a green sign
	_big.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_big.offset_top = inset.y + EDGE + 170.0
	_big.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_big.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_big.custom_minimum_size = Vector2(380, 330)
	_big.theme_type_variation = &"Hero"
	_big.add_theme_stylebox_override("normal", UiTheme.sign_box(UiTheme.GREEN, UiTheme.WHITE, 4, 7, 22, 60, 20))
	_big.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_big.visible = false
	_root.add_child(_big)
	apply_handedness(left_handed)
	_refresh_slot()
	_root.theme = UiTheme.get_theme()


## Place | laps or distance and time over its bar | pause, on one plate in the top corner.
func _make_bar() -> void:
	_bar = PanelContainer.new()
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.add_theme_stylebox_override("panel", UiTheme.sign_box(UiTheme.hud_plate(), UiTheme.HUD_LINE, 3, 0, 18, 14, 8))
	_bar.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN   # only the pause button until there is something to show
	_col.add_child(_bar)
	_bar_row = HBoxContainer.new()
	_bar_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar_row.add_theme_constant_override("separation", 20)
	_bar.add_child(_bar_row)
	_cells = HBoxContainer.new()
	_cells.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cells.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cells.add_theme_constant_override("separation", 22)
	_cells.visible = false
	_bar_row.add_child(_cells)

	var pl := HBoxContainer.new()
	pl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pl.add_theme_constant_override("separation", 8)
	_cells.add_child(pl)
	var pad := Control.new()
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.custom_minimum_size = Vector2(4, 0)
	pl.add_child(pad)
	_place = UiWidgets.label("", 84, &"Heading")
	_place.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_place.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pl.add_child(_place)
	_place_sub = UiWidgets.label("", 42, &"Heading")
	_place_of = UiWidgets.label("", 30, &"Bold", UiTheme.MUTED)
	var small := VBoxContainer.new()
	small.mouse_filter = Control.MOUSE_FILTER_IGNORE
	small.alignment = BoxContainer.ALIGNMENT_CENTER
	small.add_theme_constant_override("separation", -10)
	small.add_child(_place_sub)
	small.add_child(_place_of)
	pl.add_child(small)

	var mid := VBoxContainer.new()
	mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.alignment = BoxContainer.ALIGNMENT_CENTER
	mid.add_theme_constant_override("separation", 8)
	_cells.add_child(mid)
	var words := HBoxContainer.new()
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	words.add_theme_constant_override("separation", 12)
	mid.add_child(words)
	_mid = UiWidgets.label("", 32, &"Bold")
	_mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mid.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_mid.clip_text = true   # a long line never widens the bar
	_mid.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	words.add_child(_mid)
	_mid_right = UiWidgets.label("", 32, &"Bold")
	_mid_right.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	words.add_child(_mid_right)
	_penalty = UiWidgets.label("", 30, &"Bold", UiTheme.RED_TEXT)
	_penalty.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_penalty.visible = false
	words.add_child(_penalty)
	_time = UiWidgets.label("", 36, &"Heading")
	_time.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	words.add_child(_time)
	_mid_bar = SegBar.new(20)
	mid.add_child(_mid_bar)
	_escape_row = HBoxContainer.new()
	_escape_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_escape_row.add_theme_constant_override("separation", 10)
	_escape_row.visible = false
	mid.add_child(_escape_row)
	_escape_row.add_child(UiWidgets.label("Escape", 30, &"Bold"))
	_escape = SegBar.new(10)
	_escape.color = UiTheme.BAR_ESCAPE
	_escape.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_escape.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_escape_row.add_child(_escape)

	_pause = UiWidgets.icon_btn("pause")
	_pause.pressed.connect(func() -> void: pause_pressed.emit())
	_bar_row.add_child(_pause)


## Tutorial hint strip with SKIP, under the bar. It pushes the slot and the map down.
func _make_hint() -> void:
	_hint_panel = PanelContainer.new()
	_hint_panel.visible = false
	_hint_panel.add_theme_stylebox_override("panel", _cue("black"))
	_hint_panel.custom_minimum_size = Vector2(BAR_W, 0)
	_hint_panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_col.add_child(_hint_panel)
	var hrow := HBoxContainer.new()
	_hint_panel.add_child(hrow)
	_hint = Label.new()
	_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.add_theme_font_size_override("font_size", UiTheme.fs(36))
	hrow.add_child(_hint)
	_skip = Button.new()
	_skip.text = "Skip"
	_skip.focus_mode = Control.FOCUS_NONE
	_skip.add_theme_font_size_override("font_size", UiTheme.fs(32))
	_skip.pressed.connect(func() -> void: skip_pressed.emit())
	hrow.add_child(_skip)


func _clock(parent: Control) -> Label:
	var pc := _pill(UiTheme.hud_plate(), UiTheme.HUD_LINE, 18)
	pc.add_theme_stylebox_override("panel", UiTheme.sign_box(UiTheme.hud_plate(), UiTheme.HUD_LINE, 3, 0, 18, 22, 12))
	pc.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	parent.add_child(pc)
	var l := UiWidgets.label("", 30, &"Bold")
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

## The messages in the slot, most urgent first: police alert, checkpoint and lap banner, lost, slowed, slipstream, steering
## hint, radio and, last, the touge run. Each is a road sign: red you lose something, green progress, yellow act now, blue
## police, black the rest.
func _make_messages() -> void:
	_alert = _message("red")
	_alert_icon = _cue_icon(_alert, "warn")
	_alert_text = _cue_text(_alert, "", 40)
	_alert_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_alert_text.add_theme_constant_override("line_spacing", -10)
	_banner = _message("green")
	var brow := _banner.get_child(0) as HBoxContainer
	_banner_icon = _cue_icon(_banner, "check")
	_banner_text = _cue_text(_banner, "", 40)
	_banner_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_banner_text.add_theme_constant_override("line_spacing", -12)
	_banner_sub = UiWidgets.label("", 34, &"Bold")
	brow.add_child(_banner_sub)

	_hidden = _message("blue")
	_cue_icon(_hidden, "loff")
	_hidden_text = _cue_text(_hidden, "Rival lost sight of you", 40)

	_slowed = _message("red")   # the sign's colour is never alone: a triangle and the word
	_cue_icon(_slowed, "tri")
	_cue_text(_slowed, "Slowed", 40)

	_slip_chip = _message("black")   # GDM-19: the word and a fill bar
	_slip_icon = _cue_icon(_slip_chip, "up")
	_slip_word = _cue_text(_slip_chip, "Slipstream", 40)
	_slip_word.size_flags_horizontal = Control.SIZE_FILL
	_slip_bar = SegBar.new(20)
	_slip_bar.color = UiTheme.YELLOW
	_slip_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_slip_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_slip_chip.get_child(0).add_child(_slip_bar)

	_steer_hint = _message("black")
	var hint := _cue_text(_steer_hint, "Hold an arrow to steer\nHold Slide to drift", 34)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	_radio = _message("black")
	var words := VBoxContainer.new()
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_theme_constant_override("separation", 0)
	_radio.get_child(0).add_child(words)
	_radio_who = UiWidgets.label("", 30, &"Bold")
	words.add_child(_radio_who)
	_radio_text = UiWidgets.label("", 30, &"Bold")
	_radio_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_radio_text.add_theme_constant_override("line_spacing", -4)
	words.add_child(_radio_text)

	_pen = _message("black")
	_pen_text = _cue_text(_pen, "", 34)


func _cue_icon(message: PanelContainer, icon_name: String) -> TextureRect:
	var ic := _icon_rect(icon_name, UiTheme.WHITE, 52)
	message.get_child(0).add_child(ic)
	return ic


func _cue_text(message: PanelContainer, text: String, size: int) -> Label:
	var l := UiWidgets.label(text, size, &"Heading")
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	message.get_child(0).add_child(l)
	return l


## The sign of one tone, built once.
func _cue(tone: String) -> StyleBox:
	if not _cues.has(tone):
		var fill: Color = {"red": UiTheme.CUE_RED, "green": UiTheme.GREEN, "blue": UiTheme.BLUE, "yellow": UiTheme.YELLOW, "black": UiTheme.MAP_BG}[tone]
		_cues[tone] = UiTheme.sign_box(fill, UiTheme.INK, 4, 5, 18, 26, 6) if tone == "yellow" else UiTheme.sign_box(fill, UiTheme.WHITE, 4, 0, 18, 26, 6)
	return _cues[tone]


## A message's sign, and the ink or white its words and picture need on it.
func _tone(message: PanelContainer, tone: String) -> void:
	message.add_theme_stylebox_override("panel", _cue(tone))
	var ink := UiTheme.INK if tone == "yellow" else UiTheme.WHITE
	for c: Node in message.get_child(0).get_children():
		if c is Label:
			(c as Label).add_theme_color_override("font_color", ink)
		elif c is TextureRect:
			(c as TextureRect).modulate = ink


## An empty message that fills the slot; its content goes in the row inside it.
func _message(tone: String) -> PanelContainer:
	var pc := _pill(UiTheme.MAP_BG, UiTheme.MAP_BG, 18)
	pc.add_theme_stylebox_override("panel", _cue(tone))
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
	return _map_plate.get_global_rect() if _map_plate != null else Rect2()


## The combo: a yellow xN tag beside a 5-step meter, so the count never relies on colour.
func _make_combo() -> PanelContainer:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	pc.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pc.visible = false
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pc.add_child(row)
	var badge := UiWidgets.chip("x1", UiTheme.INK, UiTheme.YELLOW, 36)
	_combo_x = badge.find_children("*", "Label", true, false)[0]
	row.add_child(badge)
	var meter := HBoxContainer.new()
	meter.add_theme_constant_override("separation", 4)
	meter.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	meter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in 5:
		var seg := ColorRect.new()
		seg.custom_minimum_size = Vector2(36, 22)
		seg.color = UiTheme.SLOT
		seg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		meter.add_child(seg)
		_combo_steps.append(seg)
	row.add_child(meter)
	return pc


func _set_combo(n: int) -> void:
	_combo.visible = n > 0
	_combo_x.text = "x%d" % n
	for i in _combo_steps.size():
		_combo_steps[i].color = UiTheme.YELLOW if i < n else UiTheme.SLOT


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
	var out := RearMirror.SIZE.x * 0.5 + SIGN_GAP   # the corner sign stands on the map's side of the mirror
	_arrow.align = 1.0 if left else 0.0
	_arrow.offset_left = -out - SIGN_ROOM if left else out
	_arrow.offset_right = _arrow.offset_left + SIGN_ROOM
	_arrow.queue_redraw()
	for c: Control in [_bar, _hint_panel, _score_row, _slot_col]:
		c.size_flags_horizontal = Control.SIZE_SHRINK_END if left else Control.SIZE_SHRINK_BEGIN
	_place_controls()


func _place_controls() -> void:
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
	_map_plate.offset_transform_enabled = l.map != l.map_default
	_map_plate.offset_transform_position = l.map.get_center() - l.map_default.get_center()
	_map_plate.offset_transform_scale = Vector2(m, m)
	_map_plate.modulate.a = float(l.visibility.get("map", 1.0))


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


## The two rivals that get a label over the road: the nearest one ahead, and the one that sees the player (the nearest
## ahead while none does, which reads "Lost you"). gaps: metres ahead along the road, 0 or less is behind. sight_m is 0
## while the lamps rule is off. -1 = none.
static func pick_tags(gaps: Array, sees: Array, card_m: float, sight_m: float) -> Dictionary:
	var out := {"card": -1, "sight": -1}
	var seer := -1
	for i in gaps.size():
		var g := float(gaps[i])
		if g <= 0.0:
			continue
		if g <= card_m and (out.card < 0 or g < float(gaps[out.card])):
			out.card = i
		if g <= sight_m:
			if out.sight < 0 or g < float(gaps[out.sight]):
				out.sight = i
			if bool(sees[i]) and (seer < 0 or g < float(gaps[seer])):
				seer = i
	if seer >= 0:
		out.sight = seer
	return out


## GDM-15: the label over the rival that sees the player or has lost them. Display only.
func _make_sight() -> void:
	_sight = _pill(UiTheme.YELLOW, UiTheme.INK, 9)
	_sight_text = UiWidgets.label("", 30, &"Heading", UiTheme.INK)
	_sight.add_child(_sight_text)
	_root.add_child(_sight)
	_make_rival()


func _make_rival() -> void:
	_rival = _pill(UiTheme.hud_plate(), UiTheme.HUD_LINE, 14)
	var sb := _rival.get_theme_stylebox("panel") as StyleBoxFlat
	sb.content_margin_left = 10
	sb.set_border_width_all(3)
	_root.add_child(_rival)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 14)
	_rival.add_child(row)
	_rival_face = UiWidgets.icon_rect("", UiTheme.WHITE, 88)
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
	_rival_icon = UiWidgets.icon_rect("", UiTheme.YELLOW, 32)
	line.add_child(_rival_icon)
	_rival_type = UiWidgets.label("", 30, &"Bold", UiTheme.YELLOW)
	line.add_child(_rival_type)
	_rival_bar = SegBar.new()
	_rival_bar.custom_minimum_size = Vector2(0, 14)
	_rival_bar.color = UiTheme.RED
	col.add_child(_rival_bar)
	_rival_state = UiWidgets.label("", 30, &"Bold")
	_rival_state.visible = false
	col.add_child(_rival_state)


## who: {"id", "name"} and, for a driver of data/rivals.json, "type"; {} hides it. pressure 0..1, below 0 for a rival that
## has none. at: the point over the car. compact: only the name.
func set_rival(who: Dictionary, pressure: float, at: Vector2, compact: bool = false) -> void:
	_rival.visible = not who.is_empty()
	if who.is_empty():
		_rival_id = ""
		return
	var key := "%s %s" % [who.get("id", ""), who.name]
	compact = compact or not who.has("type")
	if _rival_id != key or compact != _rival_compact:
		_rival_id = key
		_rival_compact = compact
		_rival_name.text = who.name
		_rival_face.visible = not compact
		_rival_icon.get_parent().visible = not compact
		_rival_bar.visible = not compact and pressure >= 0.0
		if not compact:
			var type := Rivals.type_of(who.type)
			_rival_face.texture = Rivals.portrait(who.id)
			_rival_icon.texture = UiTheme.icon(type.icon)
			_rival_type.text = "Grudge %d, %s" % [who.grudge, type.name] if who.has("grudge") else str(type.name)
		_rival.reset_size()
	_rival_bar.set_progress(maxf(pressure, 0.0))
	_place_label(_rival, at)


## Over the car, on the screen, and never on the mirror or the corner sign: a label that would touch one is hidden.
func _place_label(label: Control, at: Vector2) -> void:
	var room := (_root.size - label.size).max(Vector2.ZERO)
	label.position = (at - Vector2(label.size.x * 0.5, label.size.y)).clamp(Vector2.ZERO, room)
	var sign := _arrow.sign_rect()
	var box := Rect2(label.position, label.size)
	label.visible = not (sign.has_area() and box.intersects(sign.grow(6.0))) and not box.intersects(_mirror.get_global_rect().grow(6.0))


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
	_alert_icon.visible = tone != "blue"
	_tone(_alert, "yellow" if tone == "gold" else tone)
	_alert_left = seconds
	_want(_alert, true)


func set_police(cars: Array[CarController]) -> void:
	_map.police = cars
	_heat = _pill(UiTheme.hud_plate(), UiTheme.HUD_LINE, 18)
	_heat.size_flags_horizontal = Control.SIZE_SHRINK_END if left_handed else Control.SIZE_SHRINK_BEGIN
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 4)
	_heat.add_child(box)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 12)
	box.add_child(row)
	_heat_label = UiWidgets.label("HEAT 1", 32, &"Bold")
	row.add_child(_heat_label)
	for i in 3:
		var l := _icon_rect("disc", UiTheme.HUD_EDGE, 34)
		row.add_child(l)
		_heat_lamps.append(l)
	_heat_bar = ProgressBar.new()
	_heat_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_heat_bar.show_percentage = false
	_heat_bar.min_value = 0.0
	_heat_bar.max_value = 1.0
	_heat_bar.custom_minimum_size = Vector2(0, 8)
	box.add_child(_heat_bar)
	_slot_col.add_child(_heat)
	UiTheme.finalize(_heat)
	set_heat(0)


## Lit lamps carry the number; progress shows climb toward the next heat level.
func set_heat(n: int, progress: float = 0.0, capped: bool = false) -> void:
	_heat_n = n
	if _heat == null:
		return
	_heat.visible = n > 0
	if _heat_label != null:
		_heat_label.text = ("HEAT %d MAX" % n) if capped and n > 0 else ("HEAT %d" % n)
	if _heat_bar != null:
		_heat_bar.value = 1.0 if capped else clampf(progress, 0.0, 1.0)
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


func set_speedbreaker(shown: bool, meter: float, active: bool) -> void:
	if _controls != null:
		_controls.set_speedbreaker(shown, meter, active)


## A button only hears the first finger (the engine makes a mouse of that one). The camera button also takes a tap made
## while another finger is steering.
func _input(event: InputEvent) -> void:
	var t := event as InputEventScreenTouch
	if t != null and t.pressed and t.index > 0 and _view != null and _view.is_visible_in_tree() and _view.get_global_rect().has_point(t.position):
		view_pressed.emit()


## GDM-34: the speed is on the dashboard in the cockpit, and the live mirror wears the interior's frame.
func set_view(view: String) -> void:
	_gauge.visible = view != "cockpit"
	if _mirror == null:
		return
	if view == "cockpit" and is_instance_valid(_mirror.car):
		var interior := str(Config.cockpit_for(_mirror.car.car_id).get("interior", "saloon"))
		if interior == "kart":
			_mirror.reset_frame()
		else:
			var st := CockpitInteriors.style_of(interior)
			_mirror.set_cockpit_frame(st.mirror_bg, st.mirror_edge, float(st.mirror_r))
	else:
		_mirror.reset_frame()


## left, right: metres to the nearest car beside or just behind on that side, below 0 = none. police: metres to the police
## behind, below 0 = none.
func set_around(left: float, right: float, police: float) -> void:
	if _beside.is_empty():
		if left < 0.0 and right < 0.0 and police < 0.0:
			return
		for k in 2:
			var t := _icon_rect("near_left" if k == 0 else "near_right", UiTheme.RED, 0)
			t.set_anchors_preset(Control.PRESET_CENTER_LEFT if k == 0 else Control.PRESET_CENTER_RIGHT)
			t.offset_left = 8.0 if k == 0 else -104.0
			t.offset_right = t.offset_left + 96.0
			t.offset_top = -48.0
			t.offset_bottom = 48.0
			_root.add_child(t)
			_beside.append(t)
		_behind = _pill(UiTheme.hud_plate(), UiTheme.HUD_LINE, 18)
		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", 8)
		_behind.add_child(row)
		row.add_child(_icon_rect("cop", UiTheme.WHITE, 48))
		_behind_text = UiWidgets.label("", 30, &"Bold")
		_behind_text.add_theme_constant_override("line_spacing", -8)
		row.add_child(_behind_text)
		_root.add_child(_behind)
		UiTheme.finalize(_behind)
	for k in 2:
		var d := left if k == 0 else right
		_beside[k].visible = d >= 0.0
		_beside[k].modulate.a = clampf(1.3 - d / 12.0, 0.35, 1.0)
	_behind.visible = police >= 0.0
	if police >= 0.0:
		_behind_text.text = "%d m\nbehind" % roundi(police)
		_behind.reset_size()
		var g := _controls.layout.gauge   # beside the speed, on the side of the throttle hand
		_behind.position = Vector2(g.position.x - _behind.size.x - 15.0 if left_handed else g.end.x + 15.0, g.end.y - _behind.size.y)


func set_headlights(shown: bool, on: bool) -> void:
	_controls.set_headlights(shown, on)


## state: SIGHT_*. at: the screen point above the rival. who: its name. on_card: it is the rival the card is on, so the card
## says it. Words carry the meaning; the colour only repeats it.
func set_sight(state: int, at: Vector2, who: String = "", on_card: bool = false) -> void:
	if state != _sight_state:
		if state == SIGHT_LOST:
			_want(_hidden, true)
			_hidden_left = float(Config.feedback.get("headlights", {}).get("banner_s", 1.5))
		elif state == SIGHT_SEES:
			_want(_hidden, false)
		_sight_state = state
		if state != SIGHT_NONE:
			var sb := _sight.get_theme_stylebox("panel") as StyleBoxFlat
			sb.bg_color = UiTheme.YELLOW if state == SIGHT_SEES else UiTheme.WHITE
	var word := "" if state == SIGHT_NONE else ("Sees you" if state == SIGHT_SEES else "Lost you")
	_sight_on_card = on_card and state != SIGHT_NONE
	if _rival_state.text != (word if _sight_on_card else ""):
		_rival_state.text = word if _sight_on_card else ""
		_rival_state.visible = _sight_on_card
		_rival.reset_size()
	_sight.visible = state != SIGHT_NONE and not _sight_on_card
	if not _sight.visible:
		return
	var text := word if who == "" else "%s: %s" % [who, word]
	if _sight_text.text != text:
		_sight_text.text = text
		_sight.reset_size()
	if _rival.visible and Rect2(_rival.position, _rival.size).intersects(Rect2(at - Vector2(_sight.size.x * 0.5, _sight.size.y), _sight.size)):
		at.y = _rival.position.y - 8.0
	_place_label(_sight, at)


## s: the charge 0..1. sling: the slingshot 0..1, shown as its own word while it pulls.
func set_slipstream(s: float, sling: float = 0.0) -> void:
	var slung := sling > 0.0
	if slung != (_slip_word.text != "Slipstream"):
		_slip_word.text = "Slingshot! Pull out now" if slung else "Slipstream"
		_tone(_slip_chip, "yellow" if slung else "black")
		_slip_bar.visible = not slung
	_slip_bar.set_progress(sling if sling > 0.0 else s)
	_want(_slip_chip, s > 0.0 or sling > 0.0)


## Wire the HUD to the player car, the track (mini-map, curve arrow) and the other cars.
func bind(car: CarController, track: Track, rivals: Array[CarController], suspects: bool) -> void:
	_car = car
	_track = track
	_map.suspect_color = UiTheme.SUSPECT if suspects else UiTheme.MUTED
	_map.suspects = suspects
	_mirror.car = car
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
			_set_big("")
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
	var tyre_left := Tyres.left_percent(tyre_set, sim.slide_m, tyre_road)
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
		var isz := clampf(l.size.y * 0.8, 48.0, 90.0) * float(pose.scale)
		l.size = l.get_minimum_size()
		var base := _inset.y + EDGE + SCORE_TOP + 170.0
		l.position = Vector2((_root.size.x - l.size.x) * 0.5, base + float_px + float(i) * 8.0 - float(pose.rise) * float_px)
		l.pivot_offset = l.size * 0.5
		l.scale = Vector2.ONE * float(pose.scale)
		l.modulate.a = float(pose.alpha)
		l.visible = true
		# the shape sits to the left of the text
		ic.size = Vector2(isz, isz)
		ic.position = Vector2((_root.size.x - l.size.x * float(pose.scale)) * 0.5 - isz - 16.0, l.position.y + (l.size.y - isz) * 0.5)
		ic.modulate.a = float(pose.alpha)
		ic.visible = true


## Quest and test drive text under the message slot.
func set_text(t: String) -> void:
	_info.text = t
	_info.visible = t != ""


func set_pursuit(on: bool) -> void:
	_pursuit = on
	_escape_row.visible = on
	_mid_bar.color = UiTheme.BAR_BUST if on else UiTheme.YELLOW


## Persistent big text (countdown). Empty string clears it unless a banner is showing.
func show_big(text: String) -> void:
	if _banner_left <= 0.0:
		_set_big(text)


func _set_big(text: String) -> void:
	_big.visible = text != ""
	if _big.text == text:
		return
	_big.text = text
	_big.add_theme_font_size_override("font_size", UiTheme.fs(200 if text.length() <= 3 else 96))
	_big.reset_size()


func banner(text: String, seconds: float = 1.2, color: Color = UiTheme.WHITE) -> void:
	# short words (CHECKPOINT, LAP, FINAL LAP, GO!) go in the message slot; the countdown uses show_big()
	var sub := ""
	var head := text
	if text.contains("  "):
		head = text.get_slice("  ", 0)
		sub = text.get_slice("  ", 1)
	_banner_text.text = head
	_banner_sub.text = sub
	var checkpoint := head.begins_with("CHECKPOINT") and not head.contains("MISSED")
	var lost := head.contains("WRONG") or head.contains("MISSED") or head.contains("NOT COUNTED") or head.contains("IMMOBILIZED") or head.contains("SPIKED") or (head.begins_with("-") and color == UiTheme.RED_TEXT)
	_banner_icon.texture = UiTheme.icon("check" if checkpoint else ("redo" if head.contains("WRONG") else ("tri" if lost else "flag")))
	_tone(_banner, "red" if lost else "green")
	_banner_sub.visible = sub != ""
	_want(_banner, true)
	_set_big("")
	_banner_left = seconds


func clear_wrong_way() -> void:
	if _banner_text != null and _banner_text.text == "WRONG WAY":
		_banner_left = 0.0
		_want(_banner, false)


func set_siren_button(shown: bool, on: bool) -> void:
	if _siren == null:
		return
	_siren.visible = shown
	if not shown:
		return
	_siren.text = "SIREN ON" if on else "SIREN"
	var sb := StyleBoxFlat.new()
	sb.bg_color = UiTheme.BLUE if on else UiTheme.hud_plate()
	sb.border_color = UiTheme.RED_TEXT if on else UiTheme.HUD_LINE
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(16)
	_siren.add_theme_stylebox_override("normal", sb)
	_siren.add_theme_stylebox_override("hover", sb)
	_siren.add_theme_stylebox_override("pressed", sb)


func show_immobilized(title: String, remaining_s: float) -> void:
	if remaining_s <= 0.0:
		if _banner_text != null and (_banner_text.text == "CAR IMMOBILIZED" or _banner_text.text == "TIRES SPIKED"):
			_banner_left = 0.0
			_want(_banner, false)
		return
	var secs := maxi(ceili(remaining_s), 1)
	banner("%s  %d" % [title, secs], 0.25, UiTheme.RED_TEXT)


## GDM-16: one radio line in the message slot, 3.5 s. Anything about driving goes first.
func radio(who: Dictionary, text: String) -> void:
	_radio_who.text = str(who.name)
	_radio_who.add_theme_color_override("font_color", UiTheme.readable(Color.html(str(who.color))))
	_radio_text.text = text
	_radio.set_meta("police_radio", false)
	_radio_left = 3.5
	_hint_left = 0.0
	_want(_steer_hint, false)
	_want(_radio, true)


func is_story_radio_showing() -> bool:
	return _radio_left > 0.0 and _radio.get_meta("police_radio", false) == false


## Police radio subtitle in the existing message slot (lowest priority, never covers the corner sign).
func police_radio_line(speaker: String, text: String, duration_s: float) -> void:
	if is_story_radio_showing():
		return
	_radio_who.text = speaker
	_radio_who.add_theme_color_override("font_color", UiTheme.readable(UiTheme.BOOST_TEXT))
	_radio_text.text = text
	_radio.set_meta("police_radio", true)
	_radio_left = maxf(duration_s, 1.5)
	_want(_radio, true)


## GDM-18: the bar of a run against the clock: the lap, its time and the next medal.
func update_trial(lap: int, laps: int, time_s: float, goal: String, done: float, to_go_m: float) -> void:
	_show_cells()
	_place.add_theme_font_size_override("font_size", UiTheme.fs(56))
	_place.text = TimeTrialRule.time_text(time_s)
	_place_sub.text = ""
	_place_of.text = ""
	_mid.text = "Lap %d of %d" % [lap, laps] if laps > 0 else "%d m to go" % (ceili(maxf(to_go_m, 0.0) / 10.0) * 10)
	_mid_bar.set_progress(done)
	_time.text = goal


## GDM-30. margin: + = the player is ahead (m). The bar fills towards the gap that wins at once: red when that is the rival.
func update_touge(run: int, leads: bool, margin: float, win_gap: float, to_go_m: float, rival: String) -> void:
	_show_cells()
	_place.add_theme_font_size_override("font_size", UiTheme.fs(48))
	_place.text = TougeRules.signed(margin)
	_place_sub.text = ""
	_place_of.text = ""
	_mid.text = "Keep %s behind" % rival if leads else "Catch %s" % rival
	_pen_text.text = "Run %d" % (run + 1)
	_want(_pen, true)
	_mid_bar.color = UiTheme.GREEN if margin >= 0.0 else (UiTheme.RED if margin < -win_gap * 0.5 else UiTheme.YELLOW)
	_mid_bar.set_progress(absf(margin) / win_gap)
	_time.text = "%d m" % (ceili(maxf(to_go_m, 0.0) / 10.0) * 10)


## Big Rework page 11: the score, the multiplier, and how close, at what angle and on what line the player follows.
func update_tandem(points: int, mult: int, gap: float, angle_ok: bool, line_ok: bool, close: float, to_go_m: float, lead: String) -> void:
	_show_cells()
	_place.add_theme_font_size_override("font_size", UiTheme.fs(48))
	_place.text = UiWidgets._num(points)
	_place_sub.text = ""
	_place_of.text = ""
	_mid.text = "%s, %d m" % [lead.capitalize(), roundi(gap)]
	_tags.visible = angle_ok or line_ok
	_tags.get_child(0).visible = angle_ok
	_tags.get_child(1).visible = line_ok
	_mid_bar.color = UiTheme.GREEN if close >= 1.0 else (UiTheme.YELLOW if close > 0.0 else UiTheme.RED)
	_mid_bar.set_progress(close)
	_mid_right.text = "%d m left" % (ceili(maxf(to_go_m, 0.0) / 10.0) * 10)
	_time.text = "x%d" % mult


## GDM-29. combo_share: how much of the combo's time is left. gate: how much of the stretch to the next gate is done.
func update_highway(clock: float, points: int, combo: int, combo_share: float, gate: float, gate_m: float) -> void:
	_show_cells()
	_place.add_theme_font_size_override("font_size", UiTheme.fs(84))
	_place.add_theme_color_override("font_color", UiTheme.WHITE if clock > 5.0 else UiTheme.RED_TEXT)
	_place.text = str(ceili(clock))
	_place_sub.text = "s"
	_place_of.text = ""
	_mid.text = "Gate in %d m" % (ceili(maxf(gate_m, 0.0) / 10.0) * 10)
	_mid_bar.color = UiTheme.BOOST_TEXT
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
		_near = _message("black")
		_slot.move_child(_near, _pen.get_index())
		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", 20)
		_near.add_child(row)
		_near_x = UiWidgets.label("", 48, &"Heading", UiTheme.YELLOW)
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
	_escape_row.visible = false
	_time.text = "%.1f km" % (to_go_m / 1000.0)
	var lines: Array[String] = []
	for n: Array in names:
		lines.append("%s  down" % n[0] if n[1] else str(n[0]))
	_hunted.text = "\n".join(lines)
	_hunted.visible = true
	_hunted_plate.visible = true


## Big Rework page 10, the cargo run: boxes on board, how close one is to going over, the way left and the clock.
func update_cargo(on_board: int, total: int, danger: float, drop_m: float, time_left: float) -> void:
	_show_cells()
	_place.add_theme_font_size_override("font_size", UiTheme.fs(48))
	_place.text = "%d/%d" % [on_board, total]
	_mid.text = "Boxes"
	_mid_right.text = "%d m" % int(drop_m)
	_mid_bar.color = UiTheme.GREEN if danger < 0.4 else (UiTheme.YELLOW if danger < 0.75 else UiTheme.RED)
	_mid_bar.set_progress(danger)
	_escape_row.visible = false
	_time.text = fmt_time(maxf(time_left, 0.0))


## Big Rework page 2, the hunt: the clock, the suspect's health (it never refills) and how close it is to getting away.
func update_pursuit(time_left: float, health: float, health_max: float, escape: float, dist: float) -> void:
	_show_cells()
	_place.add_theme_font_size_override("font_size", UiTheme.fs(56))
	_place.text = fmt_time(time_left)
	_mid.text = "Suspect health"
	_mid_right.text = "%d" % ceili(health)
	_mid_bar.set_progress(clampf(health / maxf(health_max, 1.0), 0.0, 1.0))
	_escape.set_progress(escape)
	_time.text = "%d m" % int(dist)


func _show_cells() -> void:
	if not _cells.visible:
		_cells.visible = true
		_bar.custom_minimum_size = Vector2(BAR_W, BAR_H)


static func fmt_time(s: float) -> String:
	if not is_finite(s):   # never finished: wrecked
		return "DNF"
	var m := int(s / 60.0)
	return "%d:%04.1f" % [m, s - m * 60.0]


var _lines: SpeedLines
var _edges: EdgeGlow


## GDM-15 / GDM-19: the screen edges. Both 0..1 and already eased.
func set_edges(sling: float, dark: float, slow: float = 0.0) -> void:
	if _edges == null:
		if sling <= 0.0 and dark <= 0.0 and slow <= 0.0:
			return
		_edges = EdgeGlow.new()
		_root.add_child(_edges)
		_root.move_child(_edges, 0)
	_edges.show_amounts(sling, dark, slow)


func set_speed_lines(on: bool, alpha: float = 1.0) -> void:
	if _lines == null:
		_lines = SpeedLines.new()
		_root.add_child(_lines)
		_root.move_child(_lines, 0)
	_lines.active = on
	_lines.modulate.a = alpha
