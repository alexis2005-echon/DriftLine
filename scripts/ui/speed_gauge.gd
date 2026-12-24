class_name SpeedGauge
extends Control
## UI-02 speed readout: the number and KM/H between the two button groups. Display only.

var speed_kmh := 0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE


func set_speed(kmh: float) -> void:
	if int(kmh) != speed_kmh:
		speed_kmh = int(kmh)
		queue_redraw()


## Largest type size, up to the wanted one, at which three digits still fit between the buttons.
static func number_size(width: float) -> int:
	var want := UiTheme.fs(96)
	var needs := UiTheme.head_font().get_string_size("888", HORIZONTAL_ALIGNMENT_LEFT, -1, want).x + UiTheme.OUTLINE * 4
	return mini(want, int(want * width / maxf(needs, 1.0)))


func _draw() -> void:
	var head := UiTheme.head_font()
	var bold := UiTheme.bold_font()
	var fsz := number_size(size.x)
	var usz := UiTheme.fs(32)
	var num := str(speed_kmh)
	var base := size.y * 0.5 + fsz * 0.2
	var at := Vector2((size.x - head.get_string_size(num, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x) * 0.5, base)
	draw_string_outline(head, at, num, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, UiTheme.OUTLINE * 4, UiTheme.INK)
	draw_string(head, at, num, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, UiTheme.TEXT)
	var unit_at := Vector2((size.x - bold.get_string_size("KM/H", HORIZONTAL_ALIGNMENT_LEFT, -1, usz).x) * 0.5, base + usz * 1.3)
	draw_string_outline(bold, unit_at, "KM/H", HORIZONTAL_ALIGNMENT_LEFT, -1, usz, UiTheme.OUTLINE * 4, UiTheme.INK)
	draw_string(bold, unit_at, "KM/H", HORIZONTAL_ALIGNMENT_LEFT, -1, usz, UiTheme.TEXT)
