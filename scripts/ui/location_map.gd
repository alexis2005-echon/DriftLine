class_name LocationMap
extends Control
## UI-19: one location as a tall map (minimap image, area names, landmarks) with the selected event's route on top.
## Coordinates are map image pixels. While `swipeable`, the map follows a horizontal drag with its neighbours beside it,
## then snaps to the next map (swiped(+1 next, -1 previous)) or back.

signal swiped(step: int)

const MARGIN := 64.0       # free space around a framed route, enough for its markers
const SWIPE_PX := 120.0
const SNAP_S := 0.22
const BADGE_R := 30.0

var swipeable := false
var keep := PackedVector2Array()   # map pixels that stay in the framed view besides the route (the story's event pins)
var margin := MARGIN
var named := true          # area and landmark names; off on a small map
var turn_tall := false   # lay a tall map on its side (north to the left) to fill a wide view; names stay upright
var _turned := false
var drag_x := 0.0:   # how far the maps are pushed sideways
	set(v):
		drag_x = v
		queue_redraw()

var _def: Dictionary = {}
var _tex: Texture2D
var _img := Vector2.ONE                        # map image size in map pixels
var _route := PackedVector2Array()
var _closed := false
var _press := Vector2.INF
var _sides: Array[Dictionary] = []   # [previous, next] map definitions, drawn beside this one while dragging
var _textures := {}                    # map id -> Texture2D: minimap_texture() reads the file every time
var _snap: Tween


func _init() -> void:
	clip_contents = true
	resized.connect(queue_redraw)


## Scale and offset for a map of `img` pixels in a `view` area. An empty box shows the whole map. Otherwise the route
## fills the available view uniformly (within margin) and is scrolled to centre the box without leaving gaps.
static func frame(img: Vector2, view: Vector2, box: Rect2, margin: float) -> Dictionary:
	var k := minf(view.x / img.x, view.y / img.y)
	var at := img * 0.5
	if box.size != Vector2.ZERO:
		var m := minf(margin, minf(view.x, view.y) * 0.16)
		var room := (view - Vector2(m, m) * 2.0).max(Vector2.ONE)
		k = minf(room.x / maxf(box.size.x, 1.0), room.y / maxf(box.size.y, 1.0))
		k = minf(k, maxf(view.x / img.x, view.y / img.y) * 2.2)
		at = box.get_center()
	var off := view * 0.5 - at * k
	for axis in 2:
		var span := img[axis] * k
		off[axis] = (view[axis] - span) * 0.5 if span <= view[axis] else clampf(off[axis], view[axis] - span, 0.0)
	return {"k": k, "off": off}


func show_map(def: Dictionary) -> void:
	_def = def
	_tex = _texture(def)
	_img = _image_size(def, _tex)
	_turned = turn_tall and _img.y > _img.x * 1.3
	show_route([], false)


## A map pixel as it lies on screen, before scale and offset.
func _lie(p: Vector2) -> Vector2:
	return Vector2(p.y, _img.x - p.x) if _turned else p


## The maps a drag brings in from the left and the right.
func set_neighbours(previous: Dictionary, next: Dictionary) -> void:
	_sides.assign([previous, next])


func _texture(def: Dictionary) -> Texture2D:
	var id := str(def.get("id", def.name))
	if not _textures.has(id):
		_textures[id] = MapPack.minimap_texture(def)
	return _textures[id]


static func _image_size(def: Dictionary, tex: Texture2D) -> Vector2:
	return tex.get_size() / float(def.get("minimap_scale", 0.5))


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
	return (f.off as Vector2) + _lie(px) * float(f.k)


func _frame() -> Dictionary:
	var box := Rect2()
	var points := PackedVector2Array()
	for p in _route:
		points.append(_lie(p))
	for p in keep:
		points.append(_lie(p))
	if not points.is_empty():
		box = Rect2(points[0], Vector2.ZERO)
		for p in points:
			box = box.expand(p)
	return frame(Vector2(_img.y, _img.x) if _turned else _img, size, box, margin)


func _gui_input(event: InputEvent) -> void:
	if not swipeable:
		return
	if event is InputEventMouseMotion:
		if _press.is_finite():
			var m := (event as InputEventMouseMotion).position - _press
			if drag_x != 0.0 or (absf(m.x) > UiWidgets.DEADZONE and absf(m.x) > absf(m.y)):
				drag_x = m.x
		return
	if not event is InputEventMouseButton or (event as InputEventMouseButton).button_index != MOUSE_BUTTON_LEFT:
		return
	var e := event as InputEventMouseButton
	if e.pressed:
		if _snap != null:
			_snap.kill()
		drag_x = 0.0
		_press = e.position
		return
	var d := e.position - _press
	_press = Vector2.INF
	if d.is_finite() and absf(d.x) >= SWIPE_PX and absf(d.x) > absf(d.y):
		var step := 1 if d.x < 0.0 else -1
		var from := drag_x
		swiped.emit(step)   # the listener shows the new map and its neighbours
		# the new map starts where it was drawn beside the old one, so nothing jumps
		drag_x = from + step * size.x if from != 0.0 else 0.0
	_snap_back()


