class_name ResultsScreen
extends CanvasLayer
## Placeholder results screen: title, text lines, RETRY and MENU.

signal retry
signal menu


func show_results(title: String, lines: Array[String], flash: bool = false) -> void:
	layer = 30
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.72)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 60
	box.offset_right = -60
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 26)
	add_child(box)

	var t := Label.new()
	t.text = title
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_font_size_override("font_size", UiTheme.fs(84))
	box.add_child(t)

	var body := Label.new()
	body.text = "\n".join(lines)
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_theme_font_size_override("font_size", UiTheme.fs(40))
	box.add_child(body)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(row)
	row.add_child(_button("RETRY", func() -> void: retry.emit()))
	row.add_child(_button("MENU", func() -> void: menu.emit()))
	UiTheme.setup(box)
	if flash and not UiTheme.reduced_motion:   # level-up screen flash
		var fl := ColorRect.new()
		fl.color = Color(1, 1, 1, 0.85)
		fl.set_anchors_preset(Control.PRESET_FULL_RECT)
		fl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(fl)
		var tw := fl.create_tween()
		tw.tween_property(fl, "color:a", 0.0, float(Config.feedback.vfx.levelup_flash_s))
		tw.tween_callback(fl.queue_free)


func _button(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(320, 130)
	b.add_theme_font_size_override("font_size", UiTheme.fs(52))
	b.pressed.connect(cb)
	return b
