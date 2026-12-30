class_name HudEditor
extends CanvasLayer
## Controls and Parts page 3, Settings > Driving > Edit layout: the race buttons, speedometer and map of the control type in
## use, dragged where the player wants them. Size 70 to 140 %, visibility 30 to 100 %, Reset, Mirror, Save and Test drive.
## An overlap or a place outside the safe area gets a red frame and switches Save off. One layout per control type, saved
## with the settings (and so with the cloud save). The preview uses the race's own ControlLayout, so touch and picture agree.
## Signals: closed, test_drive (after saving).

signal closed
signal test_drive

const NAMES := {"steer": "Left arrow / wheel", "steer_right": "Right arrow", "handbrake": "Slide, right", "handbrake2": "Slide, left", "brake": "Brake, right", "brake2": "Brake, left", "nitro": "Nitro", "lights": "Headlights",
	"tools": "Police tools", "gauge": "Speedometer", "map": "Map"}
const GRAB_PX := 12.0

var from_pause := false     # set before the editor enters the tree: no test drive from a paused race
var selected := ""
var _root: Control
var _controls: TouchControls
var _gauge: SpeedGauge
var _map: PanelContainer
var _marks: Control
var _bar: PanelContainer
var _which: Label
var _size: HSlider
var _clear: HSlider
var _save: Button
var _type := "tap"
var _left_handed := false
var _dragging := false
var _drag_from := Vector2.ZERO
var _drag_rect := Rect2()
var _fitted := false


func _ready() -> void:
	layer = 50
	_type = Steering.usable(str(Prefs.get_s("control_type")))
	_left_handed = bool(Prefs.get_s("left_handed"))
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	var bg := ColorRect.new()
	bg.color = UiTheme.MAP_BG
	bg.color.a = 1.0
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(bg)
	_map = UiWidgets.plate()
	_map.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var word := UiWidgets.label("Map", 48, &"Heading")
	word.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	word.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_map.add_child(word)
	_root.add_child(_map)
	_controls = TouchControls.new()
	_root.add_child(_controls)
	_controls.resized.disconnect(_controls.fit)   # the editor fits, so its unsaved places survive
	_gauge = SpeedGauge.new()
	_gauge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_gauge)
	_gauge.set_speed(128.0)
	_gauge.set_drive(0.8, 2, 0, 0.6)
	_gauge.set_car_state(0.8, 90)
	_marks = Control.new()
	_marks.set_anchors_preset(Control.PRESET_FULL_RECT)
	_marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marks.draw.connect(_draw_marks)
	_root.add_child(_marks)
	_root.gui_input.connect(_on_input)
	_make_bar()
	_root.theme = UiTheme.get_theme()
	UiTheme.finalize(_root)
	var l := _controls.layout
	l.type = _type
	l.nitro_shown = true
	l.lights_shown = true
	l.tools_shown = true
	_controls.set_boost(true, 3, 3, false, false)
	_controls.set_tools([3, 2, 1], 0.0, -1)
	var saved: Variant = (Prefs.get_s("layouts") as Dictionary).get(_type, {})
	l.custom = (saved as Dictionary).duplicate(true) if saved is Dictionary else {}
	_root.resized.connect(_fit, CONNECT_DEFERRED)   # after the preview has taken the new size
	_fit()


func _make_bar() -> void:
	_bar = UiWidgets.panel()
	_bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_bar.offset_top = SafeArea.insets(get_viewport()).y + 16.0
	_root.add_child(_bar)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 16)
	_bar.add_child(col)
	_which = UiWidgets.label("Drag a control to move it", 32, &"Bold")
	_which.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_which)
	var sliders := HBoxContainer.new()
	sliders.add_theme_constant_override("separation", 24)
	col.add_child(sliders)
	_size = _slider(sliders, "Size", 70.0, 140.0, set_item_size)
	_clear = _slider(sliders, "Visibility", 30.0, 100.0, set_item_visibility)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	col.add_child(row)
	_button(row, "Reset", reset)
	_button(row, "Mirror", mirror)
	if not from_pause:
		_button(row, "Test drive", func() -> void:
			if save():
				test_drive.emit())
	_save = _button(row, "Save", func() -> void:
		if save():
			closed.emit())
	_save.name = "Save"
	_button(row, "Close", func() -> void: closed.emit())


func _slider(row: HBoxContainer, text: String, lo: float, hi: float, cb: Callable) -> HSlider:
	row.add_child(UiWidgets.label(text, 28, &"Muted"))
	var s := HSlider.new()
	s.name = text
	s.min_value = lo
	s.max_value = hi
	s.step = 5.0
	s.value = 100.0
	s.editable = false
	s.focus_mode = Control.FOCUS_NONE
	s.custom_minimum_size = Vector2(320, 88)
	for icon_name in ["grabber", "grabber_highlight", "grabber_disabled"]:
		s.add_theme_icon_override(icon_name, UiTheme.knob(64))
	s.value_changed.connect(func(x: float) -> void: cb.call(x / 100.0))
	row.add_child(s)
	return s


