class_name ReplayPlayer
extends Node
## GDM-21: plays a RaceRecording on the loaded track with the race's own cars. Visuals only: nothing is simulated, awarded,
## saved or logged, and Engine.time_scale stays 1 (playback speed moves the replay's own clock).

signal close_requested
signal photo_closed

const TV := 0
const FOLLOW := 1
const LOW := 2
const CLOSE := 3        # GDM-34: 3 to 6 are the player's own views, for any car
const COCKPIT := 6
const CHOPPER := 7      # GDM-33: only when the recording has one
const NAMES: Array[String] = ["TV", "FOLLOW", "LOW CHASE", "CLOSE", "BONNET", "BUMPER", "COCKPIT", "CHOPPER"]
const VIEWS := {FOLLOW: "chase", CLOSE: "close", 4: "hood", 5: "bumper", COCKPIT: "cockpit"}

var rec: RaceRecording
var track: Track
var cars: Array[CarController] = []   # in recording order: the player first
var cam_rig: CameraRig
var skid: SkidMarks
var rival_skid: SkidMarks
var streaks: LightStreaks
var night := 0.0
var rivals: Array[CarController] = []
var pursuit := false
var murky := false                    # rain or fog: the TV cameras stay closer
var racers := 0                       # cars that can be followed: the first ones, and the police
var police: Array[CarController] = []
var chopper: Chopper                  # the race's own, null when there was none
var hazards: SetHazards               # forklifts and crane loads follow the replay's clock
var train: SetTrain

var t := 0.0
var playing := true
var speed := 1.0
var follow := 0
var camera_mode := TV
var controls: ReplayControls

var _cfg: Dictionary = {}
var _cam: Camera3D
var director: ReplayDirector
var commentary: CommentaryPlayer      # Closed Circuit only
var _low_up := 0.0
var _lift := 0.0
var _up := false           # the last picture was from the chopper
var _stage: Array[RoadHazard] = []   # the roadblocks and strips of the race, one per mark
var _smack_fx: SmackFx     # ENV-17: the knocked things fall again when they fell
var _view := "chase"       # the player's own, given back at the end
var _cut := true           # the next camera update jumps instead of gliding
var _juice: Juice
var photo: PhotoMode        # UI-26
var _photo_at := -1.0       # the smoke of the last half second is driven up to here, then the picture stands


func _ready() -> void:
	_cfg = Config.feedback.get("replay", {})
	_cam = Camera3D.new()
	_cam.keep_aspect = Camera3D.KEEP_WIDTH   # the field of view is across the screen
	_cam.far = cam_rig.far
	add_child(_cam)
	director = ReplayDirector.new()
	director.setup(rec, track, cars, _cam, night, murky)
	_juice = cam_rig.juice
	cam_rig.juice = null
	_view = cam_rig.view
	for m in rec.marks:
		var h := RoadHazard.new()
		add_child(h)
		h.setup(track, m.path, m.kind, m.s, m.side)
		h.visible = false
		_stage.append(h)
	_smack_fx = track.get_node_or_null("SmackFx") as SmackFx
	if _smack_fx != null:
		_smack_fx.drive(true)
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
	controls.photo_pressed.connect(open_photo)
	controls.close_pressed.connect(func() -> void: close_requested.emit())
	if track.map_id == "closed_circuit":
		commentary = CommentaryPlayer.new()
		add_child(commentary)
		commentary.setup(Commentary.build(_story(0), rec, rec.info, rec.end_time()))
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
	if streaks != null:
		streaks.clear()
	_cut = true
	_pose_cars(true)
	if commentary != null:
		commentary.seek(t)
	if hazards != null:
		hazards.apply_replay(rec, t)
	if train != null:
		train.show_at(t)
	if _smack_fx != null:
		_smack_fx.seek_log(rec.knocks, t)
	cam_rig.apply_config(cam_rig.cfg)   # snaps the follow camera
	controls.set_time(t)
	controls.set_state(playing, false)


## Traffic is not followed.
func _can_follow(i: int) -> bool:
	return racers <= 0 or i < racers or police.has(cars[i])


