class_name LocationMap
extends Control
## UI-19: one location as a tall map (minimap image, area names, landmarks) with the selected event's route on top.
## Coordinates are map image pixels. A horizontal swipe emits swiped(+1 next, -1 previous) when `swipeable`.

signal swiped(step: int)

const MARGIN := 64.0       # free space around a framed route, enough for its markers
const SWIPE_PX := 120.0
const BADGE_R := 30.0

var swipeable := false

var _def: Dictionary = {}
var _tex: Texture2D
var _img := Vector2.ONE                        # map image size in map pixels
var _route := PackedVector2Array()
var _closed := false
var _press := Vector2.INF


func _init() -> void:
	clip_contents = true
	resized.connect(queue_redraw)


## Scale and offset for a map of `img` pixels in a `view` area. An empty box shows the whole map. Otherwise the map fills
## the width, scaled down when the box would not fit, and is scrolled to centre the box without leaving gaps.
static func frame(img: Vector2, view: Vector2, box: Rect2, margin: float) -> Dictionary:
	var k := minf(view.x / img.x, view.y / img.y)
	var at := img * 0.5
	if box.size != Vector2.ZERO:
		var room := (view - Vector2(margin, margin) * 2.0).max(Vector2.ONE)
		k = minf(view.x / img.x, minf(room.x / maxf(box.size.x, 1.0), room.y / maxf(box.size.y, 1.0)))
		at = box.get_center()
	var off := view * 0.5 - at * k
	for axis in 2:
		var span := img[axis] * k
		off[axis] = (view[axis] - span) * 0.5 if span <= view[axis] else clampf(off[axis], view[axis] - span, 0.0)
	return {"k": k, "off": off}


func show_map(def: Dictionary) -> void:
	_def = def
	_tex = MapPack.minimap_texture(def)
	_img = _tex.get_size() / float(def.get("minimap_scale", 0.5))
	show_route([], false)


## The lit route; an empty list shows the whole map at full brightness.
func show_route(points_px: Array, closed: bool) -> void:
	_route = PackedVector2Array()
	for p in points_px:
		_route.append(Vector2(float(p[0]), float(p[1])))
	_closed = closed
	queue_redraw()


func marker_texts() -> Array[String]:
	var out: Array[String] = []
	if not _route.is_empty():
		out.assign(["S"] if _closed else ["A", "B"])
	return out


func to_view(px: Vector2) -> Vector2:
	var f := _frame()
	return (f.off as Vector2) + px * float(f.k)


func _frame() -> Dictionary:
	var box := Rect2()
	if not _route.is_empty():
		box = Rect2(_route[0], Vector2.ZERO)
		for p in _route:
			box = box.expand(p)
	return frame(_img, size, box, MARGIN)


func _gui_input(event: InputEvent) -> void:
	if not swipeable or not event is InputEventMouseButton or (event as InputEventMouseButton).button_index != MOUSE_BUTTON_LEFT:
		return
	var e := event as InputEventMouseButton
	if e.pressed:
		_press = e.position
		return
	var d := e.position - _press
	_press = Vector2.INF
	if d.is_finite() and absf(d.x) >= SWIPE_PX and absf(d.x) > absf(d.y):
		swiped.emit(1 if d.x < 0.0 else -1)


func _draw() -> void:
	if _tex == null:
		return
	var f := _frame()
	var k: float = f.k
	var off: Vector2 = f.off
	var rect := Rect2(off, _img * k)
	if _route.is_empty():
		draw_texture_rect(_tex, rect, false)
	else:
		draw_texture_rect(_tex, rect, false, UiTheme.MAP_DIM)
		var line := PackedVector2Array()
		for p in _route:
			line.append(off + p * k)
		if _closed:
			line.append(line[0])
		draw_polyline(line, UiTheme.INK, 24.0, true)
		draw_polyline(line, UiTheme.ROUTE_LINE, 14.0, true)
	for a: Dictionary in _def.get("areas", []):
		_text(str(a.name), off + Vector2(float(a.px[0]), float(a.px[1])) * k, UiTheme.fs(32), UiTheme.TEXT)
	for l: Dictionary in _def.get("landmarks", []):
		var at := off + Vector2(float(l.px[0]), float(l.px[1])) * k
		draw_circle(at, 14.0, UiTheme.INK)
		draw_circle(at, 9.0, UiTheme.GOLD)
		_text(str(l.name), at + Vector2(0.0, 42.0), UiTheme.fs(22), UiTheme.GOLD)
	var marks := marker_texts()
	for i in marks.size():
		var at := off + _route[0 if i == 0 else _route.size() - 1] * k
		draw_circle(at, BADGE_R + 6.0, UiTheme.INK)
		draw_circle(at, BADGE_R, UiTheme.ROUTE_START if i == 0 else UiTheme.ROUTE_END)
		_text(marks[i], at + Vector2(0.0, 11.0), UiTheme.fs(32), UiTheme.INK, false)


## Text centred on `at` (its baseline), kept inside the view, with an INK outline so it reads on any part of the map.
func _text(text: String, at: Vector2, px: int, color: Color, outline: bool = true) -> void:
	var font := get_theme_default_font()
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var pos := Vector2(clampf(at.x - w * 0.5, 8.0, maxf(size.x - w - 8.0, 8.0)), at.y)
	if outline:
		draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 10, UiTheme.INK)
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)
