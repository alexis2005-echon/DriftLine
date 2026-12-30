class_name BodyMotion
extends RefCounted
## ENV-12 visual car motion: body roll, pitch and hit wobble on damped springs, plus the front wheel angle and wheel
## spin. Pure and visual only: it reads the car's motion and never writes it. Angles in radians.
## +roll leans left (the outside of a right turn), +pitch lifts the nose, +steer turns right, spin grows rolling forward.
## Values: data/feedback.json -> body_motion. Nothing is allocated per tick.

var roll := 0.0
var pitch := 0.0
var steer := 0.0
var spin := 0.0
var reduced := false   # Reduced motion: no roll, pitch or wobble; the wheels still turn and spin

var _roll_max := deg_to_rad(6.0)
var _pitch_max := deg_to_rad(3.0)
var _lat_ref := 35.0
var _long_ref := 14.0
var _boost_lift := 0.5
var _accel_s := 0.1
var _freq := 2.5
var _damping := 0.8
var _wobble := deg_to_rad(5.0)
var _wobble_freq := 4.0
var _wobble_damping := 0.22
var _kick_ref := 10.0
var _kick_min := 0.2
var _steer_max := deg_to_rad(28.0)
var _steer_s := 0.08
var _spin_max := 0.5
var _counter_from := deg_to_rad(6.0)
var _counter_full := deg_to_rad(11.0)
var _nose_dip := deg_to_rad(1.6)   # extra nose-down at full CarModel.nose_load, on top of the pitch the braking gives

var _a_lat := 0.0
var _a_long := 0.0
# each spring is (angle, angular velocity)
var _roll := Vector2.ZERO
var _pitch := Vector2.ZERO
var _wob_roll := Vector2.ZERO
var _wob_pitch := Vector2.ZERO


func configure(cfg: Dictionary) -> void:
	_roll_max = deg_to_rad(float(cfg.get("roll_max_deg", 6.0)))
	_pitch_max = deg_to_rad(float(cfg.get("pitch_max_deg", 3.0)))
	_lat_ref = maxf(float(cfg.get("lat_ref_mps2", _lat_ref)), 1.0)
	_long_ref = maxf(float(cfg.get("long_ref_mps2", _long_ref)), 1.0)
	_boost_lift = float(cfg.get("boost_lift", _boost_lift))
	_accel_s = float(cfg.get("accel_smooth_s", _accel_s))
	_freq = float(cfg.get("freq_hz", _freq))
	_damping = float(cfg.get("damping", _damping))
	_wobble = deg_to_rad(float(cfg.get("wobble_deg", 5.0)))
	_wobble_freq = float(cfg.get("wobble_freq_hz", _wobble_freq))
	_wobble_damping = float(cfg.get("wobble_damping", _wobble_damping))
	_kick_ref = maxf(float(cfg.get("kick_ref_mps", _kick_ref)), 0.1)
	_kick_min = float(cfg.get("kick_min", _kick_min))
	_steer_max = deg_to_rad(float(cfg.get("steer_max_deg", 28.0)))
	_steer_s = float(cfg.get("steer_smooth_s", _steer_s))
	_spin_max = float(cfg.get("spin_max_rad", _spin_max))
	_counter_from = deg_to_rad(float(cfg.get("counter_from_deg", 6.0)))
	_counter_full = deg_to_rad(float(cfg.get("counter_full_deg", 11.0)))
	_nose_dip = deg_to_rad(float(cfg.get("nose_dip_deg", 1.6)))


func reset() -> void:
	roll = 0.0
	pitch = 0.0
	steer = 0.0
	spin = 0.0
	_a_lat = 0.0
	_a_long = 0.0
	_roll = Vector2.ZERO
	_pitch = Vector2.ZERO
	_wob_roll = Vector2.ZERO
	_wob_pitch = Vector2.ZERO


## A hit: `dir` points from the car towards what it ran into (x = right, y = forward), `dv` is the speed lost there.
## The body's top carries on that way, then wobbles back.
func kick(dir: Vector2, dv: float) -> void:
	if reduced or dir.length_squared() < 0.0001:
		return
	var d := dir.normalized()
	var v := _wobble * TAU * _wobble_freq * 1.4 * clampf(dv / _kick_ref, _kick_min, 1.0)
	_wob_roll.y -= d.x * v
	_wob_pitch.y -= d.y * v


## `speed_fwd` m/s along the heading, `yaw_rate` rad/s (+ = turning right), `accel_long` m/s2 (+ = speeding up),
## `steer_in` -1..1. `slip` is the drift angle (CarModel.beta, + = moving right of the nose): past counter_from the front
## wheels leave the steering and point along the travel, which is counter-steer. `nose_load` (CarModel, 0..1) dips the nose further on the brake. dt <= 0 (paused) changes nothing.
func tick(speed_fwd: float, yaw_rate: float, accel_long: float, steer_in: float, boosting: bool, wheel_r: float, dt: float, slip: float = 0.0, nose_load: float = 0.0) -> void:
	if dt <= 0.0:
		return
	var wheels := lerpf(clampf(steer_in, -1.0, 1.0) * _steer_max, clampf(slip, -_steer_max, _steer_max), smoothstep(_counter_from, _counter_full, absf(slip)))
	steer = lerpf(steer, wheels, 1.0 - exp(-dt / maxf(_steer_s, 0.001)))
	# capped per tick, so fast wheels never seem to spin backwards
	spin = wrapf(spin + clampf(speed_fwd / maxf(wheel_r, 0.05) * dt, -_spin_max, _spin_max), -PI, PI)
	if reduced:
		roll = 0.0
		pitch = 0.0
		_roll = Vector2.ZERO
		_pitch = Vector2.ZERO
		_wob_roll = Vector2.ZERO
		_wob_pitch = Vector2.ZERO
		return
	# recorded poses change speed in steps and hits are one-tick spikes: cap, then smooth
	var k := 1.0 - exp(-dt / maxf(_accel_s, 0.001))
	_a_lat = lerpf(_a_lat, clampf(yaw_rate * speed_fwd, -3.0 * _lat_ref, 3.0 * _lat_ref), k)
	_a_long = lerpf(_a_long, clampf(accel_long, -3.0 * _long_ref, 3.0 * _long_ref), k)
	var lean := _roll_max * clampf(_a_lat / _lat_ref, -1.0, 1.0)
	var nose := _pitch_max * clampf(_a_long / _long_ref + (_boost_lift if boosting else 0.0), -1.0, 1.0) - _nose_dip * clampf(nose_load, 0.0, 1.0)
	_roll = _spring(_roll, lean, _freq, _damping, dt)
	_pitch = _spring(_pitch, nose, _freq, _damping, dt)
	_wob_roll = _spring(_wob_roll, 0.0, _wobble_freq, _wobble_damping, dt)
	_wob_pitch = _spring(_wob_pitch, 0.0, _wobble_freq, _wobble_damping, dt)
	roll = _roll.x + _wob_roll.x
	pitch = _pitch.x + _wob_pitch.x


## Damped spring, implicit Euler: stable at any dt. s = (value, velocity).
static func _spring(s: Vector2, target: float, freq: float, damping: float, dt: float) -> Vector2:
	var w := TAU * freq
	var v := (s.y + dt * w * w * (target - s.x)) / (1.0 + dt * 2.0 * damping * w + dt * dt * w * w)
	return Vector2(s.x + v * dt, v)
