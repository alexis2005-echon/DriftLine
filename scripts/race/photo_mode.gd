class_name PhotoMode
extends Node3D
## UI-26: a free camera round one car in a paused replay. PhotoControls draws the look and the buttons.

signal closed

var track: Track
var car: CarController
var caption := ""
var controls: PhotoControls
var yaw := 0.0
var pitch := 0.0
var dist := 7.0
var tilt := 0.0
var _cfg: Dictionary
var _cam: Camera3D
var _snap := true


func _ready() -> void:
	_cfg = PhotoControls.config()
	yaw = car.model.heading + float(_cfg.start[0])
	pitch = deg_to_rad(float(_cfg.start[1]))
	dist = float(_cfg.start[2])
	_cam = Camera3D.new()
	_cam.fov = float(_cfg.fov)
	_cam.keep_aspect = Camera3D.KEEP_WIDTH
	_cam.far = 600.0
	_cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_cam)
	_cam.make_current()
	controls = PhotoControls.new()
	controls.caption = caption
	add_child(controls)
	controls.turned.connect(func(by: Vector2) -> void: turn(by))
	controls.zoomed.connect(func(k: float) -> void: dist = clampf(dist * k, float(_cfg.near_m), float(_cfg.far_m)))
	controls.zoom_set.connect(func(k: float) -> void: dist = lerpf(float(_cfg.far_m), float(_cfg.near_m), k))
	controls.tilted.connect(func(deg: float) -> void: tilt = deg)
	controls.close_pressed.connect(func() -> void: closed.emit())


func turn(by: Vector2) -> void:
	var k := deg_to_rad(float(_cfg.drag_deg_per_px))
	yaw -= by.x * k
	pitch = clampf(pitch + by.y * k, deg_to_rad(float(_cfg.pitch_min)), deg_to_rad(float(_cfg.pitch_max)))


func solid(p: Vector2) -> bool:
	return track.terrain != null and (not track.terrain.in_bounds(p.x, p.y) or track.terrain.is_building(p.x, p.y))


func camera() -> Camera3D:
	return _cam


func place(dt: float) -> void:
	var aim := car.position + Vector3.UP * float(_cfg.aim_up_m)
	var want := PhotoStore.camera_at(aim, yaw, pitch, dist, float(_cfg.near_m), float(_cfg.min_up_m), track.height_at, solid)
	_cam.position = want if _snap else _cam.position.lerp(want, 1.0 - exp(-dt * 14.0))
	_snap = false
	_cam.position.y = maxf(_cam.position.y, track.height_at(Vector2(_cam.position.x, _cam.position.z)) + float(_cfg.min_up_m))
	_cam.look_at(aim, Vector3.UP)
	_cam.rotate_object_local(Vector3.BACK, deg_to_rad(tilt))
	var size := get_viewport().get_visible_rect().size
	var half := size.x * 0.5 / tan(deg_to_rad(_cam.fov) * 0.5) / maxf(_cam.position.distance_to(aim), 0.5)   # pixels per metre at the car
	controls.set_focus(_cam.unproject_position(aim) / size, Vector2(2.6, 1.7) * half / size, inverse_lerp(float(_cfg.far_m), float(_cfg.near_m), dist))


func _process(dt: float) -> void:
	place(dt)
