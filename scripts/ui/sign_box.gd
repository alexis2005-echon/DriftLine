class_name SignBox
extends StyleBox
## The Expressway road sign: a filled rounded plate with a ring drawn a few px inside its edge (the next action's ink ring,
## a sign's white one). The two layers are built once, so drawing allocates nothing.

var _plate := StyleBoxFlat.new()
var _ring := StyleBoxFlat.new()
var _inset := 5


func setup(fill: Color, ring: Color, ring_w: int, inset: int, radius: int, margin_h: int, margin_v: int = 8) -> SignBox:
	_plate.bg_color = fill
	_plate.set_corner_radius_all(radius)
	_ring.draw_center = false
	_ring.border_color = ring
	_ring.set_border_width_all(ring_w)
	_ring.set_corner_radius_all(maxi(radius - inset, 0))
	_inset = inset
	content_margin_left = margin_h
	content_margin_right = margin_h
	content_margin_top = margin_v
	content_margin_bottom = margin_v
	return self


func fill_color() -> Color:
	return _plate.bg_color


func ring_color() -> Color:
	return _ring.border_color


func _draw(to_canvas_item: RID, rect: Rect2) -> void:
	_plate.draw(to_canvas_item, rect)
	_ring.draw(to_canvas_item, rect.grow(-_inset))
