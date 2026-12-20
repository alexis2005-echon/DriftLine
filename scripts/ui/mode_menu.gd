class_name ModeMenu
extends CanvasLayer
## Simple mode-select screen: Circuit, Sprint, Police Pursuit.

signal mode_chosen(mode_id: String)


func _ready() -> void:
	layer = 20
	var bg := ColorRect.new()
	bg.color = Color(0.09, 0.11, 0.16)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 80
	box.offset_right = -80
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 34)
	add_child(box)

	var title := Label.new()
	title.text = "DRIFTLINE"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 110)
	box.add_child(title)

	var sub := Label.new()
	sub.text = "Swipe to steer. Two-finger tap = boost."
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 32)
	box.add_child(sub)

	for id in ["circuit", "sprint", "pursuit"]:
		var b := Button.new()
		b.text = str(Config.modes.get(id, {}).get("title", id.to_upper()))
		b.custom_minimum_size = Vector2(0, 170)
		b.add_theme_font_size_override("font_size", 60)
		b.pressed.connect(func() -> void: mode_chosen.emit(id))
		box.add_child(b)
