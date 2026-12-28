class_name UiToggle
extends Button
## UI-08 toggle: a 200 x 104 pill with ON / OFF text and a knob on the matching side, so the state never relies on colour
## alone. Green when on. Emits the usual `toggled(on)` signal.

const W := 200.0
const H := 104.0


func _init() -> void:
	toggle_mode = true
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size = Vector2(W, H)
	for st in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		add_theme_stylebox_override(st, StyleBoxEmpty.new())


func _draw() -> void:
	var h := minf(size.y, H)   # the tap target can be taller than the pill (48 dp on a phone); the pill keeps its shape
	var r := Rect2(0.0, (size.y - h) * 0.5, size.x, h)
	var on := button_pressed
	var track := StyleBoxFlat.new()
	track.bg_color = UiTheme.GREEN_DEEP if on else UiTheme.INK
	track.border_color = UiTheme.GREEN_DEEP if on else UiTheme.LINE
	track.set_border_width_all(3)
	track.set_corner_radius_all(int(h * 0.5))
	draw_style_box(track, r)
	var knob_r := h * 0.5 - 13.0
	var cx := size.x - h * 0.5 if on else h * 0.5
	draw_circle(Vector2(cx, size.y * 0.5), knob_r, Color.WHITE if on else UiTheme.MUTED)
	var f := UiTheme.bold_font()
	var txt := "ON" if on else "OFF"
	var fsz := UiTheme.fs(28)
	var w := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x
	var tx := 24.0 if on else size.x - w - 24.0
	draw_string(f, Vector2(tx, size.y * 0.5 + fsz * 0.36), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, Color.WHITE if on else UiTheme.MUTED)


func _toggled(_on: bool) -> void:
	queue_redraw()
