class_name HudMesh
extends RefCounted
## Collects antialiased lines and rectangles of one HUD control into a single triangle array: one draw call, where
## every draw_polyline() and draw_arc() would be one or more. The soft edge is a 1 px fade, like the engine's.

const FEATHER := 1.0

var _v := PackedVector2Array()
var _c := PackedColorArray()
var _i := PackedInt32Array()


func line(pts: PackedVector2Array, color: Color, width: float) -> void:
	var n := pts.size()
	if n < 2:
		return
	var base := _v.size()
	var half := maxf(width * 0.5 - FEATHER * 0.5, 0.0)
	var edge := Color(color.r, color.g, color.b, 0.0)
	for k in n:
		var before := pts[maxi(k - 1, 0)]
		var after := pts[mini(k + 1, n - 1)]
		var a := (pts[k] - before).normalized()
		var b := (after - pts[k]).normalized()
		var dir := (a + b).normalized()
		if dir == Vector2.ZERO:
			dir = a if a != Vector2.ZERO else b
		var side := dir.orthogonal()
		var ref := (b if a == Vector2.ZERO else a).orthogonal()
		var miter := 1.0 / maxf(absf(side.dot(ref)), 0.5)
		for off: float in [half + FEATHER, half, -half, -half - FEATHER]:
			_v.append(pts[k] + side * off * miter)
		_c.append_array(PackedColorArray([edge, color, color, edge]))
	for k in n - 1:
		for s in 3:
			var p := base + k * 4 + s
			_i.append_array(PackedInt32Array([p, p + 1, p + 4, p + 1, p + 5, p + 4]))


func arc(centre: Vector2, radius: float, from: float, to: float, points: int, color: Color, width: float) -> void:
	var pts := PackedVector2Array()
	for k in points:
		pts.append(centre + Vector2.from_angle(lerpf(from, to, float(k) / (points - 1))) * radius)
	line(pts, color, width)


func rect(r: Rect2, color: Color) -> void:
	var base := _v.size()
	_v.append_array(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]))
	_c.append_array(PackedColorArray([color, color, color, color]))
	_i.append_array(PackedInt32Array([base, base + 1, base + 2, base, base + 2, base + 3]))


## Draws everything collected, then empties. Call from the control's _draw().
func flush(on: CanvasItem) -> void:
	if not _i.is_empty():
		RenderingServer.canvas_item_add_triangle_array(on.get_canvas_item(), _i, _v, _c)
	_v.clear()
	_c.clear()
	_i.clear()
