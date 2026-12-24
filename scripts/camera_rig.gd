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

var target: CarController
var cfg: Dictionary = {}
var juice: Juice                # ENV-07: boost zoom-out, combo punch and the roll into corners (null = none)
var _base_fov := 62.0
var _roll := 0.0
var _prev_heading := 0.0

var _yaw := 0.0
var _pull := 0.0
var _ready_pose := false


func _ready() -> void:
	current = true


func apply_config(c: Dictionary) -> void:
	cfg = c
	_base_fov = float(c.get("fov", 62.0))
	fov = _base_fov
	near = float(c.get("near", 0.3))
	far = float(c.get("far", 800.0))
	_ready_pose = false


## [eye, aim] behind a car at `car` looking along `yaw`. frac = speed / top speed. pull 0 is the usual spot; 1 is
## closer, higher and looking straight at the car (something was in the way).
static func pose(car: Vector3, yaw: float, frac: float, pull: float, c: Dictionary) -> Array[Vector3]:
	var fwd := Vector3(sin(yaw), 0.0, -cos(yaw))
	var back := float(c.get("back_m", 11.0)) * (1.0 - pull * float(c.get("pull_back", 0.6)))
	var height := float(c.get("height_m", 6.5)) * (1.0 + float(c.get("height_gain_at_top", 0.0)) * frac) + pull * float(c.get("pull_up_m", 8.0))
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
	var m := target.model
	var spd := m.speed()
	var frac := clampf(spd / maxf(m.top_speed, 1.0), 0.0, 1.0)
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

	var p := pose(car_pos, _yaw, frac, _pull, cfg)
	global_position = clear_of_ground(p[0], track.height_at, cfg) if track != null else p[0]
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


func shake(amp: float, dur: float) -> void:
	if not bool(Prefs.get_s("camera_shake")) or UiTheme.reduced_motion:
		return
	var cap := float(Config.feedback.get("camera_shake_max_m", 0.6))
	_shake_amp = minf(maxf(_shake_amp * (_shake_left / maxf(_shake_dur, 0.001)), amp), cap)
	_shake_dur = dur
	_shake_left = dur


func _process(dt: float) -> void:
	if _shake_left <= 0.0:
		if h_offset != 0.0 or v_offset != 0.0:
			h_offset = 0.0
			v_offset = 0.0
		return
	_shake_left -= dt
	_shake_t += dt
	# shake_scale: the offset is in metres, and this close to the car a metre covers far more of the screen
	var k := clampf(_shake_left / maxf(_shake_dur, 0.001), 0.0, 1.0) * float(cfg.get("shake_scale", 0.3))
	h_offset = sin(_shake_t * 61.0) * _shake_amp * k
	v_offset = cos(_shake_t * 73.0) * _shake_amp * k
