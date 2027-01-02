class_name RaceOnlineOverlay
extends Control
## In-race overlay for Online & Tactical HUD:
## 1) Live Ping pill (3 signal bars + ms, color-coded)
## 2) Transparent Mini Taunt Feed panel (always visible at any distance ahead/behind)
## 3) Directional Opponent Distance Indicators (Ahead, Left/Right Blind-Spot, Behind)
## 4) Hold-and-Drag Circular Radial Taunt Wheel (multi-touch isolated, customizable 6 slots, cooldown ring)

signal taunt_triggered(payload: Dictionary)

const BTN_RADIUS := 54.0
const WHEEL_RADIUS := 175.0
const DEADZONE_PX := 46.0
const TAUNT_COOLDOWN_S := 4.5
const FEED_TTL_S := 4.0

var online_mode := false
var left_handed := false

var _ping_pill: PanelContainer
var _ping_lbl: Label
var _feed_box: VBoxContainer
var _feed_entries: Array[Dictionary] = []
var _ind_nodes: Array[PanelContainer] = []
var _ind_lbls: Array[Label] = []

var _wheel_slots: Array[Dictionary] = []
var _slot_pills: Array[PanelContainer] = []
var _slot_lbls: Array[Label] = []
var _btn_center := Vector2.ZERO
var _wheel_open := false
var _active_touch := -1
var _active_idx := -1
var _cooldown_left := 0.0


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	_build_ping()
	_build_feed()
	_build_indicators()
	_build_wheel()
	resized.connect(_layout)
	_layout()


func configure(is_online: bool, mirrored: bool) -> void:
	online_mode = is_online
	left_handed = mirrored
	if _ping_pill != null:
		_ping_pill.visible = online_mode
	if _feed_box != null:
		_feed_box.visible = online_mode
	_reload_wheel_slots()
	_layout()
	queue_redraw()


func _build_ping() -> void:
	_ping_pill = PanelContainer.new()
	_ping_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = UiTheme.HUD_PLATE
	sb.border_color = UiTheme.HUD_LINE
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(14)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	_ping_pill.add_theme_stylebox_override("panel", sb)
	_ping_lbl = UiWidgets.label("▂▄▆ 42 ms", 30, &"Bold", UiTheme.OK)
	_ping_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ping_pill.add_child(_ping_lbl)
	_ping_pill.visible = online_mode
	add_child(_ping_pill)


func _build_feed() -> void:
	_feed_box = VBoxContainer.new()
	_feed_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_feed_box.add_theme_constant_override("separation", 8)
	_feed_box.visible = online_mode
	add_child(_feed_box)


func _build_indicators() -> void:
	for _i in 3:
		var p := PanelContainer.new()
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.visible = false
		var sb := StyleBoxFlat.new()
		sb.bg_color = UiTheme.HUD_PLATE
		sb.border_color = UiTheme.HUD_LINE
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(18)
		sb.content_margin_left = 14
		sb.content_margin_right = 14
		sb.content_margin_top = 4
		sb.content_margin_bottom = 4
		p.add_theme_stylebox_override("panel", sb)
		var l := UiWidgets.label("", 30, &"Bold", UiTheme.WHITE)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.add_child(l)
		add_child(p)
		_ind_nodes.append(p)
		_ind_lbls.append(l)


func _build_wheel() -> void:
	_reload_wheel_slots()


func _reload_wheel_slots() -> void:
	for p in _slot_pills:
		if is_instance_valid(p):
			p.queue_free()
	_slot_pills.clear()
	_slot_lbls.clear()
	_wheel_slots = SocialText.wheel_of(GameState.profile)
	for slot in _wheel_slots:
		var res := SocialText.resolve_slot(slot)
		var p := PanelContainer.new()
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.visible = false
		var sb := StyleBoxFlat.new()
		sb.bg_color = UiTheme.PANEL_DARK
		sb.border_color = UiTheme.LINE
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(20)
		sb.content_margin_left = 16
		sb.content_margin_right = 16
		sb.content_margin_top = 8
		sb.content_margin_bottom = 8
		p.add_theme_stylebox_override("panel", sb)
		var l := UiWidgets.label("%s %s" % [str(res.glyph), str(res.text)], 30, &"Bold", UiTheme.WHITE)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.add_child(l)
		add_child(p)
		_slot_pills.append(p)
		_slot_lbls.append(l)


