class_name ControlPicker
extends CanvasLayer
## Controls and Parts page 2: the tutorial asks once how the player wants to steer. Signal picked(type). Tilt is offered
## only on a phone with a motion sensor. The choice can be changed in Settings > Driving.

signal picked(type: String)

const TEXT := {"tap": ["Arrows", "Two buttons under the left thumb"], "wheel": ["Wheel", "Turn it with the left thumb"],
	"tilt": ["Tilt", "Turn the phone like a wheel"]}


func _ready() -> void:
	layer = 30
	var bg := ColorRect.new()
	bg.color = UiTheme.INK
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var mid := CenterContainer.new()
	mid.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(mid)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 40)
	mid.add_child(col)
	var t := UiWidgets.label("How do you want to steer?", 64, &"Heading")
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(t)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 32)
	col.add_child(row)
	for type: String in TEXT:
		if type == "tilt" and not Steering.tilt_available():
			continue
		var b := UiWidgets.button("%s\n%s" % TEXT[type], "secondary", 200, 32)
		b.name = "Pick_" + type
		b.custom_minimum_size.x = 560
		b.pressed.connect(func() -> void: picked.emit(type))
		row.add_child(b)
	var sub := UiWidgets.label("You can change this in Settings", 32, &"Muted")
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(sub)
	mid.theme = UiTheme.get_theme()
	UiTheme.finalize(mid)
