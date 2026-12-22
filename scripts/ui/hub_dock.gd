class_name HubDock
extends Control
## UI-13: the hub dock: a kerb strip over one tab per room. The Race tab is a little wider; the open tab is raised and
## filled, and its badge is hidden. Badges count only things the player can act on (HubInfo).

signal picked(room: String)

const NAMES := {"shop": "Shop", "garage": "Garage", "race": "Race", "events": "Events", "driver": "Driver"}
const KERB_H := 14
const KERB_STEP := 54.0
const PAD := 20
const BADGE := 52
const RAISE := 6

var tabs := {}          # room -> Button
var _names: Dictionary = NAMES
var _bottom := 0.0      # bottom safe inset


## Rebuilds the tabs. badges: room -> count. guided: the room the new-player guide points at.
## names: id -> label for another tab list (the settings screen, UI-17); each id needs an `<id>_tab` icon.
func setup(rooms: Array, active: String, badges: Dictionary, bottom_inset: float, guided: String = "", names: Dictionary = NAMES) -> void:
	_names = names
	_bottom = bottom_inset
	for ch in get_children():
		remove_child(ch)
		ch.queue_free()
	tabs.clear()
	set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	offset_left = 0.0
	offset_right = 0.0
	offset_top = -(KERB_H + UiTheme.DOCK_H + bottom_inset)
	offset_bottom = 0.0
	var row := HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.offset_left = PAD
	row.offset_right = -PAD
	row.offset_top = KERB_H + PAD
	row.offset_bottom = -(bottom_inset + PAD)
	row.add_theme_constant_override("separation", 8)
	add_child(row)
	for id: String in rooms:
		var b := _tab(id, id == active)
		row.add_child(b)
		tabs[id] = b
		if id == guided and id != active:
			UiTheme.pulse(b, false)
		var text := HubInfo.badge_text(int(badges.get(id, 0)))
		if text != "" and id != active:
			b.add_child(_badge(text))
	queue_redraw()


func _tab(id: String, on: bool) -> Button:
	var b := Button.new()
	b.name = "Tab_%s" % id
	b.text = str(_names[id])
	b.theme_type_variation = &"SegButton"
	b.focus_mode = Control.FOCUS_NONE
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.size_flags_stretch_ratio = 1.25 if id == "race" else 1.0
	b.icon = UiTheme.icon(id + "_tab")
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	b.expand_icon = true
	b.add_theme_constant_override("icon_max_width", 72)
	b.add_theme_constant_override("h_separation", 0)
	b.add_theme_font_size_override("font_size", UiTheme.fs(22))
	var box: StyleBox = StyleBoxEmpty.new()
	if on:
		var sb := StyleBoxFlat.new()
		sb.bg_color = UiTheme.ORANGE
		sb.set_corner_radius_all(UiTheme.RADIUS_CARD)
		sb.shadow_color = UiTheme.ORANGE_LIP
		sb.shadow_size = 1
		sb.shadow_offset = Vector2(0, 10)
		sb.expand_margin_top = RAISE
		sb.expand_margin_bottom = -RAISE
		box = sb
	for st in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		b.add_theme_stylebox_override(st, box)
	var tint := UiTheme.INK if on else UiTheme.MUTED
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color",
			"icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_hover_pressed_color"]:
		b.add_theme_color_override(c, tint)
	b.pressed.connect(func() -> void: picked.emit(id))
	return b


func _badge(text: String) -> PanelContainer:
	var pc := PanelContainer.new()
	pc.name = "Badge"
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = UiTheme.WARN_DEEP
	sb.border_color = UiTheme.INK
	sb.set_border_width_all(4)
	sb.set_corner_radius_all(BADGE / 2)
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	pc.add_theme_stylebox_override("panel", sb)
	pc.anchor_left = 1.0
	pc.anchor_right = 1.0
	pc.offset_left = -(26 + BADGE)
	pc.offset_right = -26
	pc.offset_top = 2
	pc.offset_bottom = 2 + BADGE
	pc.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	var l := UiWidgets.label(text, 22, &"Bold")
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	pc.add_child(l)
	return pc


func _draw() -> void:
	draw_rect(Rect2(0, KERB_H, size.x, size.y - KERB_H), UiTheme.INK)
	var x := 0.0
	var light := true
	while x < size.x:
		draw_rect(Rect2(x, 0, minf(KERB_STEP, size.x - x), KERB_H), UiTheme.KERB_LIGHT if light else UiTheme.WARN)
		x += KERB_STEP
		light = not light
