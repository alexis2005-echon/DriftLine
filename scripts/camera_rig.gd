class_name CameraRig
extends Camera3D
## GDM-01 high tilted follow camera. FOV 42, ~36 m behind, ~48 m above, 0.15 s lag,
## +10% height at top speed, aim point 4-10 m ahead of the car, slight yaw into drift.

var target: CarController
var cfg: Dictionary = {}

var _pos := Vector3.ZERO
var _yaw := 0.0
var _ready_pose := false


func _ready() -> void:
	current = true


func apply_config(c: Dictionary) -> void:
	cfg = c
	fov = float(c.get("fov", 42.0))
	near = float(c.get("near", 1.0))
	far = float(c.get("far", 800.0))
	_ready_pose = false


func _physics_process(dt: float) -> void:
	if target == null:
		return
	var m := target.model
	var spd := m.speed()
	var top := maxf(m.top_speed, 1.0)
	var frac := clampf(spd / top, 0.0, 1.0)

	# Camera yaw: travel direction, nudged toward where the nose points (yaw into drift).
	var vel_angle := atan2(m.vel.x, -m.vel.y) if spd > 2.0 else m.heading
	var want_yaw := vel_angle + wrapf(m.heading - vel_angle, -PI, PI) * float(cfg.get("drift_yaw_blend", 0.25))

	var back := float(cfg.get("back_m", 36.0))
	var height := float(cfg.get("height_m", 48.0)) * (1.0 + float(cfg.get("height_gain_at_top", 0.10)) * frac)
	var fwd := Vector3(sin(want_yaw), 0.0, -cos(want_yaw))
	var car_pos := Vector3(m.pos.x, target.position.y, m.pos.y)
	var want_pos := car_pos - fwd * back + Vector3.UP * height

	if not _ready_pose:
		_pos = want_pos
		_yaw = want_yaw
		_ready_pose = true
	else:
		var a := 1.0 - exp(-dt / maxf(float(cfg.get("lag_s", 0.15)), 0.001))
		_pos = _pos.lerp(want_pos, a)
		_yaw = lerp_angle(_yaw, want_yaw, a)

	var ahead := lerpf(float(cfg.get("look_ahead_min_m", 4.0)), float(cfg.get("look_ahead_max_m", 10.0)), frac)
	var cam_fwd := Vector3(sin(_yaw), 0.0, -cos(_yaw))
	var aim := car_pos + cam_fwd * ahead
	global_position = _pos
	look_at(aim, Vector3.UP)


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
	var k := clampf(_shake_left / maxf(_shake_dur, 0.001), 0.0, 1.0)
	h_offset = sin(_shake_t * 61.0) * _shake_amp * k
	v_offset = cos(_shake_t * 73.0) * _shake_amp * k
