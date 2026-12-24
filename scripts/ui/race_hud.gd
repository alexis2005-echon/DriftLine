class_name RaceHud
extends CanvasLayer
## Race HUD (UI-02, UI-03): curved speed gauge (boost arc only with a Turbo), drift score + combo, place and lap chips, timer, popups,
## bust + escape meters in Pursuit, mini-map, pause button, tutorial hints. Built from containers and
## anchors inside the OS safe area. Nothing interactive in the bottom 35% (that is the swipe zone);
## only the pause button (top right / top left for left-handed) is a button.

signal pause_pressed
signal skip_pressed

const SIGHT_NONE := 0      # GDM-15: what the nearest rival ahead knows about the player
const SIGHT_SEES := 1
const SIGHT_LOST := 2

var left_handed := false

var _root: Control
var _top: HBoxContainer
var _map: MiniMap
var _centre: VBoxContainer
var _right: VBoxContainer
var _score: Label
var _combo: PanelContainer      # combo pill: xN badge, COMBO, 5-step meter
var _combo_x: Label
var _combo_steps: Array[ColorRect] = []
var _left: VBoxContainer
var _banner: PanelContainer
var _banner_icon: TextureRect
var _banner_text: Label
var _banner_sub: Label
var _swipe_hint: Control
var _swipe_text: Label
var _hint_left := 8.0
var _pop_icons: Array[TextureRect] = []
var _info: Label
var _pause: Button
var _pursuit_box: VBoxContainer
var _bust: ProgressBar
var _escape: ProgressBar
var _hint_panel: PanelContainer
var _hint: Label
var _skip: Button
var _big: Label
var _gauge: SpeedGauge
var _slip_chip: PanelContainer   # GDM-19, above the gauge (or the fixed steering ring)
var _slip_bar: ProgressBar
var _slip_base := 0.0            # px above the screen bottom that clears the gauge
var _chip_place: Label
var _chip_lap: Label
var _chip_time: Label          # ENV-10
var _lamp: Panel               # GDM-15 headlight button; drawn here, touched through SwipeInput
var _lamp_icon: TextureRect
var _lamp_on := true
var _sight: PanelContainer     # "Sees you" / "Lost you" over the nearest rival ahead
var _sight_text: Label
var _sight_state := SIGHT_NONE
var _hidden: PanelContainer
var _hidden_text: Label
var _hidden_left := 0.0
var _pool := PopupPool.new()
var _pop_labels: Array[Label] = []
var _last_banked := 0.0
var _banner_left := 0.0
var _acc := 0.0
var _car: CarController
var _last_combo := 0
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
	margin.add_theme_constant_override("margin_left", 20 + int(inset.x))
	margin.add_theme_constant_override("margin_right", 20 + int(inset.z))
	margin.add_theme_constant_override("margin_top", 16 + int(inset.y))
	margin.add_theme_constant_override("margin_bottom", 16 + int(inset.w))
	_root.add_child(margin)
	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", 10)
	margin.add_child(col)

	# --- top row (about the top 15%): mini-map | score + combo | position, lap, time, pause
	_top = HBoxContainer.new()
	_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top.add_theme_constant_override("separation", 14)
	col.add_child(_top)
	_left = VBoxContainer.new()
	_left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_left.add_theme_constant_override("separation", 16)
	_top.add_child(_left)
	_chip_place = _chip(_left)
	_chip_lap = _chip(_left)
	_chip_time = _chip(_left)
	_info = _label(_left, 32, HORIZONTAL_ALIGNMENT_LEFT)
	_info.custom_minimum_size = Vector2(250, 0)
	_centre = VBoxContainer.new()
	_centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_centre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_centre.add_theme_constant_override("separation", 8)
	_top.add_child(_centre)
	_score = _label(_centre, 96, HORIZONTAL_ALIGNMENT_CENTER)
	_score.theme_type_variation = &"Hero"
	_score.clip_text = true   # a long score must not widen the row past the screen
	_combo = _make_combo()
	_centre.add_child(_combo)
	_right = VBoxContainer.new()
	_right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_right.add_theme_constant_override("separation", 16)
	_top.add_child(_right)
	_pause = UiWidgets.icon_btn("pause")
	_pause.size_flags_horizontal = Control.SIZE_SHRINK_END
	_pause.pressed.connect(func() -> void: pause_pressed.emit())
	_right.add_child(_pause)
	_map = MiniMap.new()
	_map.custom_minimum_size = Vector2(240, 240)
	_map.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_map.size_flags_horizontal = Control.SIZE_SHRINK_END
	_right.add_child(_map)

	# --- pursuit meters + tutorial hint, under the top row
	_pursuit_box = VBoxContainer.new()
	_pursuit_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pursuit_box.visible = false
	col.add_child(_pursuit_box)
	var bl := _label(_pursuit_box, 26, HORIZONTAL_ALIGNMENT_LEFT)
	bl.text = "BUST"
	_bust = _bar(_pursuit_box, UiTheme.BAR_BUST, 30)
	_escape = _bar(_pursuit_box, UiTheme.BAR_ESCAPE, 16)
	_hint_panel = PanelContainer.new()
	_hint_panel.visible = false
	col.add_child(_hint_panel)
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

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(spacer)

	# --- bottom: curved speed gauge (display only; the bottom 35% is the swipe zone)
	_gauge = SpeedGauge.new()
	_gauge.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(_gauge)
	_slip_base = 16.0 + inset.w + SpeedGauge.H + 8.0
	_make_slip_chip()
	_make_headlights(inset)

	# --- popups (UI-03): fixed pool of labels in the upper half, never in the swipe zone
	_pool.configure(Config.feedback.get("popups", {}))
	for i in _pool.slots.size():
		var pl := Label.new()
		pl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		pl.anchor_left = 0.0
		pl.anchor_right = 1.0
		pl.anchor_top = 0.0
		pl.anchor_bottom = 0.0
		pl.visible = false
		_outline(pl)
		_root.add_child(pl)
		_pop_labels.append(pl)
		var ic := TextureRect.new()   # colour is never the only carrier: burst, diamond or a triangle with !
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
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
	# checkpoint / lap banner: an icon, the word, and a time delta, on a dark pill with a coloured edge
	_banner = PanelContainer.new()
	var bsb := StyleBoxFlat.new()
	bsb.bg_color = UiTheme.MAP_BG
	bsb.border_color = UiTheme.checkpoint_color()
	bsb.set_border_width_all(4)
	bsb.set_corner_radius_all(UiTheme.RADIUS)
	bsb.content_margin_left = 48
	bsb.content_margin_right = 48
	bsb.content_margin_top = 16
	bsb.content_margin_bottom = 16
	_banner.add_theme_stylebox_override("panel", bsb)
	_banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_banner.offset_top = 440
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.visible = false
	var brow := HBoxContainer.new()
	brow.add_theme_constant_override("separation", 20)
	brow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.add_child(brow)
	_banner_icon = TextureRect.new()
	_banner_icon.texture = UiTheme.icon("check")
	_banner_icon.custom_minimum_size = Vector2(48, 48)
	_banner_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_banner_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_banner_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	brow.add_child(_banner_icon)
	_banner_text = UiWidgets.label("", 48, &"Heading")
	brow.add_child(_banner_text)
	_banner_sub = UiWidgets.label("", 32, &"Bold", UiTheme.MUTED)
	brow.add_child(_banner_sub)
	_root.add_child(_banner)
	# "swipe to steer" for the first seconds of a race; display only, it never takes a touch
	_swipe_hint = HBoxContainer.new()
	_swipe_hint.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_swipe_hint.offset_bottom = -560
	_swipe_hint.offset_left = 80
	_swipe_hint.offset_right = -80
	_swipe_hint.offset_top = -620
	_swipe_hint.alignment = BoxContainer.ALIGNMENT_CENTER
	_swipe_hint.add_theme_constant_override("separation", 40)
	_swipe_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_swipe_hint.modulate.a = 0.6
	_swipe_hint.add_child(_outlined(UiWidgets.label("◀", 48, &"Heading")))
	_swipe_text = UiWidgets.label("swipe to steer", 32, &"Bold")
	_swipe_hint.add_child(_outlined(_swipe_text))
	_swipe_hint.add_child(_outlined(UiWidgets.label("▶", 48, &"Heading")))
	_root.add_child(_swipe_hint)
	apply_handedness(left_handed)
	_root.theme = UiTheme.get_theme()


