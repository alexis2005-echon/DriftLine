class_name ReplayPlayer
extends Node
## GDM-21: plays a RaceRecording on the loaded track with the race's own cars. Visuals only: nothing is simulated, awarded,
## saved or logged, and Engine.time_scale stays 1 (playback speed moves the replay's own clock).

signal close_requested

const TV := 0
const FOLLOW := 1
const LOW := 2
const NAMES: Array[String] = ["TV", "FOLLOW", "LOW CHASE"]

var rec: RaceRecording
var track: Track
var cars: Array[CarController] = []   # in recording order: the player first
var cam_rig: CameraRig
var skid: SkidMarks
var rival_skid: SkidMarks
var rivals: Array[CarController] = []
var pursuit := false

var t := 0.0
var playing := true
var speed := 1.0
var follow := 0
var camera_mode := TV
var controls: ReplayControls

var _cfg: Dictionary = {}
var _cam: Camera3D
var _stations: Array[Dictionary] = []
var _shot := -2            # TV station in use; -1 = low chase, -2 = none yet
var _held := 0.0
var _cut := true           # the next camera update jumps instead of gliding
var _juice: Juice


func _ready() -> void:
	_cfg = Config.feedback.get("replay", {})
	var tv: Dictionary = _cfg.get("tv", {})
	_stations = ReplayTv.build(track.main, track.road_width * 0.5, float(tv.get("out_m", 6.0)), float(tv.get("spacing_m", 120.0)),
		func(p: Vector2, lat: float) -> bool: return track.wall_at(p, lat, false))   # false: the low guardrail hides nothing from 4 m up
	_cam = Camera3D.new()
	_cam.keep_aspect = Camera3D.KEEP_WIDTH   # portrait: the field of view is across the screen
	_cam.far = cam_rig.far
	add_child(_cam)
	_juice = cam_rig.juice
	cam_rig.juice = null
	controls = ReplayControls.new()
	add_child(controls)
	controls.set_range(rec.start_time(), rec.end_time())
	controls.play_pressed.connect(func() -> void: set_playing(not playing))
	controls.back_pressed.connect(func() -> void: seek(t - float(_cfg.get("back_s", 5.0))))
	controls.again_pressed.connect(restart)
	controls.scrubbed.connect(seek)
	controls.speed_picked.connect(func(i: int) -> void: speed = float(controls.speeds[i]))
	controls.car_pressed.connect(func(step: int) -> void: set_follow(follow + step))
	controls.camera_pressed.connect(func() -> void: set_camera(camera_mode + 1))
	controls.close_pressed.connect(func() -> void: close_requested.emit())
	AudioManager.engine_start(cars[0].car_id)
	set_follow(0)
	set_camera(TV)
	restart()


func restart() -> void:
	seek(rec.start_time())
	set_playing(true)


func set_playing(on: bool) -> void:
	if on and t >= rec.end_time():
		seek(rec.start_time())
	playing = on
	AudioManager.set_race_paused(not on)
	controls.set_state(playing, false)


func seek(to: float) -> void:
	t = clampf(to, rec.start_time(), rec.end_time())
	if skid != null:
		skid.clear()
	if rival_skid != null:
		rival_skid.clear()
	_cut = true
	_pose_cars(true)
	cam_rig.apply_config(cam_rig.cfg)   # snaps the follow camera
	controls.set_time(t)
	controls.set_state(playing, false)


func set_follow(i: int) -> void:
	follow = posmod(i, cars.size())
	cam_rig.target = cars[follow]
	cam_rig.apply_config(cam_rig.cfg)
	_cut = true
	_apply_fades()
	controls.set_car_name("YOU" if follow == 0 else Config.car(cars[follow].car_id).display_name)


func set_camera(mode: int) -> void:
	camera_mode = posmod(mode, NAMES.size())
	_cut = true
	if camera_mode == FOLLOW:
		cam_rig.make_current()
	else:
		_cam.make_current()
	_apply_fades()
	controls.set_camera_name(NAMES[camera_mode])


## The near fades suit the race camera only: the low chase and TV shots sit close to a car. The followed car never fades.
func _apply_fades() -> void:
	var chase := camera_mode == FOLLOW
	for i in cars.size():
		cars[i].set_camera_fade(chase and i != follow)
	CarController.set_beam_fade(chase)


