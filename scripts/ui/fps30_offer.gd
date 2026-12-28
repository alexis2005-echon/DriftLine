class_name Fps30Offer
extends CanvasLayer
## REWORK Part 2: asked after a race that could not hold 60 fps with every step-down applied. Never switches by itself.


func _ready() -> void:
	layer = 30
	var panel := PanelContainer.new()
	panel.theme = UiTheme.get_theme()
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 24)
	panel.add_child(box)
	var text := Label.new()
	text.text = "This phone cannot hold 60 fps here.\nUse a steady 30 fps? You can change it in Settings."
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(text)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 32)
	box.add_child(row)
	_button(row, "Use 30 fps", func() -> void: Prefs.set_s("fps_cap", 30))
	_button(row, "Keep 60", Callable())


func _button(row: Control, text: String, action: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(260, 100)
	b.pressed.connect(func() -> void:
		if action.is_valid():
			action.call()
		queue_free())
	row.add_child(b)