func set_follow(i: int) -> void:
	var step := -1 if i < follow else 1
	i = posmod(i, cars.size())
	while not _can_follow(i):
		i = posmod(i + step, cars.size())
	follow = i
	director.events = _story(follow)
	cam_rig.target = cars[follow]
	cam_rig.apply_config(cam_rig.cfg)
	_cut = true
	_apply_fades()
	controls.set_car_name("You" if follow == 0 else "Police %d" % (police.find(cars[follow]) + 1) if police.has(cars[follow]) else Config.car(cars[follow].car_id).display_name)


func set_camera(mode: int) -> void:
	camera_mode = posmod(mode, NAMES.size() if rec.has_air() else CHOPPER)
	_cut = true
	cam_rig.set_view(str(VIEWS.get(camera_mode, "chase")))
	if VIEWS.has(camera_mode):
		cam_rig.make_current()
	else:
		_cam.make_current()
		director.reset()
	_apply_fades()
	controls.set_camera_name(NAMES[camera_mode])


## What happened to car i, for the cameras and the commentator.
func _story(i: int) -> Array[Dictionary]:
	var racing := racers if racers > 0 else cars.size()
	var out := ReplayStory.build(rec, racing, i)
	if i == 0:
		return out
	return out.filter(func(e: Dictionary) -> bool: return e.kind in [ReplayStory.START, ReplayStory.DRIFT, ReplayStory.BATTLE, ReplayStory.CRASH, ReplayStory.DOWN, ReplayStory.FINISH])


## UI-26: the picture stands where the replay is now. at >= 0: another moment.
func open_photo(at: float = -1.0) -> void:
	if photo != null:
		return
	_photo_at = clampf(at if at >= 0.0 else t, rec.start_time(), rec.end_time())
	controls.visible = false
	seek(_photo_at - float(PhotoControls.config().preroll_s))
	playing = true
	for c in cars:
		c.set_camera_fade(false)
	CarController.set_beam_fade(false)
	cam_rig.set_view("chase")   # no hidden body in the picture
	photo = PhotoMode.new()
	photo.track = track
	photo.car = cars[follow]
	photo.caption = "%s, %s" % [Config.car(cars[follow].car_id).display_name, track.display_name]
	photo.closed.connect(close_photo)
	add_child(photo)


func close_photo() -> void:
	if photo == null:
		return
	photo.queue_free()
	photo = null
	_photo_at = -1.0
	controls.visible = true
	set_playing(false)
	set_camera(camera_mode)
	photo_closed.emit()


## Android back. False when there is nothing on top of the replay.
func step_back() -> bool:
	if photo == null:
		return false
	if not photo.controls.close_top():
		close_photo()
	return true


## The near fades suit the race camera only: the low chase and TV shots sit close to a car. The followed car never fades.
func _apply_fades() -> void:
	var chase := camera_mode == FOLLOW or camera_mode == CLOSE
	for i in cars.size():
		cars[i].set_camera_fade(chase and i != follow)
	CarController.set_beam_fade(chase)


## Hands the race camera and the engine sound back.
func stop() -> void:
	close_photo()
	seek(rec.end_time())
	if _smack_fx != null:
		_smack_fx.drive(false)
	cam_rig.target = cars[0]
	cam_rig.juice = _juice
	cam_rig.set_view(_view)
	cam_rig.make_current()
	CarController.set_beam_fade(true)
	for c in cars:
		c.set_camera_fade(not c.is_player)
		c.show_pose(c.model.pos, c.model.heading, c.model.vel, 0.0, 0 if c.visible else RaceRecording.AWAY, 1.0, true)
	for h in _stage:
		h.visible = false
	AudioManager.engine_stop()


