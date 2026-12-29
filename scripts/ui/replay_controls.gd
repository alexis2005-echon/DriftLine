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
var _length: Label
var _car: Label
var _play: Button
var _speed: Button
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
	var title := UiWidgets.chip("Replay", UiTheme.INK, UiTheme.WHITE, 34, "play")
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(title)
	var push := Control.new()
	push.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	push.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(push)
	var close := UiWidgets.button("Close", "secondary", UiTheme.BTN_SECONDARY, 36, "x")
	close.custom_minimum_size.x = 240.0
	close.pressed.connect(func() -> void: close_pressed.emit())
	top.add_child(close)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(spacer)

	_again = UiWidgets.button("Replay again", "primary", UiTheme.BTN_PRIMARY, 48, "redo")
	_again.visible = false
	_again.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_again.custom_minimum_size.x = 640.0
	_again.pressed.connect(func() -> void: again_pressed.emit())
	col.add_child(_again)

	var panel := UiWidgets.panel()
	col.add_child(panel)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 8)
	panel.add_child(body)
	var track := _row(body)
	_time = UiWidgets.label("", 34, &"Bold")
	_time.custom_minimum_size.x = 130.0
	track.add_child(_time)
	_slider = HSlider.new()
	_slider.step = 0.05
	_slider.focus_mode = Control.FOCUS_NONE
	_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_slider.custom_minimum_size = Vector2(0, UiTheme.BTN_SECONDARY)
	_slider.value_changed.connect(func(v: float) -> void: scrubbed.emit(v))
	track.add_child(_slider)
	_length = UiWidgets.label("", 34, &"Bold")
	_length.custom_minimum_size.x = 130.0
	_length.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	track.add_child(_length)

	var row := _row(body)
	_add(row, "-5 s", func() -> void: back_pressed.emit())
	_play = _add(row, "", func() -> void: play_pressed.emit(), "pause", "primary")
	_play.name = "PlayPause"
	_speed = _add(row, "", func() -> void:
		speed_index = (speed_index + 1) % speeds.size()
		_speed.text = _speed_text()
		speed_picked.emit(speed_index))
	_speed.name = "Speed"
	_speed.text = _speed_text()
	_gap(row)
	_add(row, "", func() -> void: car_pressed.emit(-1), "arrow_left").name = "PreviousCar"
	_car = UiWidgets.label("", 36, &"Heading")
	_car.custom_minimum_size.x = 260.0
	_car.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_car.clip_text = true
	row.add_child(_car)
	_add(row, "", func() -> void: car_pressed.emit(1), "arrow_right").name = "NextCar"
	_gap(row)
	_camera = _add(row, "TV", func() -> void: camera_pressed.emit(), "cam")
	_camera.custom_minimum_size.x = 260.0
	_add(row, "Photo", func() -> void: photo_pressed.emit(), "camera").name = "Photo"
	_root.theme = UiTheme.get_theme()


func _speed_text() -> String:
	return ("%sx" % str(speeds[speed_index])).replace(".0x", "x")


func _row(parent: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	parent.add_child(row)
	return row


func _gap(parent: Control) -> void:
	var c := Control.new()
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(c)


## A button of the bottom bar; with no text it is as wide as it is high.
func _add(parent: Control, text: String, cb: Callable, icon_name: String = "", kind: String = "secondary") -> Button:
	var b := UiWidgets.button(text, kind, UiTheme.BTN_SECONDARY, 36, icon_name)
	b.custom_minimum_size.x = UiTheme.BTN_SECONDARY * (1.2 if text == "" else 1.6)
	if text == "":
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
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
	_time.text = RaceHud.fmt_time(t)
	_length.text = RaceHud.fmt_time(_end)


func set_state(playing: bool, ended: bool) -> void:
	_play.icon = UiTheme.icon("pause" if playing else "play")
	_play.tooltip_text = "Pause" if playing else "Play"
	_again.visible = ended


func set_camera_name(text: String) -> void:
	_camera.text = text


func set_car_name(text: String) -> void:
	_car.text = text


func shown() -> bool:
	return _ui.visible


func _on_tap(ev: InputEvent) -> void:
	var mb := ev as InputEventMouseButton   # touches arrive here too (mouse emulation)
	if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
		_ui.visible = not _ui.visible
