class_name UiCoin
extends Control
## The currency coin of the price pills and wallet pills: an orange "D" disc for Drift Dollars, a gold "G" disc for Gold.
## Display only.

var gold := false


func _init(is_gold: bool = false) -> void:
	gold = is_gold
	custom_minimum_size = Vector2(48, 48)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var c := size * 0.5
	var r := minf(size.x, size.y) * 0.5
	draw_circle(c, r, UiTheme.INK)   # the ring: an orange coin on an orange button would vanish
	draw_circle(c, r - maxf(r * 0.14, 3.0), UiTheme.YELLOW if gold else UiTheme.YELLOW)
	var f := UiTheme.head_font()
	var fsz := int(r * 1.0)
	var letter := "G" if gold else "D"
	var w := f.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x
	draw_string(f, Vector2(c.x - w * 0.5, c.y + fsz * 0.34), letter, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, UiTheme.INK)
