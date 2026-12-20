class_name MapThumb
extends Control
## Minimap thumbnail from the map pack image (MAP-02). Optionally highlights a route. Used by Event Select;
## the race HUD mini-map shares the same image (see MiniMap).

var _tex: Texture2D
var _route: PackedVector2Array = PackedVector2Array()   # in minimap image pixels
var _img_size := Vector2.ONE


func show_map(def: Dictionary, route_points_px: Array = [], closed: bool = false) -> void:
	_tex = MapPack.minimap_texture(def)
	_img_size = _tex.get_size()
	var k := float(def.get("minimap_scale", 0.5))
	_route = PackedVector2Array()
	for p in route_points_px:
		_route.append(Vector2(float(p[0]), float(p[1])) * k)
	if closed and _route.size() > 0:
		_route.append(_route[0])
	custom_minimum_size = Vector2(150, 300)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	queue_redraw()


func _draw() -> void:
	if _tex == null:
		return
	var k := minf(size.x / _img_size.x, size.y / _img_size.y)
	var off := (size - _img_size * k) * 0.5
	draw_texture_rect(_tex, Rect2(off, _img_size * k), false)
	draw_rect(Rect2(off, _img_size * k), UiTheme.CYAN.darkened(0.4), false, 2.0)
	if _route.size() > 1:
		var pts := PackedVector2Array()
		for p in _route:
			pts.append(off + p * k)
		draw_polyline(pts, Color(1.0, 0.2, 0.55), 4.0, true)
		draw_circle(pts[0], 6.0, Color(0.25, 0.95, 0.4))
		draw_circle(pts[pts.size() - 1], 6.0, Color(1.0, 0.4, 0.75))
