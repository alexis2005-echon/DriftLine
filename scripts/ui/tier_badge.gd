class_name TierBadge
extends Control
## The hexagonal tier badge (F D C B A S): tier colour fill, dark Lilita One letter. The letter always comes with the colour.
## Size 88 px by default (64 on cards, 56 inline). Display only.

var tier := "F"


func _init(t: String = "F", px: int = 88) -> void:
	tier = t
	custom_minimum_size = Vector2(px, px)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## The six corners of the badge in a w x h box (12% / 88% on the top and bottom edges, points left and right). Pure.
static func hexagon(w: float, h: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(w * 0.12, 0), Vector2(w * 0.88, 0), Vector2(w, h * 0.5), Vector2(w * 0.88, h), Vector2(w * 0.12, h), Vector2(0, h * 0.5)])


func _draw() -> void:
	draw_colored_polygon(hexagon(size.x, size.y), UiTheme.tier_fill(tier))
	var f := UiTheme.head_font()
	var fsz := int(size.y * 0.55)
	var w := f.get_string_size(tier, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x
	draw_string(f, Vector2((size.x - w) * 0.5, size.y * 0.5 + fsz * 0.34), tier, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, UiTheme.INK)
