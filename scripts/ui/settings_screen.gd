class_name SettingsScreen
extends CanvasLayer
## Settings & accessibility (SYS-02). Filled in by Part B.

signal back


func _ready() -> void:
	layer = 20
	var bg := ColorRect.new()
	bg.color = UiTheme.BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(margin)
	var b := Button.new()
	b.text = "BACK"
	b.pressed.connect(func() -> void: back.emit())
	margin.add_child(b)
	margin.theme = UiTheme.get_theme()