func _label(parent: Control, size: int, align: int) -> Label:
	var l := Label.new()
	l.horizontal_alignment = align as HorizontalAlignment
	l.add_theme_font_size_override("font_size", UiTheme.fs(size))
	_outline(l)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


## Screen rectangle of the mini-map (the pause menu keeps it visible).
## ENV-10: the game time, "HH:MM".
func set_time(text: String) -> void:
	_chip_time.text = text
	_chip_time.get_parent().visible = true


func minimap_rect() -> Rect2:
	return _map.get_global_rect() if _map != null else Rect2()


## A HUD chip (place, lap): dark translucent pill with a faint edge, so it reads over any track.
func _chip(parent: Control) -> Label:
	var pc := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = UiTheme.MAP_BG
	sb.border_color = UiTheme.HUD_EDGE
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(UiTheme.RADIUS)
	sb.content_margin_left = 28
	sb.content_margin_right = 28
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
	pc.add_theme_stylebox_override("panel", sb)
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pc.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	pc.visible = false
	parent.add_child(pc)
	var l := Label.new()
	l.theme_type_variation = &"Heading"
	l.add_theme_font_size_override("font_size", UiTheme.fs(48))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pc.add_child(l)
	return l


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
	pc.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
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
	_combo_x = UiWidgets.label("x1", 48, &"Heading", UiTheme.INK)
	badge.add_child(_combo_x)
	row.add_child(badge)
	var word := VBoxContainer.new()
	word.add_theme_constant_override("separation", 4)
	word.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(word)
	word.add_child(UiWidgets.label("COMBO", 32, &"Heading"))
	var meter := HBoxContainer.new()
	meter.add_theme_constant_override("separation", 6)
	meter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in 5:
		var seg := ColorRect.new()
		seg.custom_minimum_size = Vector2(32, 14)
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