## Hands the race camera and the engine sound back.
func stop() -> void:
	seek(rec.end_time())
	cam_rig.target = cars[0]
	cam_rig.juice = _juice
	cam_rig.apply_config(cam_rig.cfg)
	cam_rig.make_current()
	CarController.set_beam_fade(true)
	for c in cars:
		c.set_camera_fade(not c.is_player)
		c.show_pose(c.model.pos, c.model.heading, c.model.vel, 0.0, 0, 1.0, true)
	AudioManager.engine_stop()


func _physics_process(dt: float) -> void:
	if playing:
		var before := t
		t = minf(t + dt * speed, rec.end_time())
		_pose_cars(false)
		_play_events(before, t)
		if skid != null:
			skid.update(cars[0], dt * speed)
		if rival_skid != null:
			for c in rivals:
				rival_skid.update(c, dt * speed)
		AudioManager.drive_update(cars[0])
		controls.set_time(t)
		if t >= rec.end_time():   # stop on the last frame
			playing = false
			AudioManager.set_race_paused(true)
			_pose_cars(false)
			controls.set_state(false, true)
	_update_camera(dt)
	_update_car_view()


func _update_car_view() -> void:
	var cam: Camera3D = cam_rig if camera_mode == FOLLOW else _cam
	var lead := cars[follow]
	for c in cars:
		c.update_tag(cam, lead.model.pos, lead.model.heading, camera_mode != FOLLOW)
		c.face_lamps(cam.global_position)


func _pose_cars(cut: bool) -> void:
	for i in cars.size():
		rec.read(i, t)
		cars[i].show_pose(rec.pos, rec.heading, rec.vel, rec.steer, rec.flags, speed if playing else 0.0, cut)


func _play_events(from: float, to: float) -> void:
	var sp: Dictionary = Config.feedback.get("sparks", {})
	for e in rec.events_in(from, to):
		var bump := e.y == RaceRecording.BUMP
		cars[e.x].spark_burst(Color.html(str(sp.get("bump", "#FFFFFF") if bump else sp.get("wall", "#FF7A1A"))))
		cars[e.x].contact_flash()


func _update_camera(dt: float) -> void:
	if camera_mode == FOLLOW:
		return
	var car := cars[follow]
	if camera_mode == LOW:
		_low_chase(car, dt)
		return
	var tv: Dictionary = _cfg.get("tv", {})
	var want := ReplayTv.index_for(track.main.s_of(car.sim.main_idx), track.main.length, _stations.size())
	if int(_stations[want].side) == 0 or (pursuit and car.sim.main_lat > track.road_width * 0.5 + float(tv.get("near_route_m", 6.0))):
		want = -1
	_held += dt
	if _cut or (want != _shot and _held >= float(tv.get("hold_s", 2.5))):
		if want != _shot:
			_held = 0.0
		_shot = want
		_cut = true
	if _shot < 0:
		_low_chase(car, dt)
		return
	_cut = false
	var st := _stations[_shot]
	var at: Vector2 = st.pos
	var road: Vector2 = st.road
	var eye := Vector3(at.x, maxf(track.height_at(at), track.height_at(road)) + float(tv.get("up_m", 4.0)), at.y)
	var aim := car.position + Vector3.UP * 0.6
	_cam.position = eye
	if eye.distance_squared_to(aim) > 0.01:
		_cam.look_at(aim, Vector3.UP)
	var zoom := rad_to_deg(2.0 * atan(float(tv.get("frame_m", 14.0)) * 0.5 / maxf(eye.distance_to(aim), 1.0)))
	_cam.fov = clampf(zoom, float(tv.get("fov_min", 10.0)), float(tv.get("fov_max", 60.0)))
	_cam.reset_physics_interpolation()


func _low_chase(car: CarController, dt: float) -> void:
	var low: Dictionary = _cfg.get("low_chase", {})
	var m := car.model
	var dir := m.vel.normalized() if m.speed() > 2.0 else Vector2(sin(m.heading), -cos(m.heading))
	var at := m.pos - dir * float(low.get("back_m", 7.0))
	var eye := Vector3(at.x, maxf(track.height_at(at) + 1.0, car.position.y + float(low.get("up_m", 2.5))), at.y)
	_cam.position = eye if _cut else _cam.position.lerp(eye, 1.0 - exp(-dt / maxf(float(low.get("lag_s", 0.12)), 0.001)))
	_cam.look_at(car.position + Vector3.UP * 0.8, Vector3.UP)
	_cam.fov = float(low.get("fov", 55.0))
	if _cut:
		_cam.reset_physics_interpolation()
	_cut = false