func _snap_back() -> void:
	if drag_x == 0.0:
		return
	if UiTheme.reduced_motion or not is_inside_tree():
		drag_x = 0.0
		return
	_snap = create_tween()
	_snap.tween_property(self, "drag_x", 0.0, SNAP_S).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _draw() -> void:
	if _tex == null:
		return
	if drag_x != 0.0 and _sides.size() == 2:
		for i in 2:
			var tex := _texture(_sides[i])   # read on the first drag, not when the screen opens
			var img := _image_size(_sides[i], tex)
			draw_set_transform(Vector2(drag_x + (size.x if i == 1 else -size.x), 0.0))
			_draw_map(_sides[i], tex, img, frame(img, size, Rect2(), MARGIN), PackedVector2Array())
	draw_set_transform(Vector2(drag_x, 0.0))
	_draw_map(_def, _tex, _img, _frame(), _route)


func _draw_map(def: Dictionary, tex: Texture2D, img: Vector2, f: Dictionary, route: PackedVector2Array) -> void:
	var k: float = f.k
	var off: Vector2 = f.off
	var rect := Rect2(off, img * k)
	var tint := Color.WHITE if route.is_empty() else UiTheme.MAP_DIM
	if _turned:   # a quarter turn to the left around the map's top-left corner
		draw_set_transform(off + Vector2(drag_x, img.x * k), -PI * 0.5)
		draw_texture_rect(tex, Rect2(Vector2.ZERO, img * k), false, tint)
		draw_set_transform(Vector2(drag_x, 0.0))
	else:
		draw_texture_rect(tex, rect, false, tint)
	if not route.is_empty():
		var line := PackedVector2Array()
		for p in route:
			line.append(off + _lie(p) * k)
		if _closed:
			line.append(line[0])
		var short_side := minf(size.x, size.y)
		var line_w := clampf(short_side * 0.024, 6.0, 14.0)
		var out_w := line_w + clampf(short_side * 0.016, 4.0, 10.0)
		draw_polyline(line, UiTheme.INK, out_w, true)
		draw_polyline(line, UiTheme.ROUTE_LINE, line_w, true)
		# Direction chevrons along the route so players can read start -> finish direction at a glance.
		if line.size() >= 4:
			var chev := clampf(short_side * 0.020, 6.0, 12.0)
			for frac: float in [0.25, 0.65]:
				var idx := clampi(int(line.size() * frac), 1, line.size() - 2)
				var d := (line[idx + 1] - line[idx - 1]).normalized()
				if d.length_squared() > 0.5:
					var tip := line[idx] + d * chev
					var perp := Vector2(-d.y, d.x)
					var tri := PackedVector2Array([tip, line[idx] - d * (chev * 0.85) + perp * (chev * 0.9), line[idx] - d * (chev * 0.85) - perp * (chev * 0.9)])
					draw_colored_polygon(tri, UiTheme.WHITE)
	for a: Dictionary in def.get("areas", []) if named else []:
		_text(str(a.name), off + _lie(Vector2(float(a.px[0]), float(a.px[1]))) * k, UiTheme.fs(32), UiTheme.WHITE)
	for l: Dictionary in def.get("landmarks", []) if named else []:
		var at := off + _lie(Vector2(float(l.px[0]), float(l.px[1]))) * k
		draw_circle(at, 14.0, UiTheme.INK)
		draw_circle(at, 9.0, UiTheme.YELLOW)
		_text(str(l.name), at + Vector2(0.0, 42.0), UiTheme.fs(28), UiTheme.YELLOW)
	var marks := marker_texts() if not route.is_empty() else ([] as Array[String])
	var badge_r := clampf(minf(size.x, size.y) * 0.048, 14.0, BADGE_R)
	var badge_fs := int(round(badge_r * 1.15))
	for i in marks.size():
		var at := off + _lie(route[0 if i == 0 else route.size() - 1]) * k
		draw_circle(at, badge_r + maxf(badge_r * 0.2, 3.0), UiTheme.INK)
		draw_circle(at, badge_r, UiTheme.ROUTE_START if i == 0 else UiTheme.ROUTE_END)
		_text(marks[i], at + Vector2(0.0, badge_r * 0.38), UiTheme.fs(badge_fs), UiTheme.INK, false)


## Text centred on `at` (its baseline), kept inside the view, with an INK outline so it reads on any part of the map.
func _text(text: String, at: Vector2, px: int, color: Color, outline: bool = true) -> void:
	var font := get_theme_default_font()
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var pos := Vector2(clampf(at.x - w * 0.5, 8.0, maxf(size.x - w - 8.0, 8.0)), at.y)
	if outline:
		draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 10, UiTheme.INK)
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)