func _bar(parent: Control, col: Color, height: int) -> ProgressBar:
	var b := ProgressBar.new()
	b.max_value = 1.0
	b.step = 0.001
	b.show_percentage = false
	b.custom_minimum_size = Vector2(0, height)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.modulate = col
	parent.add_child(b)
	return b


## Left-handed layout: the pause button and mini-map move to the left, place and lap to the right.
func apply_handedness(left: bool) -> void:
	left_handed = left
	if _top == null:
		return
	var px := float(_lamp.get_meta("px"))
	var edges: Vector2 = _lamp.get_meta("edges")
	_lamp.anchor_left = 0.0 if left else 1.0
	_lamp.anchor_right = _lamp.anchor_left
	_lamp.offset_left = edges.x if left else -edges.y - px
	_lamp.offset_right = _lamp.offset_left + px
	if left:
		_top.move_child(_right, 0)
		_top.move_child(_left, _top.get_child_count() - 1)
	else:
		_top.move_child(_left, 0)
		_top.move_child(_right, _top.get_child_count() - 1)
	for c in [_left, _right]:
		for ch in c.get_children():
			if ch is Control and (ch as Control).size_flags_horizontal in [Control.SIZE_SHRINK_BEGIN, Control.SIZE_SHRINK_END]:
				(ch as Control).size_flags_horizontal = Control.SIZE_SHRINK_END if (c == _right) != left else Control.SIZE_SHRINK_BEGIN


## The steer hint: its usual place for the floating control, above the ring for the fixed one. ring_top and ring_r are
## px above the bottom of the screen and the ring radius (fixed only).
func set_steer_control(fixed: bool, ring_top: float = 0.0, ring_r: float = 0.0) -> void:
	_swipe_text.text = "slide to steer" if fixed else "swipe to steer"
	_swipe_hint.offset_bottom = -(ring_top + 16.0) if fixed else -560.0
	_swipe_hint.offset_top = _swipe_hint.offset_bottom - 60.0
	_gauge.tag_beside = ring_r + 16.0 if fixed else 0.0
	_slip_chip.offset_bottom = -(ring_top + 92.0) if fixed else -_slip_base   # fixed: above the ring and its hint
	_slip_chip.offset_top = _slip_chip.offset_bottom


## GDM-15: the round button above the speed gauge, the tag over a rival and the HIDDEN banner. Display only.
func _make_headlights(inset: Vector4) -> void:
	var cfg: Dictionary = Config.feedback.get("headlights", {})
	var px := float(cfg.get("button_px", 160))
	var bottom := -(_slip_base + float(cfg.get("gap_px", 28)))
	_lamp = Panel.new()
	_lamp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lamp.anchor_top = 1.0
	_lamp.anchor_bottom = 1.0
	_lamp.offset_bottom = bottom
	_lamp.offset_top = bottom - px
	_lamp.set_meta("px", px)
	_lamp.set_meta("edges", Vector2(20.0 + inset.x, 20.0 + inset.z))
	_lamp.visible = false
	_lamp_icon = TextureRect.new()
	_lamp_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_lamp_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_lamp_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lamp_icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "top"]:
		_lamp_icon.set("offset_" + side, px * 0.2)
	for side: String in ["right", "bottom"]:
		_lamp_icon.set("offset_" + side, -px * 0.2)
	_lamp.add_child(_lamp_icon)
	_root.add_child(_lamp)
	_style_lamp()

	_sight = _pill(UiTheme.GOLD, UiTheme.GOLD, 32)
	_sight_text = UiWidgets.label("", 32, &"Heading", UiTheme.INK)
	_sight.add_child(_sight_text)
	_root.add_child(_sight)

	_hidden = _pill(UiTheme.MAP_BG, UiTheme.CYAN_TEXT, UiTheme.RADIUS)
	_hidden.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_hidden.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_hidden.offset_top = 320
	_hidden_text = UiWidgets.label("HIDDEN", 48, &"Heading")
	_hidden.add_child(_hidden_text)
	_root.add_child(_hidden)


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