func _layout() -> void:
	var inset := SafeArea.insets(get_viewport())
	var safe := Rect2(inset.x, inset.y, size.x - inset.x - inset.z, size.y - inset.y - inset.w)
	if _ping_pill != null:
		var px := safe.position.x + 28.0 if left_handed else safe.end.x - 510.0
		_ping_pill.position = Vector2(px, safe.position.y + 24.0)
	if _feed_box != null:
		_feed_box.position = Vector2(safe.position.x + 28.0, safe.position.y + 186.0)
		_feed_box.custom_minimum_size = Vector2(560.0, 0.0)
	# Place circular taunt button on the upper-inside of the right control cluster (or mirrored left)
	var bx := safe.position.x + 270.0 if left_handed else safe.end.x - 270.0
	var by := safe.end.y - 310.0
	_btn_center = Vector2(
		clampf(bx, safe.position.x + WHEEL_RADIUS + 40.0, safe.end.x - WHEEL_RADIUS - 40.0),
		clampf(by, safe.position.y + WHEEL_RADIUS + 40.0, safe.end.y - WHEEL_RADIUS - 40.0)
	)
	_position_wheel_pills()
	queue_redraw()


func _position_wheel_pills() -> void:
	var n := _slot_pills.size()
	if n == 0:
		return
	for i in n:
		var ang := -PI * 0.5 + float(i) * TAU / float(n)
		var pt := _btn_center + Vector2(cos(ang), sin(ang)) * WHEEL_RADIUS
		var p := _slot_pills[i]
		p.reset_size()
		p.position = pt - p.size * 0.5


func set_ping(rtt_ms: float) -> void:
	if _ping_pill == null or not online_mode:
		return
	var tier := SocialText.ping_tier(rtt_ms)
	var bars := "▂▄▆" if tier == "good" else ("▂▄░" if tier == "fair" else "▂░░")
	var col := UiTheme.OK if tier == "good" else (UiTheme.YELLOW if tier == "fair" else UiTheme.RED_TEXT)
	_ping_lbl.text = "%s %d ms" % [bars, roundi(rtt_ms)]
	_ping_lbl.add_theme_color_override("font_color", col)


## Always-visible Transparent Mini Taunt Feed Panel (readable even when sender is far ahead/behind).
func show_taunt(sender_name: String, dist_label: String, glyph: String, text: String) -> void:
	if not online_mode or bool(Prefs.get_s("mute_taunts")):
		return
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 10)
	var bar := ColorRect.new()
	bar.custom_minimum_size = Vector2(5.0, 52.0)
	bar.color = UiTheme.YELLOW
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(bar)

	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", 0)
	var hdr := UiWidgets.label("%s  •  %s" % [sender_name, dist_label], 30, &"Bold", UiTheme.YELLOW)
	hdr.add_theme_color_override("font_shadow_color", UiTheme.INK)
	hdr.add_theme_constant_override("shadow_offset_x", 2)
	hdr.add_theme_constant_override("shadow_offset_y", 2)
	hdr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(hdr)

	var msg := UiWidgets.label("%s %s" % [glyph, text], 30, &"Bold", UiTheme.WHITE)
	msg.add_theme_color_override("font_shadow_color", UiTheme.INK)
	msg.add_theme_constant_override("shadow_offset_x", 2)
	msg.add_theme_constant_override("shadow_offset_y", 2)
	msg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(msg)
	row.add_child(col)

	_feed_box.add_child(row)
	_feed_entries.append({"node": row, "left": FEED_TTL_S})
	while _feed_entries.size() > 2:
		var old: Dictionary = _feed_entries.pop_front()
		if is_instance_valid(old.node):
			(old.node as Node).queue_free()


