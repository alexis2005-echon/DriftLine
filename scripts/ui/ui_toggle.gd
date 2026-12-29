class_name UiToggle
extends Button
## UI-08 toggle: a 176 x 104 slot with ON / OFF text and a grip on the matching side, so the state never relies on colour
## alone. Green when on. Emits the usual `toggled(on)` signal.

const W := 176.0
const H := 104.0

var _on_box := UiTheme.sign_box(UiTheme.ok_fill(), UiTheme.ok_fill(), 0, 0, 18)
var _off_box := UiTheme.sign_box(UiTheme.SLOT, UiTheme.LINE, 3, 0, 18)
var _grip_on := UiTheme.sign_box(UiTheme.WHITE, UiTheme.WHITE, 0, 0, 11)
var _grip_off := UiTheme.sign_box(UiTheme.MUTED, UiTheme.MUTED, 0, 0, 11)


func _init() -> void:
	toggle_mode = true
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size = Vector2(W, H)
	for st in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		add_theme_stylebox_override(st, StyleBoxEmpty.new())


func _draw() -> void:
	var h := minf(size.y, H)   # the tap target can be taller than the slot (48 dp on a phone); the slot keeps its shape
	var r := Rect2(0.0, (size.y - h) * 0.5, size.x, h)
	var on := button_pressed
	draw_style_box(_on_box if on else _off_box, r)
	var grip := Vector2(76.0, h - 20.0)
	draw_style_box(_grip_on if on else _grip_off, Rect2(Vector2(size.x - grip.x - 10.0 if on else 10.0, r.position.y + 10.0), grip))
	var f := UiTheme.head_font()
	var txt := "ON" if on else "OFF"
	var fsz := UiTheme.fs(30)
	var w := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x
	var room := size.x - grip.x - 20.0
	var tx := (10.0 if on else grip.x + 10.0) + (room - w) * 0.5
	draw_string(f, Vector2(tx, size.y * 0.5 + fsz * 0.36), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, UiTheme.WHITE if on else UiTheme.MUTED)


func _toggled(_on: bool) -> void:
	queue_redraw()
