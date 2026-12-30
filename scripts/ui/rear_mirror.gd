class_name RearMirror
extends Control
## The rear-view mirror, top centre: the live road behind the player's car, left and right swapped as in a real mirror.
## A second, small 3D picture drawn only some times a second and only a short way back, so phones can afford it: mirror_hz,
## mirror_far_m and mirror_scale of the quality preset (data/settings.json). It draws nothing while the HUD is hidden or the
## race is paused. Display only.

const SIZE := Vector2(560, 150)
const GROUP := "rear_mirror"
const FOV := 15.0            # upright; the glass is wide, so it sees about 52 degrees across
const TILT_DEG := 3.0
## Other cars turn see-through close to any camera, so the lens stands this far ahead of the tail and its near plane cuts
## off everything up to the tail, the player's own car too.
const LENS_M := CarController.FADE_FAR_M
const RADIUS := 42.0
const EDGE := 8.0            # the frame
const CORNER_STEPS := 8

var car: CarController
var slow := false            # automatic step-down: half as many pictures

var _vp: SubViewport
var _cam: Camera3D
var _wait := 0.0
var _drawn := false          # there is a picture to show
var _frame := StyleBoxFlat.new()
var _glass := PackedVector2Array()
var _uv := PackedVector2Array()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = SIZE
	add_to_group(GROUP)
	_frame.bg_color = UiTheme.INK
	_frame.border_color = UiTheme.HUD_LINE
	_frame.set_border_width_all(3)
	_frame.set_corner_radius_all(int(RADIUS))
	_set_glass_radius(RADIUS)


func _set_glass_radius(r: float) -> void:
	_glass = glass(Rect2(Vector2.ZERO, SIZE).grow(-EDGE), maxf(r - EDGE, 4.0))
	_uv.clear()
	for p in _glass:
		_uv.append(Vector2(1.0 - p.x / SIZE.x, p.y / SIZE.y))   # 1 - x: the mirror image


## GDM-34: cockpit view gives the live mirror a frame in the interior's colour and corner shape.
func set_cockpit_frame(bg: Color, border: Color, radius: float) -> void:
	_frame.bg_color = bg
	_frame.border_color = border
	_frame.set_corner_radius_all(int(radius))
	_set_glass_radius(radius)
	queue_redraw()


## Restores the default HUD mirror frame outside the cockpit view (and for the kart).
func reset_frame() -> void:
	set_cockpit_frame(UiTheme.INK, UiTheme.HUD_LINE, RADIUS)


func _ready() -> void:
	_vp = SubViewport.new()
	_vp.size = Vector2i(SIZE)
	_vp.gui_disable_input = true
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_vp)   # no world of its own: it shows the race's
	_cam = Camera3D.new()
	_cam.fov = FOV
	_cam.near = LENS_M
	_cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF   # it is placed by hand, right before each picture
	_vp.add_child(_cam)


## A rounded rectangle, clockwise from the top left corner.
static func glass(box: Rect2, radius: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var inner := box.grow(-radius)
	var corners := [inner.position, Vector2(inner.end.x, inner.position.y), inner.end, Vector2(inner.position.x, inner.end.y)]
	for i in 4:
		for k in CORNER_STEPS + 1:
			out.append(corners[i] + Vector2.from_angle(PI + PI * 0.5 * (i + float(k) / CORNER_STEPS)) * radius)
	return out


## The lens, LENS_M in front of the tail of a car, looking back. Cars point along -Z, so +Z is behind.
static func eye(at: Transform3D, length_m: float, roof_m: float) -> Transform3D:
	var b := at.basis.orthonormalized()
	var look := b * Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, -deg_to_rad(TILT_DEG))
	return Transform3D(look, at.origin + b * Vector3(0.0, roof_m, length_m * 0.5 + 0.1) + look.z * LENS_M)


func _process(dt: float) -> void:
	if not is_instance_valid(car) or not is_visible_in_tree():
		_wait = 0.0
		return
	_wait -= dt
	if _wait > 0.0:
		return
	var perf: Dictionary = Config.physics.get("perf", {})
	var every := (2.0 if slow else 1.0) / maxf(float(perf.get("mirror_hz", 20.0)), 1.0)
	_wait = maxf(_wait + every, 0.0)
	var px := Vector2i(SIZE * clampf(float(perf.get("mirror_scale", 0.75)), 0.25, 1.0))
	if _vp.size != px:
		_vp.size = px
	_cam.far = LENS_M + float(perf.get("mirror_far_m", 120.0))
	_cam.global_transform = eye(car.get_global_transform_interpolated(), car.length_m(), car.roof_m())
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	if not _drawn:
		_drawn = true
		queue_redraw()


func _draw() -> void:
	draw_style_box(_frame, Rect2(Vector2.ZERO, SIZE))
	if _drawn:
		draw_colored_polygon(_glass, UiTheme.WHITE, _uv, _vp.get_texture())
