class_name LevelRing
extends Control
## The XP ring of the hub: an arc over an INK track, the player level in the middle. Display only.

var level := 1
var fraction := 0.0
var arc_color: Color = UiTheme.CYAN
var font_px := 48


func _init() -> void:
	custom_minimum_size = Vector2(128, 128)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Arc end angle for a 0..1 fraction, starting at the top. Pure.
static func arc_end(f: float) -> float:
	return -PI * 0.5 + TAU * clampf(f, 0.0, 1.0)


func _draw() -> void:
	var c := size * 0.5
	var r := minf(size.x, size.y) * 0.5
	draw_circle(c, r, UiTheme.INK)
	if fraction > 0.001:
		draw_arc(c, r - 8.0, -PI * 0.5, arc_end(fraction), 48, arc_color, 16.0, true)
	draw_circle(c, r - 24.0, UiTheme.PANEL)
	var f := UiTheme.head_font()
	var fsz := UiTheme.fs(font_px)
	var txt := str(level)
	var w := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x
	draw_string(f, Vector2(c.x - w * 0.5, c.y + fsz * 0.34), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, UiTheme.TEXT)
