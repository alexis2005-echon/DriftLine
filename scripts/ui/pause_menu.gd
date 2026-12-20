class_name PauseMenu
extends CanvasLayer
## Pause overlay (also opened by the Android back button during a race). Works while the tree is paused.

signal resume
signal retry
signal quit
signal dev_tools


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	layer = 40
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.75)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var inset := SafeArea.insets(get_viewport())
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 60 + int(inset.x))
	margin.add_theme_constant_override("margin_right", 60 + int(inset.z))
	margin.add_theme_constant_override("margin_top", 40 + int(inset.y))
	margin.add_theme_constant_override("margin_bottom", 40 + int(inset.w))
	add_child(margin)
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 22)
	margin.add_child(box)
	var t := Label.new()
	t.text = "PAUSED"
	t.theme_type_variation = &"Heading"
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_font_size_override("font_size", UiTheme.fs(90))
	box.add_child(t)
	box.add_child(_btn("RESUME", func() -> void: resume.emit(), true))
	box.add_child(_btn("RETRY", func() -> void: retry.emit(), false))
	box.add_child(_btn("DEV TOOLS (FPS, TUNE)", func() -> void: dev_tools.emit(), false))
	box.add_child(_btn("QUIT TO MENU", func() -> void: quit.emit(), false))
	margin.theme = UiTheme.get_theme()
	UiTheme.finalize(margin)


func _btn(text: String, cb: Callable, primary: bool) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 130)
	b.add_theme_font_size_override("font_size", UiTheme.fs(46))
	if primary:
		b.theme_type_variation = &"PrimaryButton"
	b.pressed.connect(cb)
	return b
