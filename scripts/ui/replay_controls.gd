class_name ReplayControls
extends CanvasLayer
## GDM-21: the replay's buttons. A tap on empty space hides or shows them all, so a screen recorder gets a clean picture.
## It only reports presses; ReplayPlayer does the work.

signal play_pressed
signal back_pressed
signal car_pressed(step: int)
signal camera_pressed
signal close_pressed
signal photo_pressed
signal again_pressed
signal speed_picked(index: int)
signal scrubbed(t: float)

var speeds: Array = [0.25, 0.5, 1.0, 2.0]
var speed_index := 2

var _root: Control
var _ui: Control           # everything a tap on empty space hides
var _slider: HSlider
var _time: Label
var _car: Label
var _play: Button
var _camera: Button
var _again: Button
var _end := 0.0


func _ready() -> void:
	layer = 31
	speeds = Config.feedback.get("replay", {}).get("speeds", speeds)
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.gui_input.connect(_on_tap)
	add_child(_root)
	var inset := SafeArea.insets(get_viewport())
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 24 + int(inset.x))
	margin.add_theme_constant_override("margin_right", 24 + int(inset.z))
	margin.add_theme_constant_override("margin_top", 24 + int(inset.y))
	margin.add_theme_constant_override("margin_bottom", 24 + int(inset.w))
	_root.add_child(margin)
	_ui = margin
	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", 16)
	margin.add_child(col)

	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(top)
	_car = UiWidgets.label("", 48, &"Heading")
	_car.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_car.add_theme_color_override("font_outline_color", UiTheme.INK)
	_car.add_theme_constant_override("outline_size", UiTheme.OUTLINE * 4)
	top.add_child(_car)
	var close := UiWidgets.button("CLOSE")
	close.custom_minimum_size.x = 240.0
	close.pressed.connect(func() -> void: close_pressed.emit())
	top.add_child(close)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(spacer)

	_again = UiWidgets.button("REPLAY AGAIN", "primary", UiTheme.BTN_PRIMARY, 48)
	_again.visible = false
	_again.pressed.connect(func() -> void: again_pressed.emit())
	col.add_child(_again)

	var panel := UiWidgets.panel()
	col.add_child(panel)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 16)
	panel.add_child(body)
	_time = UiWidgets.label("", 32, &"Bold")
	_time.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(_time)
	_slider = HSlider.new()
	_slider.step = 0.05
	_slider.focus_mode = Control.FOCUS_NONE
	_slider.custom_minimum_size = Vector2(0, UiTheme.BTN_SECONDARY)
	_slider.value_changed.connect(func(v: float) -> void: scrubbed.emit(v))
	body.add_child(_slider)
	var row := _row(body)
	_add(row, "-5 s", func() -> void: back_pressed.emit())
	_play = _add(row, "PAUSE", func() -> void: play_pressed.emit())
	_add(row, "< CAR", func() -> void: car_pressed.emit(-1))
	_add(row, "CAR >", func() -> void: car_pressed.emit(1))
	body.add_child(UiWidgets.segmented(speeds.map(func(s: Variant) -> String: return "%sx" % str(s)), speed_index, func(i: int) -> void:
		speed_index = i
		speed_picked.emit(i)))
	var low := _row(body)
	_camera = _add(low, "CAMERA: TV", func() -> void: camera_pressed.emit())
	_add(low, "PHOTO", func() -> void: photo_pressed.emit()).name = "Photo"
	_root.theme = UiTheme.get_theme()


func _row(parent: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	parent.add_child(row)
	return row


func _add(parent: Control, text: String, cb: Callable) -> Button:
	var b := UiWidgets.button(text)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(cb)
	parent.add_child(b)
	return b


func set_range(from: float, to: float) -> void:
	_end = to
	_slider.set_block_signals(true)
	_slider.min_value = from
	_slider.max_value = to
	_slider.set_block_signals(false)


func set_time(t: float) -> void:
	_slider.set_value_no_signal(t)
	_time.text = "%s / %s" % [RaceHud.fmt_time(t), RaceHud.fmt_time(_end)]


func set_state(playing: bool, ended: bool) -> void:
	_play.text = "PAUSE" if playing else "PLAY"
	_again.visible = ended


func set_camera_name(text: String) -> void:
	_camera.text = "CAMERA: %s" % text


func set_car_name(text: String) -> void:
	_car.text = text


func shown() -> bool:
	return _ui.visible


func _on_tap(ev: InputEvent) -> void:
	var mb := ev as InputEventMouseButton   # touches arrive here too (mouse emulation)
	if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
		_ui.visible = not _ui.visible