## Gold with a lit lamp icon when on; dark with a cyan edge and a struck-through lamp when off.
func _style_lamp() -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = UiTheme.GOLD if _lamp_on else UiTheme.MAP_BG
	sb.border_color = UiTheme.GOLD_LIP if _lamp_on else UiTheme.CYAN_TEXT
	sb.set_border_width_all(5)
	sb.set_corner_radius_all(int(float(_lamp.get_meta("px")) * 0.5))
	_lamp.add_theme_stylebox_override("panel", sb)
	_lamp_icon.texture = UiTheme.icon("headlight" if _lamp_on else "headlight_off")
	_lamp_icon.modulate = UiTheme.INK if _lamp_on else UiTheme.CYAN_TEXT


func set_headlights(shown: bool, on: bool) -> void:
	_lamp.visible = shown
	if on != _lamp_on:
		_lamp_on = on
		_style_lamp()


## Where the headlight button is on screen; empty while it is hidden.
func lights_rect() -> Rect2:
	return _lamp.get_global_rect() if _lamp.is_visible_in_tree() else Rect2()


## state: SIGHT_*. at: the screen point above the rival. Words carry the meaning; the colour only repeats it.
func set_sight(state: int, at: Vector2) -> void:
	if state != _sight_state:
		if state == SIGHT_LOST:
			_hidden.visible = true
			_hidden_left = float(Config.feedback.get("headlights", {}).get("banner_s", 1.5))
		elif state == SIGHT_SEES:
			_hidden.visible = false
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
		_sight.position = (at - Vector2(_sight.size.x * 0.5, _sight.size.y)).clamp(Vector2.ZERO, room)


## GDM-19: word plus fill bar (never colour alone), display only.
func _make_slip_chip() -> void:
	_slip_chip = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = UiTheme.MAP_BG
	sb.border_color = UiTheme.CYAN
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(UiTheme.RADIUS)
	sb.content_margin_left = 28
	sb.content_margin_right = 28
	sb.content_margin_top = 8
	sb.content_margin_bottom = 12
	_slip_chip.add_theme_stylebox_override("panel", sb)
	_slip_chip.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_slip_chip.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_slip_chip.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_slip_chip.offset_bottom = -_slip_base
	_slip_chip.offset_top = -_slip_base
	_slip_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_slip_chip.visible = false
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_slip_chip.add_child(box)
	var word := UiWidgets.label("SLIPSTREAM", 32, &"Bold", UiTheme.CYAN_TEXT)
	word.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(word)
	_slip_bar = UiWidgets.bar(0.0, UiTheme.CYAN, 14)
	_slip_bar.custom_minimum_size.x = 260.0
	box.add_child(_slip_bar)
	_root.add_child(_slip_chip)


func set_slipstream(s: float) -> void:
	_slip_chip.visible = s > 0.0
	_slip_bar.value = s


## Wire the HUD to the player car, the track (mini-map) and the other cars.
func bind(car: CarController, track: Track, rivals: Array[CarController], suspects: bool) -> void:
	_car = car
	_map.suspect_color = UiTheme.SUSPECT if suspects else UiTheme.PURSUER
	_map.bind(track, car, rivals)


func _process(dt: float) -> void:
	if _hidden_left > 0.0:
		_hidden_left -= dt
		if _hidden_left <= 0.0:
			_hidden.visible = false
	if _banner_left > 0.0:
		_banner_left -= dt
		if _banner_left <= 0.0:
			_big.text = ""
			_banner.visible = false
	if _hint_left > 0.0 and _car != null and not _pursuit:
		_hint_left -= dt
		_swipe_hint.visible = _hint_left > 0.0
	elif _car == null:
		_swipe_hint.visible = false
	_pool.tick(dt)
	_draw_popups()
	if _gauge.slowed_left > 0.0:
		_gauge.slowed_left = maxf(_gauge.slowed_left - dt, 0.0)
		_gauge.queue_redraw()
	if _car == null:
		return
	var sim := _car.sim
	_acc += dt
	if _acc < 0.05:
		return
	_acc = 0.0
	var top_kmh := maxf(sim.model.top_speed * 3.6, 1.0)
	# no Turbo part = no boost arc at all (the gauge draws nothing for it)
	_gauge.set_state(sim.model.speed() * 3.6, top_kmh, sim.boost.equipped(), sim.boost.meter, sim.boost.is_active())
	var sc := sim.scorer
	_score.text = "%d" % int(sc.pending + sc.banked)
	_set_combo(sc.combo)
	if sc.banked > _last_banked + 30.0:   # a drift chain was banked: OK / GREAT / PERFECT by its points
		var pts := sc.banked - _last_banked
		var tier := PopupPool.drift_tier(pts, Config.feedback.get("popups", {}))
		popup(tier, "%s +%d" % [tier, int(pts)])
	_last_banked = sc.banked
	_map.queue_redraw()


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