## Updates directional distance indicators for up to 3 closest opponents (Ahead / Blind-Spot / Behind).
func update_opponents(player: CarController, rivals: Array, names: Array[String]) -> void:
	if player == null or _ind_nodes.is_empty():
		return
	var inset := SafeArea.insets(get_viewport())
	var safe := Rect2(inset.x, inset.y, size.x - inset.x - inset.z, size.y - inset.y - inset.w)
	var fwd := Vector2(sin(player.model.heading), -cos(player.model.heading))
	var right := Vector2(-fwd.y, fwd.x)
	var items: Array[Dictionary] = []
	for i in rivals.size():
		var c: CarController = rivals[i]
		if c == null or not c.visible:
			continue
		var rel := c.model.pos - player.model.pos
		var d := rel.length()
		if d < 1.0 or d > 450.0:
			continue
		var nm := names[i] if i < names.size() else "Rival %d" % (i + 1)
		items.append({"dist": d, "fwd": rel.dot(fwd), "lat": rel.dot(right), "name": nm.left(12)})
	items.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.dist) < float(b.dist))

	for i in _ind_nodes.size():
		var p := _ind_nodes[i]
		if i >= items.size():
			p.visible = false
			continue
		var it := items[i]
		var d := roundi(float(it.dist))
		var f := float(it.fwd)
		var l := float(it.lat)
		var sb := p.get_theme_stylebox("panel") as StyleBoxFlat
		var lbl := _ind_lbls[i]
		var pos := Vector2.ZERO
		if absf(f) <= 14.0 and float(it.dist) < 22.0:
			# Left / Right blind spot
			var on_left := l < 0.0
			lbl.text = "%s %s • %dm" % ["◀" if on_left else "▶", str(it.name), d]
			var col := UiTheme.RED_TEXT if d < 8 else UiTheme.YELLOW
			lbl.add_theme_color_override("font_color", col)
			sb.border_color = col
			p.reset_size()
			var edge_x := safe.position.x + 22.0 if on_left else safe.end.x - p.size.x - 22.0
			pos = Vector2(edge_x, clampf(safe.get_center().y - f * 8.0, safe.position.y + 180.0, safe.end.y - 240.0))
		elif f > 4.0:
			# Ahead
			lbl.text = "▲ %s • %dm" % [str(it.name), d]
			lbl.add_theme_color_override("font_color", UiTheme.BOOST_TEXT)
			sb.border_color = UiTheme.BOOST_TEXT
			p.reset_size()
			var frac := clampf(l / maxf(f, 10.0), -0.8, 0.8)
			pos = Vector2(clampf(safe.get_center().x + frac * safe.size.x * 0.35 - p.size.x * 0.5, safe.position.x + 120.0, safe.end.x - p.size.x - 120.0), safe.position.y + 152.0 + i * 54.0)
		else:
			# Behind (slides horizontally with rear approach angle; red when < 25m)
			lbl.text = "▼ %s • %dm" % [str(it.name), d]
			var col := UiTheme.RED_TEXT if d < 25 else UiTheme.MUTED
			lbl.add_theme_color_override("font_color", col)
			sb.border_color = UiTheme.RED if d < 25 else UiTheme.LINE
			p.reset_size()
			var frac := clampf(l / maxf(absf(f), 10.0), -0.8, 0.8)
			pos = Vector2(clampf(safe.get_center().x + frac * safe.size.x * 0.32 - p.size.x * 0.5, safe.position.x + 240.0, safe.end.x - p.size.x - 240.0), safe.end.y - 76.0 - i * 50.0)
		p.position = pos
		p.visible = true


func _process(dt: float) -> void:
	if _cooldown_left > 0.0:
		_cooldown_left = maxf(_cooldown_left - dt, 0.0)
		queue_redraw()
	var i := _feed_entries.size() - 1
	while i >= 0:
		_feed_entries[i].left = float(_feed_entries[i].left) - dt
		if float(_feed_entries[i].left) <= 0.0:
			var n: Node = _feed_entries[i].node
			if is_instance_valid(n):
				n.queue_free()
			_feed_entries.remove_at(i)
		i -= 1


