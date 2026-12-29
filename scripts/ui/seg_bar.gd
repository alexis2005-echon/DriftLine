class_name SegBar
extends Control
## A rounded progress bar cut into equal parts (laps), or one part (sprint distance, bust, escape). Display only.

var parts := 1
var value := 0.0          # 0..1 over the whole bar
var color := UiTheme.YELLOW
var done_color := UiTheme.WHITE   # parts that are complete


func _init(height: int = 20) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(0, height)


func set_progress(p_value: float, p_parts: int = 1) -> void:
	p_value = clampf(p_value, 0.0, 1.0)
	if p_parts == parts and absf(p_value - value) < 0.002:
		return
	parts = maxi(p_parts, 1)
	value = p_value
	queue_redraw()


func _draw() -> void:
	const GAP := 8.0
	var w := (size.x - GAP * (parts - 1)) / parts
	var sb := StyleBoxFlat.new()
	sb.set_corner_radius_all(int(size.y * 0.5))
	for i in parts:
		var r := Rect2(i * (w + GAP), 0.0, w, size.y)
		var fill := clampf(value * parts - i, 0.0, 1.0)
		sb.bg_color = UiTheme.HUD_TRACK
		draw_style_box(sb, r)
		if fill > 0.0:
			sb.bg_color = done_color if fill >= 1.0 and parts > 1 else color
			draw_style_box(sb, Rect2(r.position, Vector2(maxf(w * fill, size.y), size.y)))