## The red SLOWED tag next to the speed readout (wall contact, 0.4 s).
func tag_slowed() -> void:
	_gauge.slowed_left = float(Config.feedback.get("popups", {}).get("slowed_tag_s", 0.4))
	_gauge.queue_redraw()


func _draw_popups() -> void:
	var vp := _root.get_viewport_rect().size
	var float_px := float(_pool.cfg.get("float_px", 90.0))
	for i in _pool.slots.size():
		var l := _pop_labels[i]
		var ic := _pop_icons[i]
		if not _pool.slots[i].active:
			l.visible = false
			ic.visible = false
			continue
		var pose := _pool.pose(i, UiTheme.reduced_motion)
		var base_y := vp.y * 0.32 + float(i) * 8.0
		l.position.y = base_y - float(pose.rise) * float_px
		l.pivot_offset = l.size * 0.5
		l.scale = Vector2.ONE * float(pose.scale)
		l.modulate.a = float(pose.alpha)
		l.visible = true
		# the shape sits to the left of the text
		var tw := l.get_minimum_size().x * float(pose.scale)
		var isz := clampf(l.size.y * 0.8, 48.0, 90.0) * float(pose.scale)
		ic.size = Vector2(isz, isz)
		ic.position = Vector2((l.size.x - tw) * 0.5 - isz - 16.0, l.position.y + (l.size.y - isz) * 0.5)
		ic.modulate.a = float(pose.alpha)
		ic.visible = true


func set_text(t: String) -> void:
	_info.text = t


func set_pursuit(on: bool) -> void:
	_pursuit = on
	_pursuit_box.visible = on


## Persistent big text (countdown). Empty string clears it unless a banner is showing.
func show_big(text: String) -> void:
	if _banner_left <= 0.0:
		_big.text = text


func banner(text: String, seconds: float = 1.2, color: Color = UiTheme.TEXT) -> void:
	# short words (CHECKPOINT, LAP, FINAL LAP, GO!) go on the pill under the top row; the countdown uses show_big()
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
	_banner.visible = true
	_big.text = ""
	_banner_left = seconds


## Tutorial hint strip (one short hint at a time) with a SKIP button.
func show_hint(text: String) -> void:
	_hint_panel.visible = text != ""
	_hint.text = text


static func ordinal(n: int) -> String:
	if n % 100 >= 11 and n % 100 <= 13:
		return "th"
	return ["th", "st", "nd", "rd", "th", "th", "th", "th", "th", "th"][n % 10]


func update_race(place: int, total: int, lap: int, laps: int, time_s: float, best_s: float, penalty_s: float) -> void:
	_chip_place.text = "%d%s /%d" % [place, ordinal(place), total]
	_chip_place.get_parent().visible = true
	_chip_lap.get_parent().visible = laps > 0
	if laps > 0:
		_chip_lap.text = "LAP %d/%d" % [mini(lap, laps), laps]
	var t := fmt_time(time_s + penalty_s)
	if penalty_s > 0.0:
		t += "  +%d s" % int(penalty_s)
	if best_s < INF:
		t += "\nBEST %s" % fmt_time(best_s)
	_info.text = t


func update_pursuit(time_left: float, bust: float, escape: float, dist: float) -> void:
	_info.text = "%s\nGAP %d m" % [fmt_time(time_left), int(dist)]
	_bust.value = bust
	_escape.value = escape


static func fmt_time(s: float) -> String:
	var m := int(s / 60.0)
	return "%d:%04.1f" % [m, s - m * 60.0]


var _lines: SpeedLines


func set_speed_lines(on: bool, alpha: float = 1.0) -> void:
	if _lines == null:
		_lines = SpeedLines.new()
		_root.add_child(_lines)
		_root.move_child(_lines, 0)
	_lines.active = on
	_lines.modulate.a = alpha
