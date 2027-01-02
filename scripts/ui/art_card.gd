class_name ArtCard
extends Button
## UI-14: a hub card: a rounded fill with optional diagonal bands, art, and an ink footer. The whole card is the button.
## Everything is drawn, so no clipping groups are needed. It passes drags on, so lists scroll over it.

const THUMBS := "res://assets/ui/cars/%d.webp"
const THUMB_PX := Vector2i(480, 300)
const BAND_DEG := 115.0       # the CSS angle of the mockup's bands
const CAR_YAW := 0.65
const CAM_PITCH := 16.0

var _base: Color
var _bands: Array             # [[from 0..1, Color]] along BAND_DEG
var _footer: VBoxContainer


func _init(base: Color = UiTheme.CARD, bands: Array = [], height: int = 340) -> void:
	_base = base
	_bands = bands
	focus_mode = Control.FOCUS_NONE
	mouse_filter = Control.MOUSE_FILTER_PASS
	custom_minimum_size = Vector2(0, height)
	for st in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		add_theme_stylebox_override(st, StyleBoxEmpty.new())


## The ink footer's column, made on first use.
func footer() -> VBoxContainer:
	if _footer:
		return _footer
	var pc := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = UiTheme.INK
	sb.corner_radius_bottom_left = UiTheme.RADIUS_CARD
	sb.corner_radius_bottom_right = UiTheme.RADIUS_CARD
	sb.content_margin_left = 24
	sb.content_margin_right = 24
	sb.content_margin_top = 16
	sb.content_margin_bottom = 20
	pc.add_theme_stylebox_override("panel", sb)
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pc.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	pc.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(pc)
	_footer = VBoxContainer.new()
	_footer.add_theme_constant_override("separation", 8)
	_footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pc.add_child(_footer)
	return _footer


## The car's baked thumbnail, or its top-down silhouette, in the space between top and bottom (px from the card edges).
func add_car(car: CarStats, top: int, bottom: int) -> TextureRect:
	var tr := car_picture(car)
	tr.set_anchors_preset(Control.PRESET_FULL_RECT)
	tr.offset_top = top
	tr.offset_bottom = -bottom
	add_child(tr)
	return tr


## The car's picture alone, for any button that shows a car (the garage strip). later: the caller loads the texture named
## by the "thumb" meta when the picture comes into view.
static func car_picture(car: CarStats, later := false) -> TextureRect:
	var tr := TextureRect.new()
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var thumb := THUMBS % car.id
	if ResourceLoader.exists(thumb):
		tr.set_meta("thumb", thumb)
		if not later:
			tr.texture = load(thumb)
	else:
		tr.texture = UiTheme.car_top()
		tr.self_modulate = UiTheme.INK
		tr.resized.connect(func() -> void: tr.pivot_offset = tr.size * 0.5)
		tr.rotation = deg_to_rad(-60.0)
	return tr


## A still 3D picture of a car (the thumbnail camera): transparent, rendered once.
static func car_viewport(model: Node3D, px: Vector2i) -> SubViewport:
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.size = px
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = UiTheme.PREVIEW_AMBIENT
	env.ambient_light_energy = 0.6
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, 34, 0)
	vp.add_child(sun)
	model.rotation.y = CAR_YAW
	vp.add_child(model)
	var length := float(model.get_meta("length", 4.6))
	var cam := Camera3D.new()
	cam.keep_aspect = Camera3D.KEEP_WIDTH
	cam.fov = 26.0
	var aim := Vector3(0, float(model.get_meta("roof_y", 1.5)) * 0.45, 0)
	var back := Vector3(0, sin(deg_to_rad(CAM_PITCH)), cos(deg_to_rad(CAM_PITCH)))
	cam.position = aim + back * length * 2.25
	cam.look_at_from_position(cam.position, aim, Vector3.UP)
	vp.add_child(cam)
	return vp


## The card outline: a rectangle with rounded corners.
static func outline(box: Vector2, r: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var corners := [[Vector2(box.x - r, r), -90.0], [Vector2(box.x - r, box.y - r), 0.0], [Vector2(r, box.y - r), 90.0], [Vector2(r, r), 180.0]]
	for c: Array in corners:
		for i in 9:
			var a := deg_to_rad(float(c[1]) + 90.0 * i / 8.0)
			out.append((c[0] as Vector2) + Vector2(cos(a), sin(a)) * r)
	return out


## The half plane a band covers: everything from `from` (0..1) along the band direction, as a big quad.
static func band_quad(box: Vector2, from: float) -> PackedVector2Array:
	var a := deg_to_rad(BAND_DEG)
	var dir := Vector2(sin(a), -cos(a))
	var side := dir.orthogonal()
	var length := absf(box.x * dir.x) + absf(box.y * dir.y)
	var at := box * 0.5 + dir * (from - 0.5) * length
	var far := box.x + box.y
	return PackedVector2Array([at + side * far, at - side * far, at - side * far + dir * far, at + side * far + dir * far])


func _draw() -> void:
	if size.x <= UiTheme.RADIUS_CARD * 2 or size.y <= UiTheme.RADIUS_CARD * 2:
		return   # not laid out yet
	var shape := outline(size, UiTheme.RADIUS_CARD)
	draw_colored_polygon(shape, _base)
	for b: Array in _bands:
		for part in Geometry2D.intersect_polygons(shape, band_quad(size, float(b[0]))):
			if not Geometry2D.triangulate_polygon(part).is_empty():   # a clipped sliver can be degenerate
				draw_colored_polygon(part, b[1])
