class_name TierBadge
extends Control
## The tier shield (F D C B A S): tier colour fill, ink edge and ink letter. The letter always comes with the colour.
## Size 88 px by default (64 on cards, 56 inline). Display only.

var tier := "F"


func _init(t: String = "F", px: int = 88) -> void:
	tier = t
	custom_minimum_size = Vector2(px, px)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## The shield outline in a w x h box, closed (first point not repeated). Drawn in units 42 x 44. Pure.
static func shield(w: float, h: float) -> PackedVector2Array:
	var k := Vector2(w / 42.0, h / 44.0)
	var out := PackedVector2Array()
	var from := Vector2(4, 4)
	for c: Array in [[9, 6, 13, 5, 21, 2], [29, 5, 33, 6, 38, 4], [42, 13, 42, 16, 40, 24], [38, 33, 31, 38, 21, 42],
			[11, 38, 4, 33, 2, 24], [0, 16, 0, 13, 4, 4]]:
		var to := Vector2(c[4], c[5])
		for i in 5:
			out.append(from.bezier_interpolate(Vector2(c[0], c[1]), Vector2(c[2], c[3]), to, i / 5.0) * k)
		from = to
	return out


func _draw() -> void:
	var side := minf(size.x, size.y)
	var box := Vector2(side * 42.0 / 44.0, side)
	draw_set_transform((size - box) * 0.5)
	var pts := shield(box.x, box.y)
	draw_colored_polygon(pts, UiTheme.tier_fill(tier))
	pts.append(pts[0])
	draw_polyline(pts, UiTheme.INK, maxf(side * 0.055, 2.0), true)
	var f := UiTheme.head_font()
	var fsz := int(side * 0.52)
	var w := f.get_string_size(tier, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x
	draw_string(f, Vector2((box.x - w) * 0.5, box.y * 0.5 + fsz * 0.36), tier, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, UiTheme.INK)
