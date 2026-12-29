class_name ControlPicker
extends CanvasLayer
## Controls and Parts page 2: the tutorial asks once how the player wants to steer: three cards with a drawing of the
## phone, then Start the lesson. Signal picked(type). Tilt is offered only on a phone with a motion sensor. The choice
## can be changed in Settings > Driving.

signal picked(type: String)

const TEXT := {"tap": ["Arrows", "Left arrow under the left thumb, right arrow under the right."],
	"wheel": ["Wheel", "Turn it with your left thumb."], "tilt": ["Tilt", "Turn the phone like a wheel."]}

var choice := "tap"
var _cards := {}   # type -> [Button, "Picked" tag]


func _ready() -> void:
	layer = 30
	var bg := ColorRect.new()
	bg.color = UiTheme.ASPHALT
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var inset := SafeArea.insets(get_viewport())
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 44 + int(inset.x))
	margin.add_theme_constant_override("margin_right", 44 + int(inset.z))
	margin.add_theme_constant_override("margin_top", 56 + int(inset.y))
	margin.add_theme_constant_override("margin_bottom", 36 + int(inset.w))
	add_child(margin)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 22)
	margin.add_child(col)
	var t := UiWidgets.label("How do you want to steer?", 56, &"Heading")
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(t)
	var row := HBoxContainer.new()
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 18)
	col.add_child(row)
	for type: String in TEXT:
		if type == "tilt" and not Steering.tilt_available():
			continue
		row.add_child(_card(type))
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 18)
	col.add_child(foot)
	var sub := UiWidgets.label("You can change this in Settings.", 34, &"Muted")
	sub.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sub.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	foot.add_child(sub)
	var go := UiWidgets.button("Start the lesson", "primary", UiTheme.BTN_PRIMARY, 52, "next")
	go.name = "Start"
	go.custom_minimum_size.x = 620
	go.pressed.connect(func() -> void: picked.emit(choice))
	foot.add_child(go)
	margin.theme = UiTheme.get_theme()
	UiTheme.finalize(margin)
	var saved := str(Prefs.get_s("control_type"))
	pick(saved if _cards.has(saved) else "tap")


func pick(type: String) -> void:
	choice = type
	for id: String in _cards:
		(_cards[id][0] as Button).theme_type_variation = &"SelButton" if id == type else &"TileButton"
		(_cards[id][1] as Control).visible = id == type
		for l: Label in (_cards[id][0] as Button).find_children("*", "Label", true, false):
			if l.name != "Tag":
				if id == type:
					l.add_theme_color_override("font_color", UiTheme.INK)
				else:
					l.remove_theme_color_override("font_color")


func _card(type: String) -> Button:
	var b := Button.new()
	b.name = "Pick_" + type
	b.tooltip_text = TEXT[type][0]
	b.focus_mode = Control.FOCUS_NONE
	b.theme_type_variation = &"TileButton"
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(pick.bind(type))
	var pad := MarginContainer.new()
	pad.set_anchors_preset(Control.PRESET_FULL_RECT)
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "right", "top", "bottom"]:
		pad.add_theme_constant_override("margin_" + side, 36)
	b.add_child(pad)
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 22)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_child(col)
	var phone := Phone.new()
	phone.type = type
	phone.custom_minimum_size = Vector2(0, 260)
	col.add_child(phone)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 18)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(head)
	head.add_child(UiWidgets.label(TEXT[type][0], 56, &"Heading"))
	var tag := UiWidgets.chip("Picked", UiTheme.INK, UiTheme.YELLOW, 30, "check")
	tag.name = "Picked"
	tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(tag)
	var line := UiWidgets.label(TEXT[type][1], 34, &"Bold")
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.custom_minimum_size.y = 124
	col.add_child(line)
	_cards[type] = [b, tag]
	return b


## A phone held sideways with the steering on it. Drawn in a 200 x 96 box.
class Phone:
	extends Control

	var type := "tap"

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var k := minf(size.x / 210.0, size.y / 110.0)
		draw_set_transform(size * 0.5, deg_to_rad(-8.0) if type == "tilt" else 0.0, Vector2(k, k))
		var body := StyleBoxFlat.new()
		body.bg_color = UiTheme.INK
		body.border_color = UiTheme.WHITE
		body.set_border_width_all(3)
		body.set_corner_radius_all(12)
		draw_style_box(body, Rect2(-96, -44, 192, 88))
		match type:
			"tap":
				for s: float in [-1.0, 1.0]:
					draw_polyline(PackedVector2Array([Vector2(47, 5), Vector2(69, 14), Vector2(47, 23)]) if s > 0 else
						PackedVector2Array([Vector2(-47, 5), Vector2(-69, 14), Vector2(-47, 23)]), UiTheme.YELLOW, 6.0, true)
					draw_line(Vector2(34 * s, 14), Vector2(69 * s, 14), UiTheme.YELLOW, 6.0, true)
			"wheel":
				var c := Vector2(-58, 8)
				draw_arc(c, 24, 0, TAU, 32, UiTheme.YELLOW, 7.0, true)
				draw_line(c + Vector2(-22, 0), c + Vector2(22, 0), UiTheme.YELLOW, 6.0, true)
				draw_line(c, c + Vector2(0, 22), UiTheme.YELLOW, 6.0, true)
			_:
				draw_arc(Vector2(0, 16), 40, deg_to_rad(221), deg_to_rad(319), 24, UiTheme.YELLOW, 6.0, true)
				draw_polyline(PackedVector2Array([Vector2(27, -25), Vector2(30, -12), Vector2(17, -11)]), UiTheme.YELLOW, 6.0, true)