func _input(event: InputEvent) -> void:
	if not online_mode or not visible:
		return
	if event is InputEventScreenTouch:
		var ev := event as InputEventScreenTouch
		if ev.pressed:
			if _active_touch < 0 and _cooldown_left <= 0.0 and ev.position.distance_to(_btn_center) <= BTN_RADIUS + 18.0:
				_active_touch = ev.index
				_open_wheel(ev.position)
				get_viewport().set_input_as_handled()
		elif ev.index == _active_touch:
			_close_wheel_and_fire()
			_active_touch = -1
			get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		var ev := event as InputEventScreenDrag
		if ev.index == _active_touch and _wheel_open:
			_update_wheel_drag(ev.position)
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed and _active_touch < 0 and _cooldown_left <= 0.0 and mb.position.distance_to(_btn_center) <= BTN_RADIUS + 18.0:
				_active_touch = 999
				_open_wheel(mb.position)
				get_viewport().set_input_as_handled()
			elif not mb.pressed and _active_touch == 999:
				_close_wheel_and_fire()
				_active_touch = -1
				get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and _active_touch == 999 and _wheel_open:
		_update_wheel_drag((event as InputEventMouseMotion).position)


func _open_wheel(pos: Vector2) -> void:
	_wheel_open = true
	_active_idx = -1
	_position_wheel_pills()
	for p in _slot_pills:
		p.visible = true
	_update_wheel_drag(pos)
	queue_redraw()


func _update_wheel_drag(pos: Vector2) -> void:
	var rel := pos - _btn_center
	var next_idx := -1
	if rel.length() >= DEADZONE_PX and not _wheel_slots.is_empty():
		var ang := fposmod(atan2(rel.y, rel.x) + PI * 0.5, TAU)
		var step := TAU / float(_wheel_slots.size())
		next_idx = int(floor((ang + step * 0.5) / step)) % _wheel_slots.size()
	if next_idx != _active_idx:
		_active_idx = next_idx
		if _active_idx >= 0:
			Haptics.pulse("ui_tap")
		for i in _slot_pills.size():
			var p := _slot_pills[i]
			var sb := p.get_theme_stylebox("panel") as StyleBoxFlat
			var hot := i == _active_idx
			sb.bg_color = UiTheme.YELLOW if hot else UiTheme.PANEL_DARK
			sb.border_color = UiTheme.WHITE if hot else UiTheme.LINE
			_slot_lbls[i].add_theme_color_override("font_color", UiTheme.INK if hot else UiTheme.WHITE)
		queue_redraw()


func _close_wheel_and_fire() -> void:
	_wheel_open = false
	for p in _slot_pills:
		p.visible = false
	if _active_idx >= 0 and _active_idx < _wheel_slots.size() and _cooldown_left <= 0.0:
		var res := SocialText.resolve_slot(_wheel_slots[_active_idx])
		_cooldown_left = TAUNT_COOLDOWN_S
		taunt_triggered.emit({"id": str(res.id), "emoji": str(res.emoji), "text": str(res.text)})
	_active_idx = -1
	queue_redraw()


func _draw() -> void:
	if not online_mode:
		return
	var bg := UiTheme.HUD_PLATE if _cooldown_left <= 0.0 else UiTheme.PANEL_DARK
	var rim := UiTheme.YELLOW if _cooldown_left <= 0.0 else UiTheme.LINE
	draw_circle(_btn_center, BTN_RADIUS, bg)
	draw_arc(_btn_center, BTN_RADIUS, 0.0, TAU, 40, rim, 4.0, true)
	if _cooldown_left > 0.0:
		var frac := _cooldown_left / TAUNT_COOLDOWN_S
		draw_arc(_btn_center, BTN_RADIUS + 6.0, -PI * 0.5, -PI * 0.5 + TAU * frac, 40, UiTheme.YELLOW, 5.0, true)
	if _wheel_open:
		draw_arc(_btn_center, DEADZONE_PX, 0.0, TAU, 28, UiTheme.HUD_LINE, 2.5, true)
	var font := UiTheme.get_theme().default_font
	if font != null:
		var glyph := "×" if _wheel_open and _active_idx < 0 else "📣"
		draw_string(font, _btn_center + Vector2(-18.0, 12.0), glyph, HORIZONTAL_ALIGNMENT_CENTER, 36.0, UiTheme.fs(36), UiTheme.WHITE)