func _physics_process(dt: float) -> void:
	if playing:
		var before := t
		t = minf(t + dt * (speed if photo == null else 1.0), rec.end_time() if photo == null else _photo_at)
		_pose_cars(false)
		if hazards != null:
			hazards.apply_replay(rec, t)
		if train != null:
			train.show_at(t)
		_play_events(before, t)
		if _smack_fx != null:
			_smack_fx.play_log(rec.knocks, t, t - before)
		if skid != null:
			skid.update(cars[0], dt * speed)
		if rival_skid != null:
			for c in rivals:
				rival_skid.update(c, dt * speed)
		if streaks != null:
			streaks.tick(cars, night, dt * speed)
		AudioManager.drive_update(cars[0])
		controls.set_time(t)
		if photo != null and t >= _photo_at:
			set_playing(false)
			_pose_cars(false)
		elif t >= rec.end_time():   # stop on the last frame
			playing = false
			AudioManager.set_race_paused(true)
			_pose_cars(false)
			controls.set_state(false, true)
	if commentary != null:   # at the end the replay stands, and the last lines are still said
		commentary.tick(t, dt, photo != null or (not playing and t < rec.end_time()), speed)
	_update_camera(dt)
	_update_car_view()


func _update_car_view() -> void:
	if photo != null:
		var eye := photo.camera().global_position
		for c in cars:
			c.hide_tag()
			c.face_lamps(eye)
			if not c.light_nodes.is_empty() and eye.distance_to(c.position) < 9.0:
				c.light_nodes[0].visible = false   # the glow blocks float in front of the lamps up close
		return
	var cam: Camera3D = cam_rig if VIEWS.has(camera_mode) else _cam
	var lead := cars[follow]
	for c in cars:
		c.update_tag(cam, lead.model.pos, lead.model.heading, not VIEWS.has(camera_mode))
		c.face_lamps(cam.global_position)
		if cam == _cam and not c.light_nodes.is_empty() and _cam.global_position.distance_to(c.position) < 9.0:
			c.light_nodes[0].visible = false   # the glow blocks float in front of the lamps up close


func _pose_cars(cut: bool) -> void:
	var cr: Dictionary = RoadTraffic.config().get("crash", {})
	var hop_g := float(cr.get("hop_gravity_mps2", 18.0))
	var hop_max := float(cr.get("hop_max_m", 0.3))
	for i in cars.size():
		rec.read(i, t)
		cars[i].show_pose(rec.pos, rec.heading, rec.vel, rec.steer, rec.flags, speed if playing else 0.0, cut)
		if (rec.flags & RaceRecording.AWAY) != 0:
			continue
		var fk := rec.latest_vehicle_knock(0, i, t)
		if not fk.is_empty():
			var pose := SetHazards.tip_pose(t - float(fk.t), fk.vel as Vector2, float(fk.side))
			var pp := SetHazards.clamp_to_road(track, (fk.origin as Vector2) + (pose.offset as Vector2))
			if rec.pos.distance_to(pp) < 25.0:
				cars[i].position = Vector3(pp.x, track.height_at(pp) + float(pose.y), pp.y)
				cars[i].rotation = Vector3(0.0, -(float(fk.heading) + float(pose.yaw)), float(pose.roll))
				RoadTraffic._set_load_visible(cars[i], false)
				continue
		RoadTraffic._set_load_visible(cars[i], true)
		var lk := rec.latest_vehicle_knock(2, i, t)
		if not lk.is_empty():
			var dt_k := t - float(lk.t)
			var h_max := minf(0.06 + (lk.vel as Vector2).length() * 0.01, hop_max)
			var vy0 := sqrt(maxf(2.0 * hop_g * h_max, 0.0))
			cars[i].position.y += maxf(vy0 * dt_k - 0.5 * hop_g * dt_k * dt_k, 0.0)
	for i in _stage.size():
		var m: Dictionary = rec.marks[i]
		_stage[i].visible = t >= float(m.from) and t <= float(m.to)
		if t < float(m.broken):
			_stage[i].mend()
		else:
			_stage[i].break_barrier()
	if chopper != null:
		var air := rec.air_at(t)
		var aboard: bool = camera_mode == CHOPPER or (camera_mode == TV and director.shot.get("kind", "") == "heli")
		chopper.visible = not air.is_empty() and (not aboard or photo != null)
		if chopper.visible:
			chopper.pose(air[0], air[1], air[2], 1.0 / 60.0 if playing and not cut else 0.0)


