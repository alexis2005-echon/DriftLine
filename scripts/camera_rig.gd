class_name CameraRig
extends Camera3D
## GDM-01 chase camera: close behind and above the car (data/physics.json camera), the car about 60% down the screen.
## It turns with lag_s (yaw into drift), never trails the car at speed, stays min_clear_m above the ground, and moves
## closer and higher when a building, cliff or bridge would hide the car.

const CAR_EYE_M := 1.0      # the point on the car that must stay visible
const SIGHT_STEPS := 16
const PULLS := [0.0, 0.25, 0.5, 0.75]
const PULL_IN_S := 0.15     # how fast it moves closer when the car is about to be hidden, and back again
const PULL_OUT_S := 0.6
const VIEWS: Array[String] = ["chase", "close", "hood", "bumper", "cockpit"]   # GDM-34
const NAMES := {"chase": "Chase", "close": "Close chase", "hood": "Bonnet", "bumper": "Bumper", "cockpit": "Cockpit"}

var view := "chase"
var cockpit: Cockpit
var wet := 0.0                  # rain or snow on the windscreen, 0..1
var snow := false
var tyre_set := {}              # GDM-34: shared with RaceHud for cockpit tyre readout
var tyre_road := ""
var taxi_reward := 0
var in_replay := false
var _seat: CarController        # the car whose body is hidden or whose cockpit is shown
var _base: Dictionary = {}
var _top := 0.0                 # the bonnet under the bonnet camera

var target: CarController
var cfg: Dictionary = {}
var juice: Juice                # ENV-07: boost zoom-out, combo punch and the roll into corners (null = none)
var _base_fov := 62.0
var _roll := 0.0
var _prev_heading := 0.0

var _yaw := 0.0
var _pull := 0.0
var _ready_pose := false
var _dash := SpeedGauge.Lag.new()   # followed in every view, so switching to the cockpit reads close to the HUD number
var _dash_car: CarController


func _ready() -> void:
	current = true


## GDM-34: chase, close, hood, bumper or cockpit. The first two follow the car, the others ride on it.
func set_view(v: String) -> void:
	view = v if v in VIEWS else "chase"
	apply_config(_base)


func rides() -> bool:
	return view in ["hood", "bumper", "cockpit"]


func apply_config(c: Dictionary) -> void:
	_base = c
	cfg = c
	if view != "chase" and c.has("views"):
		cfg = c.duplicate()
		cfg.merge(c.views[view], true)
	_take_seat()
	c = cfg
	_base_fov = float(c.get("fov", 62.0))
	fov = _base_fov
	near = 0.06 if rides() else float(c.get("near", 0.3))
	far = float(c.get("far", 800.0))
	apply_dof(str(Config.physics.get("perf", {}).get("fx_dof", "off")))
	_ready_pose = false


## Far-only depth of field on High graphics ("off" | "low" | "high"); null when off for zero GPU cost.
func apply_dof(mode: String) -> void:
	if mode != "low" and mode != "high":
		attributes = null
		return
	var ca := attributes as CameraAttributesPractical
	if ca == null:
		ca = CameraAttributesPractical.new()
		attributes = ca
	ca.dof_blur_near_enabled = false
	ca.dof_blur_far_enabled = true
	if mode == "low":
		ca.dof_blur_far_distance = 55.0
		ca.dof_blur_far_transition = 35.0
		ca.dof_blur_amount = 0.05
	else:
		ca.dof_blur_far_distance = 40.0
		ca.dof_blur_far_transition = 28.0
		ca.dof_blur_amount = 0.11


func _take_seat() -> void:
	if is_instance_valid(_seat):
		_seat.hide_body(false)
	if cockpit != null:
		cockpit.queue_free()
		cockpit = null
	_seat = target if rides() else null
	if _seat == null:
		return
	if view == "cockpit":
		cockpit = Cockpit.new()
		cockpit.setup(_seat, GameState.profile.driver_look if _seat.is_player else {}, {"taxi_reward": taxi_reward})
		cockpit.set_weather(wet, snow)
		add_child(cockpit)   # it moves with the eye
		_seat.hide_body(true)
	else:
		_seat.hide_body(false)
		if view == "hood":
			_top = _seat.top_ahead(float(cfg.back_share))


func _exit_tree() -> void:
	if is_instance_valid(_seat):
		_seat.hide_body(false)


## The camera on the car itself. It leans with the road and less with the body.
func _ride(dt: float) -> void:
	var len_ := target.length_m()
	var at := Vector3.ZERO
	match view:
		"hood": at = Vector3(0.0, _top + float(cfg.up_m), -len_ * float(cfg.back_share))
		"bumper": at = Vector3(0.0, float(cfg.up_m), -len_ * 0.5 - 0.12)
		"cockpit": at = Vector3(cockpit.seat_x if cockpit != null else 0.0, target.roof_m() - float(cfg.roof_m), len_ * float(cfg.back_share))
	var b := target.global_transform.basis.orthonormalized()
	global_transform = Transform3D(b * Basis(Vector3.RIGHT, -deg_to_rad(float(cfg.tilt_deg))), target.global_position + b * at)
	fov = _base_fov + (juice.fov_add() if juice != null else 0.0)
	if juice != null and not UiTheme.reduced_motion:
		var m := target.model
		_roll = lerpf(_roll, juice.roll_deg(m.speed(), wrapf(m.heading - _prev_heading, -PI, PI) / maxf(dt, 0.0001)), 1.0 - exp(-dt / 0.12))
		rotate_object_local(Vector3(0, 0, 1), -deg_to_rad(_roll * 0.6))
	_prev_heading = target.model.heading
	if cockpit != null:
		cockpit.tick(target, dt, _dash.shown + 0.001, {"tyre_set": tyre_set, "tyre_road": tyre_road, "replay": in_replay})
	if not _ready_pose:
		_ready_pose = true
		reset_physics_interpolation()