func _button(row: HBoxContainer, text: String, cb: Callable) -> Button:
	var b := UiWidgets.button(text, "secondary", UiTheme.BTN_SECONDARY, 32)
	b.name = text.replace(" ", "")
	b.pressed.connect(cb)
	row.add_child(b)
	return b


func _fit() -> void:
	_gauge.visible = _root.size.x > 0.0
	if _root.size.x <= 0.0:
		return
	var l := _controls.layout
	if _fitted and l.problems().is_empty():
		l.custom = l.encode()   # keep what is not saved yet
	_controls.fit(_left_handed)
	_fitted = true
	_refresh()


## Puts the preview where the layout says, and frames what is wrong.
func _refresh() -> void:
	var l := _controls.layout
	var box: Rect2 = l.defaults.get("gauge", l.gauge)
	var k := l.gauge.size.x / maxf(box.size.x, 1.0)
	_gauge.position = l.gauge.position
	_gauge.size = box.size
	_gauge.scale = Vector2(k, k)
	_gauge.modulate.a = float(l.visibility.get("gauge", 1.0))
	_map.position = l.map.position
	_map.size = l.map.size
	_map.modulate.a = float(l.visibility.get("map", 1.0))
	_controls.queue_redraw()
	_marks.queue_redraw()
	_save.disabled = not l.problems().is_empty()


func _draw_marks() -> void:
	var l := _controls.layout
	_marks.draw_rect(l.safe, UiTheme.faded(UiTheme.BOOST, 0.3), false, 2.0)
	for item in l.problems():
		_marks.draw_rect(l.rect_of(item), UiTheme.RED, false, 6.0)
	if selected != "":
		_marks.draw_rect(l.rect_of(selected).grow(8.0), UiTheme.WHITE, false, 5.0)


## The item under p; the smallest one when two lie over each other, so a covered button can still be picked up.
func item_at(p: Vector2) -> String:
	var l := _controls.layout
	var best := ""
	var area := INF
	for item in l.present():
		var r := l.rect_of(item)
		if r.grow(GRAB_PX).has_point(p) and r.get_area() < area:
			best = item
			area = r.get_area()
	return best


func select(item: String) -> void:
	selected = item
	var l := _controls.layout
	var on := item != ""
	_which.text = str(NAMES.get(item, "Drag a control to move it"))
	_size.editable = on
	_clear.editable = on
	if on:
		_size.set_value_no_signal(100.0 * l.rect_of(item).size.x / maxf((l.defaults[item] as Rect2).size.x, 1.0))
		_clear.set_value_no_signal(100.0 * float(l.visibility.get(item, 1.0)))
	_marks.queue_redraw()


## Moves an item's top left corner to `at`; its middle never leaves the screen, so it can always be fetched back.
func move_item(item: String, at: Vector2) -> void:
	var l := _controls.layout
	var r := l.rect_of(item)
	var half := r.size * 0.5
	at = at.clamp(-half, _root.size - half)
	l.set_rect(item, Rect2(at, r.size))
	_refresh()


func set_item_size(share: float) -> void:
	if selected == "":
		return
	var l := _controls.layout
	var size: Vector2 = (l.defaults[selected] as Rect2).size * clampf(share, 0.7, 1.4)
	l.set_rect(selected, Rect2(l.rect_of(selected).get_center() - size * 0.5, size))
	_refresh()


func set_item_visibility(share: float) -> void:
	if selected == "":
		return
	_controls.layout.visibility[selected] = clampf(share, 0.3, 1.0)
	_refresh()


func reset() -> void:
	_controls.layout.custom = {}
	_controls.fit(_left_handed)
	select(selected)
	_refresh()


func mirror() -> void:
	_controls.layout.mirror_all()
	_refresh()


## False (nothing saved) while something overlaps or leaves the safe area. A layout equal to the standard one is not kept.
func save() -> bool:
	var l := _controls.layout
	if not l.problems().is_empty():
		return false
	var all: Dictionary = (Prefs.get_s("layouts") as Dictionary).duplicate(true)
	var changed := false
	for item in l.present():
		var r := l.rect_of(item)
		var d: Rect2 = l.defaults[item]
		changed = changed or not r.position.is_equal_approx(d.position) or not r.size.is_equal_approx(d.size) or float(l.visibility.get(item, 1.0)) < 1.0
	if changed:
		all[_type] = l.encode()
	else:
		all.erase(_type)
	Prefs.set_s("layouts", all)
	return true


func _on_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_dragging = false
		if event.pressed:
			select(item_at(event.position))
			if selected != "":
				_dragging = true
				_drag_from = event.position
				_drag_rect = _controls.layout.rect_of(selected)
	elif event is InputEventMouseMotion and _dragging:
		move_item(selected, _drag_rect.position + event.position - _drag_from)
