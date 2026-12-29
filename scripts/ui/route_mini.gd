class_name RouteMini
extends Control
## A small route thumbnail (112 px): the route line on an INK square, with the start marker (green) and, for a sprint, the
## finish marker. Points are the route's control points (any scale); they are fitted into the square. Display only.

var points: Array = []     # [[x, y], ...]
var closed := true
var highlight := false     # the selected route draws in orange, others in muted grey
var line_color: Variant = null   # a Color draws the line alone, with no INK square (UI-13 Race button)


func _init() -> void:
	custom_minimum_size = Vector2(112, 112)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Points fitted into a size x size box with a margin. Pure; returns PackedVector2Array.
static func fit(pts: Array, box: float, margin: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	if pts.is_empty():
		return out
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for p in pts:
		lo.x = minf(lo.x, float(p[0]))
		lo.y = minf(lo.y, float(p[1]))
		hi.x = maxf(hi.x, float(p[0]))
		hi.y = maxf(hi.y, float(p[1]))
	var span := maxf(maxf(hi.x - lo.x, hi.y - lo.y), 0.001)
	var k := (box - margin * 2.0) / span
	var off := (Vector2(box, box) - (hi - lo) * k) * 0.5
	for p in pts:
		out.append(Vector2(float(p[0]) - lo.x, float(p[1]) - lo.y) * k + off)
	return out


func _draw() -> void:
	var bg := StyleBoxFlat.new()
	bg.bg_color = UiTheme.INK
	bg.set_corner_radius_all(12)
	if not line_color is Color:
		draw_style_box(bg, Rect2(Vector2.ZERO, size))
	var pts := fit(points, minf(size.x, size.y), 14.0)
	if pts.size() < 2:
		return
	var col := UiTheme.YELLOW if highlight else UiTheme.MUTED
	if line_color is Color:
		col = line_color
	var line := pts.duplicate()
	if closed:
		line.append(pts[0])
	draw_polyline(line, col, 7.0, true)
	draw_circle(pts[0], 8.0, UiTheme.ROUTE_START)
	if not closed:
		draw_circle(pts[pts.size() - 1], 8.0, UiTheme.ROUTE_END)