## [eye, aim] behind a car at `car` looking along `yaw`. frac = speed / top speed. pull 0 is the usual spot; 1 is
## closer, higher and looking straight at the car (something was in the way).
## fast: 0..1 of the sense of speed, which drops the camera by drop_m and pulls it back by fast_back_m.
static func pose(car: Vector3, yaw: float, frac: float, pull: float, c: Dictionary, fast: float = 0.0, sense: Dictionary = {}) -> Array[Vector3]:
	var fwd := Vector3(sin(yaw), 0.0, -cos(yaw))
	var back := float(c.get("back_m", 11.0)) * (1.0 - pull * float(c.get("pull_back", 0.6)))
	var height := float(c.get("height_m", 6.5)) * (1.0 + float(c.get("height_gain_at_top", 0.0)) * frac) + pull * float(c.get("pull_up_m", 8.0))
	if fast > 0.0:
		back += float(sense.get("back_m", 0.0)) * fast * (1.0 - pull)
		height -= float(sense.get("drop_m", 0.0)) * fast * (1.0 - pull)
	var ahead := lerpf(float(c.get("look_ahead_min_m", 8.0)), float(c.get("look_ahead_max_m", 11.0)), frac) * (1.0 - pull)
	var aim := car + fwd * ahead + Vector3.UP * lerpf(float(c.get("aim_up_m", -1.2)), CAR_EYE_M, pull)
	return [car - fwd * back + Vector3.UP * height, aim]


## Whether nothing solid is between the eye and the car. solid(p: Vector2) -> the top of what stands at p.
static func sees(eye: Vector3, car: Vector3, solid: Callable, _c: Dictionary = {}) -> bool:
	var at := car + Vector3.UP * CAR_EYE_M
	for i in range(1, SIGHT_STEPS + 1):
		var q := at.lerp(eye, float(i) / SIGHT_STEPS)
		if float(solid.call(Vector2(q.x, q.z))) > q.y:
			return false
	return true


## The least pull at which the car is in sight.
static func pull_for(car: Vector3, yaw: float, frac: float, c: Dictionary, solid: Callable) -> float:
	for step: float in PULLS:
		if sees(pose(car, yaw, frac, step, c)[0], car, solid):
			return step
	return 1.0


## The eye, lifted to min_clear_m above the ground under it.
static func clear_of_ground(eye: Vector3, ground: Callable, c: Dictionary) -> Vector3:
	eye.y = maxf(eye.y, float(ground.call(Vector2(eye.x, eye.z))) + float(c.get("min_clear_m", 2.5)))
	return eye


func _physics_process(dt: float) -> void:
	if target == null:
		return
	if target != _dash_car:   # a new car (a replay switching): no catching up from the last one
		_dash_car = target
		_dash = SpeedGauge.Lag.new()
	_dash.follow(target.model.speed() * 3.6, dt)
	if rides():
		if target != _seat:
			_take_seat()
		_ride(dt)
		return
	var m := target.model
	var spd := m.speed()
	var frac := clampf(spd / maxf(float(cfg.get("look_ref_mps", 60.0)), 1.0), 0.0, 1.0)   # by real speed, so a slow car looks no further
	var track: Track = target.sim.track

	# Camera yaw: travel direction, nudged toward where the nose points (yaw into drift).
	var vel_angle := atan2(m.vel.x, -m.vel.y) if spd > 2.0 else m.heading
	var want_yaw := vel_angle + wrapf(m.heading - vel_angle, -PI, PI) * float(cfg.get("drift_yaw_blend", 0.25))
	var car_pos := Vector3(m.pos.x, target.position.y, m.pos.y)
	if not _ready_pose:
		_yaw = want_yaw
	else:
		_yaw = lerp_angle(_yaw, want_yaw, 1.0 - exp(-dt / maxf(float(cfg.get("lag_s", 0.15)), 0.001)))
	var want_pull := pull_for(car_pos, _yaw, frac, cfg, track.solid_top) if track != null else 0.0
	if not _ready_pose:
		_pull = want_pull
		_ready_pose = true
	else:
		_pull = lerpf(_pull, want_pull, 1.0 - exp(-dt / (PULL_IN_S if want_pull > _pull else PULL_OUT_S)))

	var sense: Dictionary = juice.sense if juice != null and not juice.reduced_motion else {}
	var fast := 0.0 if sense.is_empty() else Juice.speed_amount(spd, float(sense.fov_from_mps), float(sense.fov_full_mps))
	var p := pose(car_pos, _yaw, frac, _pull, cfg, fast, sense)
	global_position = clear_of_ground(p[0], track.camera_floor, cfg) if track != null else p[0]
	look_at(p[1], Vector3.UP)
	# ENV-07: a slight roll into corners (max 3 degrees, off with Reduced motion) and the boost / combo FOV pulses
	if juice != null:
		var yaw_rate := wrapf(m.heading - _prev_heading, -PI, PI) / maxf(dt, 0.0001)
		var k := 1.0 - exp(-dt / maxf(float(Config.feedback.get("juice", {}).get("roll_smooth_s", 0.12)), 0.01))
		_roll = lerpf(_roll, juice.roll_deg(spd, yaw_rate), k)
		rotate_object_local(Vector3(0, 0, 1), -deg_to_rad(_roll))
		fov = _base_fov + juice.fov_add()
	_prev_heading = m.heading


