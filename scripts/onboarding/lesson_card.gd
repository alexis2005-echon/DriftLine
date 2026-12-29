class_name LessonCard
extends CanvasLayer
## A lesson's card over the paused race: its title, its words and GOT IT.

signal closed

var _title: String
var _text: String


func _init(title: String, text: String) -> void:
	_title = title
	_text = text
	layer = 35   # over the HUD and its buttons, under the pause menu
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.theme = UiTheme.get_theme()
	add_child(root)
	var dim := ColorRect.new()
	dim.color = Color(UiTheme.INK, 0.55)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	var centre := CenterContainer.new()
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(centre)
	var panel := UiWidgets.panel(null, true)
	panel.custom_minimum_size = Vector2(1100, 0)
	centre.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 28)
	panel.add_child(col)
	col.add_child(UiWidgets.label(_title, 48, &"Bold"))
	var words := UiWidgets.label(_text, 38)
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(words)
	var ok := UiWidgets.button("GOT IT", "primary", UiTheme.BTN_PRIMARY)
	ok.name = "GotIt"
	ok.pressed.connect(got_it)
	col.add_child(ok)


func got_it() -> void:
	closed.emit()
	queue_free()
