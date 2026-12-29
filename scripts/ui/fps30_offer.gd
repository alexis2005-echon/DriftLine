class_name Fps30Offer
extends CanvasLayer
## REWORK Part 2: asked after a race that could not hold 60 fps with every step-down applied. Never switches by itself.


func _ready() -> void:
	layer = 30
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.theme = UiTheme.get_theme()
	add_child(center)
	var panel := UiWidgets.panel()
	panel.theme_type_variation = &"DialogPanel"
	panel.custom_minimum_size.x = 1100.0
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 24)
	panel.add_child(box)
	for part: Array in [["Use a steady 30 fps?", 56, &"Heading"], ["This phone cannot hold 60 fps here. You can change it later in Settings.", 34, &""]]:
		var l := UiWidgets.label(part[0], part[1], part[2])
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(l)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	box.add_child(row)
	_button(row, "Keep 60", "secondary", Callable())
	_button(row, "Use 30 fps", "primary", func() -> void: Prefs.set_s("fps_cap", 30))
	UiTheme.finalize(center)


func _button(row: Control, text: String, kind: String, action: Callable) -> void:
	var b := UiWidgets.button(text, kind, UiTheme.BTN_PRIMARY, 40)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(func() -> void:
		if action.is_valid():
			action.call()
		queue_free())
	row.add_child(b)