# --- SYS-05 camera shake (impact, boost). Respects the setting and reduced motion; no allocation. ---

var _shake_amp := 0.0
var _shake_left := 0.0
var _shake_dur := 0.0
var _shake_t := 0.0
var _kick_offset := Vector2.ZERO
var _kick_vel := Vector2.ZERO
var _kick_fov := 0.0


func shake(amp: float, dur: float) -> void:
	if not bool(Prefs.get_s("camera_shake")) or UiTheme.reduced_motion:
		return
	var cap := float(Config.feedback.get("camera_shake_max_m", 0.6))
	_shake_amp = minf(maxf(_shake_amp * (_shake_left / maxf(_shake_dur, 0.001)), amp), cap)
	_shake_dur = dur
	_shake_left = dur


## Directional camera kick on heavy impacts (respects camera_shake and reduced_motion).
func kick(dir_2d: Vector2, strength: float) -> void:
	if not bool(Prefs.get_s("camera_shake")) or UiTheme.reduced_motion or strength <= 0.0:
		return
	var d := dir_2d.normalized() if dir_2d.length_squared() > 0.0001 else Vector2(0.0, -1.0)
	var yaw := target.model.heading if target != null else _yaw
	var fwd := Vector2(sin(yaw), -cos(yaw))
	var right := Vector2(-fwd.y, fwd.x)
	var local_x := clampf(d.dot(right), -1.0, 1.0)
	var local_f := clampf(d.dot(fwd), -1.0, 1.0)
	var amp := clampf(strength, 0.0, 1.0)
	_kick_vel += Vector2(local_x * 4.5, -absf(local_f) * 3.0 - 1.2) * amp
	_kick_fov = minf(_kick_fov + 3.2 * amp, 5.0)


## The light tremble of high speed, 0 when off.
func _rumble() -> float:
	if target == null or juice == null or juice.sense.is_empty() or juice.reduced_motion or not bool(Prefs.get_s("camera_shake")):
		return 0.0
	var s: Dictionary = juice.sense
	return float(s.shake_m) * Juice.speed_amount(juice.speed_mps * 3.6, float(s.shake_from_kmh), float(s.shake_full_kmh))


func _process(dt: float) -> void:
	# Decay directional camera kick smoothly via critically-damped spring.
	if _kick_offset.length_squared() > 0.00001 or _kick_vel.length_squared() > 0.00001:
		var k_stiff := 120.0
		var k_damp := 18.0
		_kick_vel += (-k_stiff * _kick_offset - k_damp * _kick_vel) * dt
		_kick_offset += _kick_vel * dt
		if _kick_offset.length_squared() < 0.00002 and _kick_vel.length_squared() < 0.0005:
			_kick_offset = Vector2.ZERO
			_kick_vel = Vector2.ZERO
	if _kick_fov > 0.001:
		_kick_fov = maxf(_kick_fov - 16.0 * dt, 0.0)
		fov = _base_fov + (juice.fov_add() if juice != null else 0.0) - _kick_fov
	var scale_s := float(cfg.get("shake_scale", 0.3))
	if _shake_left <= 0.0:
		var rumble := _rumble()
		if rumble > 0.0:
			_shake_t += dt
			h_offset = sin(_shake_t * 47.0) * rumble * 0.6 + _kick_offset.x * scale_s
			v_offset = cos(_shake_t * 67.0) * rumble + _kick_offset.y * scale_s
		elif _kick_offset != Vector2.ZERO:
			h_offset = _kick_offset.x * scale_s
			v_offset = _kick_offset.y * scale_s
		elif h_offset != 0.0 or v_offset != 0.0:
			h_offset = 0.0
			v_offset = 0.0
		return
	_shake_left -= dt
	_shake_t += dt
	# shake_scale: the offset is in metres, and this close to the car a metre covers far more of the screen
	var k := clampf(_shake_left / maxf(_shake_dur, 0.001), 0.0, 1.0) * scale_s
	h_offset = sin(_shake_t * 61.0) * _shake_amp * k + _kick_offset.x * scale_s
	v_offset = cos(_shake_t * 73.0) * _shake_amp * k + _kick_offset.y * scale_s
