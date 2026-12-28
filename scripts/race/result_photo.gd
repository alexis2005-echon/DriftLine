class_name ResultPhoto
extends Node
## UI-25: one picture of the best moment of the race for Results. The cars go back to that moment from the recording and
## drive its last half second so their smoke is in the air, behind the opaque results screen; then a low camera in front of
## the player takes one picture without the HUD.

signal taken(picture: Texture2D)

var rec: RaceRecording
var track: Track
var cars: Array[CarController] = []
var at := 0.0                  # race time of the picture
var rain: Rain
var night := 0.0               # 0..1: how much camera light the picture needs
var _cfg: Dictionary = {}
var _t := 0.0
var _vp: SubViewport
var _cam: Camera3D
var _shooting := false


func _ready() -> void:
	_cfg = Config.feedback.get("results", {}).get("photo", {})
	var size := get_viewport().get_visible_rect().size
	_vp = SubViewport.new()
	_vp.size = Vector2i((size * float(_cfg.get("scale", 0.67))).round())
	_vp.msaa_3d = Viewport.MSAA_4X
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_vp)
	_cam = Camera3D.new()
	_cam.fov = float(_cfg.get("fov", 46.0))
	_cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_vp.add_child(_cam)
	at = clampf(at, rec.start_time(), rec.end_time())
	_t = maxf(at - float(_cfg.get("smoke_s", 0.5)), rec.start_time())
	_pose(true)


func _physics_process(dt: float) -> void:
	if _shooting:
		return
	_t = minf(_t + dt, at)
	_pose(false)
	if _t >= at:
		_shooting = true
		_shoot()


func _pose(cut: bool) -> void:
	for i in cars.size():
		rec.read(i, _t)
		cars[i].show_pose(rec.pos, rec.heading, rec.vel, rec.steer, rec.flags, 1.0, cut)
		cars[i].set_camera_fade(false)


func _shoot() -> void:
	await get_tree().physics_frame    # the drawn (interpolated) pose is one tick behind
	var others := PackedVector2Array()
	for i in range(1, cars.size()):
		if cars[i].visible:
			others.append(cars[i].model.pos)
	var eye := pick_eye(track, cars[0].model.pos, cars[0].model.heading, others, _cfg)
	var ground := maxf(track.height_at(eye), cars[0].position.y - 1.0)
	_cam.position = Vector3(eye.x, ground + float(_cfg.get("up_m", 1.35)), eye.y)
	_cam.look_at(cars[0].position + Vector3.UP * float(_cfg.get("aim_up_m", -0.3)), Vector3.UP)
	_cam.make_current()
	var flash: OmniLight3D = null
	if night > 0.05:
		flash = OmniLight3D.new()
		flash.light_energy = float(_cfg.get("flash", 3.0)) * night
		flash.omni_range = 26.0
		flash.omni_attenuation = 0.8
		flash.light_color = Color(1.0, 0.95, 0.88)
		flash.position = _cam.position + Vector3.UP * 2.6
		add_child(flash)
	if rain != null:
		rain.global_position = _cam.global_position
	var shown := cars.filter(func(c: CarController) -> bool: return c.visible)   # police and traffic may be off the road
	for c in shown:
		c.visible = c.is_player or not blocks(eye, cars[0].model.pos, c.model.pos)   # no clear angle left: leave the car out
		c.hide_tag()
		c.face_lamps(_cam.global_position)
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	var img := _vp.get_texture().get_image()
	taken.emit(ImageTexture.create_from_image(img) if img != null else null)
	for c in cars:
		c.visible = shown.has(c)
		c.set_camera_fade(not c.is_player)
	queue_free()


## The camera spot: in front of the car, a little to one side. The first of the angles with a clear view wins; otherwise
## the first one. Pure for a given track.
static func pick_eye(p_track: Track, pos: Vector2, heading: float, others: PackedVector2Array, cfg: Dictionary) -> Vector2:
	var fwd := Vector2(sin(heading), -cos(heading))
	var side := Vector2(-fwd.y, fwd.x)
	var first := pos
	var angles: Array = cfg.get("angles", [[9.4, -4.6], [9.4, 4.6], [11.0, 0.8]])
	for k in angles.size():
		var eye: Vector2 = pos + fwd * float(angles[k][0]) + side * float(angles[k][1])
		if k == 0:
			first = eye
		if clear_view(p_track, eye, pos, others):
			return eye
	return first


static func clear_view(p_track: Track, eye: Vector2, pos: Vector2, others: PackedVector2Array) -> bool:
	var h0 := p_track.height_at(eye) + 1.3
	var h1 := p_track.height_at(pos) + 0.7
	var i := p_track.main.nearest_index(eye)
	if p_track.main.points[i].distance_to(eye) > p_track.road_width * 0.5 + 2.0:   # trees and walls stand off the road
		return false
	for k in 11:
		var f := k / 11.0
		var q := eye.lerp(pos, f)
		if p_track.terrain.is_building(q.x, q.y) or p_track.height_at(q) > lerpf(h0, h1, f) - 0.2:
			return false
	for o in others:
		if blocks(eye, pos, o):
			return false
	return true


## True when a car at `other` stands between the camera and the player's car, or right at the camera.
static func blocks(eye: Vector2, pos: Vector2, other: Vector2) -> bool:
	var near := pos + (eye - pos).normalized() * 2.5
	return other.distance_to(Geometry2D.get_closest_point_to_segment(other, eye, near)) < 2.6
