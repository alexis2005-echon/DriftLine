class_name TipToast
extends CanvasLayer
## ONB-01: a tip over the picture on the left half of a menu (car or map), clear of every button, gone by itself.
## Touches go through it.

const SHOW_S := 6.0


func _init(text: String) -> void:
	layer = 70
	var margin := MarginContainer.new()
	margin.name = "Tip"
	margin.anchor_right = 0.44
	margin.anchor_top = 0.45
	margin.anchor_bottom = 0.45
	margin.grow_vertical = Control.GROW_DIRECTION_BOTH
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(margin)
	var pc := UiWidgets.panel(UiTheme.CYAN_TEXT, true)
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(pc)
	var line := UiWidgets.label(text, 32, &"Bold")
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pc.add_child(line)
	margin.theme = UiTheme.get_theme()
	UiTheme.finalize(margin)


func _ready() -> void:
	var box := get_node("Tip") as MarginContainer
	box.add_theme_constant_override("margin_left", 24 + int(SafeArea.insets(get_viewport()).x))
	var tw := create_tween()
	tw.tween_interval(SHOW_S)
	tw.tween_property(box, "modulate:a", 0.0, 0.3)
	tw.tween_callback(queue_free)
