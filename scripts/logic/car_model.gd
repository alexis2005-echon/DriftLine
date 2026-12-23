class_name CarModel
extends RefCounted
## GDM-02 / GDM-05 arcade vehicle model on the ground plane. Pure (no nodes), fixed dt.
## Plane coords: Vector2(x, z). heading h: fwd = (sin h, -cos h), right = (cos h, sin h).
## Node3D rotation.y = -h. Positive steer turns right. beta = atan2(v_l, v_f)
## (negative beta = nose turned right of travel).

var pos := Vector2.ZERO
var heading := 0.0
var vel := Vector2.ZERO
var beta := 0.0
var drifting := false

var top_speed := 27.0
var accel := 12.0
var accel_power := 1.0
var handling := 1.0
var grip_high := 8.0
var grip_drift := 4.5
var transfer := 0.7
var enter_min_steer := 0.3     # below this a correction never starts a drift
var release_steer := 0.1       # under this the wheel counts as released
var release_grip_mult := 1.3   # a released drift straightens a little faster
var yaw_rate_max := 3.6
var yaw_low_speed_ref := 6.0
var yaw_high_speed_cut := 0.35
var assist_rad := deg_to_rad(55.0)
var assist_gain := 4.0
var overspeed_decay := 6.0
var min_slip_speed := 1.0
var boost_top_mult := 1.12
var boost_thrust := 6.0
var slip_strength := 0.0   # GDM-19 tow, 0..1; only the player's is ever set
var slip_top_mult := 1.08
var slip_thrust := 3.0


func configure(car: CarStats, physics: Dictionary) -> void:
	var v := car.physics_values(physics)
	var a: Dictionary = physics.get("accel", {})
	var d: Dictionary = physics.get("drift", {})
	var b: Dictionary = physics.get("boost", {})
	top_speed = float(v.top_speed)
	accel = float(v.accel)
	accel_power = float(v.accel_power)
	overspeed_decay = float(a.get("overspeed_decay_mps2", overspeed_decay))
	handling = float(v.handling)
	grip_high = float(v.grip_high)
	grip_drift = float(v.grip_drift)
	transfer = float(d.get("lateral_to_forward", transfer))
	yaw_rate_max = float(d.get("yaw_rate_max", yaw_rate_max))
	yaw_low_speed_ref = float(d.get("yaw_low_speed_ref", yaw_low_speed_ref))
	yaw_high_speed_cut = float(d.get("yaw_high_speed_cut", yaw_high_speed_cut))
	assist_rad = deg_to_rad(float(d.get("assist_deg", 55.0)))
	assist_gain = float(d.get("assist_gain", assist_gain))
	min_slip_speed = float(d.get("min_slip_speed", min_slip_speed))
	enter_min_steer = float(d.get("enter_min_steer", enter_min_steer))
	release_steer = float(d.get("release_steer", release_steer))
	release_grip_mult = float(d.get("release_grip_mult", release_grip_mult))
	boost_top_mult = float(b.get("top_speed_mult", boost_top_mult))
	boost_thrust = float(b.get("thrust_mps2", boost_thrust)) * float(v.boost_thrust)
	var sl: Dictionary = physics.get("slipstream", {})
	slip_top_mult = float(sl.get("top_speed_mult", slip_top_mult))
	slip_thrust = float(sl.get("thrust_mps2", slip_thrust))


func reset(p: Vector2, h: float) -> void:
	pos = p
	heading = h
	vel = Vector2.ZERO
	beta = 0.0
	drifting = false
	slip_strength = 0.0


func speed() -> float:
	return vel.length()


func slip_deg() -> float:
	return rad_to_deg(beta)


func steer_rate(spd: float) -> float:
	return yaw_rate_max * minf(1.0, spd / yaw_low_speed_ref) * (1.0 - yaw_high_speed_cut * clampf(spd / top_speed, 0.0, 1.0))


func step(steer: float, throttle: float, brake_decel: float, boosting: bool, surface: Dictionary, dt: float) -> void:
	var mu := float(surface.get("mu", 1.0))
	var enter_rad := deg_to_rad(float(surface.get("drift_enter_deg", 5.5)))
	var exit_rad := deg_to_rad(float(surface.get("drift_exit_deg", 3.5)))

	var fwd := Vector2(sin(heading), -cos(heading))
	var right := Vector2(cos(heading), sin(heading))
	var spd := vel.length()
	beta = atan2(vel.dot(right), vel.dot(fwd)) if spd > min_slip_speed else 0.0
	var ab := absf(beta)

	# Drift state with hysteresis.
	if drifting:
		if ab < exit_rad:
			drifting = false
	elif ab > enter_rad and absf(steer) >= enter_min_steer:
		drifting = true

	# Yaw: omega = s * steerRate(speed) * handling, plus drift assist beyond the cap.
	var omega := steer * steer_rate(spd) * handling
	if ab > assist_rad:
		omega += signf(beta) * assist_gain * (ab - assist_rad)
	heading += omega * dt

	fwd = Vector2(sin(heading), -cos(heading))
	right = Vector2(cos(heading), sin(heading))
	var v_f := vel.dot(fwd)
	var v_l := vel.dot(right)

	# Lateral grip kills sideways speed; part of it is returned as forward speed.
	var grip := (grip_drift if drifting else grip_high) * mu
	if drifting and absf(steer) < release_steer:
		grip *= release_grip_mult
	var speed_before := Vector2(v_f, v_l).length()
	v_l -= v_l * minf(grip * dt, 1.0)
	# Hand back a fraction of the speed that killing v_l cost (never adds energy).
	v_f += (speed_before - Vector2(v_f, v_l).length()) * transfer

	# Longitudinal: taper toward top speed (drag folded into the taper).
	var top_mult := boost_top_mult if boosting else 1.0
	var thrust := accel * throttle + (boost_thrust if boosting else 0.0)
	if slip_strength > 0.0 and throttle > 0.0:   # GDM-19: the higher top speed (never the product), the thrusts add
		top_mult = maxf(top_mult, 1.0 + (slip_top_mult - 1.0) * slip_strength)
		thrust += slip_thrust * slip_strength * throttle
	var top := top_speed * top_mult
	var frac := clampf(v_f / top, 0.0, 1.0)
	v_f += thrust * (1.0 - (frac if accel_power == 1.0 else pow(frac, accel_power))) * dt
	if v_f > top:
		v_f = maxf(top, v_f - overspeed_decay * dt)
	v_f = maxf(v_f - brake_decel * dt, 0.0) if brake_decel > 0.0 else v_f

	vel = fwd * v_f + right * v_l
	pos += vel * dt