func _play_events(from: float, to: float) -> void:
	var sp: Dictionary = Config.feedback.get("sparks", {})
	for e in rec.events_in(from, to):
		var bump := e.y == RaceRecording.BUMP
		cars[e.x].spark_burst(Color.html(str(sp.get("bump", "#FFFFFF") if bump else sp.get("wall", "#FFF4C2"))))
		cars[e.x].contact_flash()


func _update_camera(dt: float) -> void:
	if VIEWS.has(camera_mode) or photo != null:
		return
	var car := cars[follow]
	if camera_mode == LOW:
		_low_chase(car, dt)
		return
	if camera_mode == CHOPPER:
		var air := rec.air_at(t)
		if not air.is_empty():
			_from_air(air[0], car, dt)
			return
		_cut = _cut or _up   # it has left: TV until it is back
	_tv(dt)   # TV, or the chopper's view while it is away


func _tv(dt: float) -> void:
	if _cut:
		director.reset()
		_cut = false
	director.speed = speed
	var fresh := director.update(t, dt if playing else 0.0, follow)
	if director.shot.kind == "heli":
		var air := rec.air_at(t)
		if not air.is_empty():
			_cut = fresh
			_from_air(air[0], cars[follow], dt)
			return
		director.reset()
	_up = false


## The look down from the chopper.
func _from_air(at: Vector3, car: CarController, dt: float) -> void:
	var a: Dictionary = PoliceRules.config().chopper
	var eye := at + Vector3.DOWN * 1.4
	var over := car.position + Vector3(0.0, 42.0, 0.0) + (eye - car.position) * Vector3(0.12, 0.0, 0.12)
	var want := 1.0   # a building in the way: the look goes up and over it
	for f: float in [0.0, 0.3, 0.6]:
		if CameraRig.sees(eye.lerp(over, f), car.position, track.solid_top):
			want = f
			break
	_lift = want if _cut or not _up else lerpf(_lift, want, 1.0 - exp(-dt / 0.25))
	_cam.position = eye.lerp(over, _lift)
	var aim := car.position + Vector3.UP * 0.6
	if _cam.position.distance_squared_to(aim) > 0.01:
		_cam.look_at(aim, Vector3.UP)
	_cam.fov = clampf(rad_to_deg(2.0 * atan(float(a.frame_m) * 0.5 / maxf(_cam.position.distance_to(aim), 1.0))), 12.0, 60.0)
	if _cut or not _up:
		_cam.reset_physics_interpolation()
	_cut = false
	_up = true


func _low_chase(car: CarController, dt: float) -> void:
	var low: Dictionary = _cfg.get("low_chase", {})
	var m := car.model
	var dir := m.vel.normalized() if m.speed() > 2.0 else Vector2(sin(m.heading), -cos(m.heading))
	var at := m.pos - dir * float(low.get("back_m", 6.5))
	var up := float(low.get("up_m", 2.2))
	var base := maxf(track.height_at(at) + 1.0, car.position.y + up)
	var want := 7.0   # something in the way: the camera goes up and over it
	for rise: float in [0.0, 2.0, 4.0]:
		var p := Vector3(at.x, base + rise, at.y)
		if not director.sight.inside(p) and director.sight.sees(p, car.position + Vector3.UP * 0.8):
			want = rise
			break
	_low_up = want if _cut else lerpf(_low_up, want, 1.0 - exp(-dt / 0.2))
	var eye := Vector3(at.x, base + _low_up, at.y)
	_cam.position = eye if _cut else _cam.position.lerp(eye, 1.0 - exp(-dt / maxf(float(low.get("lag_s", 0.12)), 0.001)))
	_cam.look_at(car.position + Vector3.UP * 0.8, Vector3.UP)
	_cam.fov = float(low.get("fov", 62.0))
	if _cut:
		_cam.reset_physics_interpolation()
	_cut = false
