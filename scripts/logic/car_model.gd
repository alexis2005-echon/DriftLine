class_name CarModel
extends RefCounted
## GDM-02 / GDM-05 arcade vehicle model on the ground plane. Pure (no nodes), fixed dt, allocates nothing per tick.
## Plane coords: Vector2(x, z). heading h: fwd = (sin h, -cos h), right = (cos h, sin h).
## Node3D rotation.y = -h. Positive steer turns right. beta = atan2(v_l, v_f)
## (negative beta = nose turned right of travel).
## The car travels in direction a and its nose points b past it (heading = a + b, beta = -b). Steering alone turns a as far
## as the tyres grip; only the handbrake opens the slip b, and the slip is what turns the car hard.

var pos := Vector2.ZERO
var heading := 0.0
var vel := Vector2.ZERO
var beta := 0.0
var steer := 0.0               # the wheel, following the input at steer_rise / steer_return
var drifting := false

var top_speed := 27.0
var accel := 12.0
var accel_power := 1.0
var handling := 1.0
var steer_strength := 0.85     # the player's setting; everyone else keeps the value of physics.json
var steer_rise := 3.4
var steer_return := 6.0
var grip_lateral := 13.5
var grip_yaw_max := 1.7
var low_speed := 6.0
var drift_rad := deg_to_rad(38.0)
var hold_rad := deg_to_rad(11.0)
var drift_turn := 1.55
var drift_drag := 11.0
var drift_drag_ref := 0.6
var drag_full_speed := 14.0    # below this the drag fades, to nothing at handbrake_min: a held drift never stops the car
var slip_in := 4.5
var slip_out := 5.0
var release_turn := 0.6
var handbrake_min := 6.0
var straight_brake := 4.0
var straight_rad := deg_to_rad(2.0)
var overspeed_decay := 6.0
var min_slip_speed := 1.0
var boost_top_mult := 1.12
var boost_thrust := 6.0
var slip_strength := 0.0   # GDM-19 tow, 0..1; only the player's is ever set
var slip_top_mult := 1.08
var slip_thrust := 3.0
var _last_side := 0.0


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
	steer_strength = float(d.get("steer_strength", 0.85))
	steer_rise = float(d.get("steer_rise_per_s", 3.4))
	steer_return = float(d.get("steer_return_per_s", 6.0))
	grip_lateral = float(d.get("grip_lateral_mps2", 13.5))
	grip_yaw_max = float(d.get("grip_yaw_max", 1.7))
	low_speed = float(d.get("low_speed_mps", 6.0))
	drift_turn = float(d.get("drift_turn_rate", 1.55))
	drift_drag = float(d.get("drift_drag", 11.0))
	drift_drag_ref = float(d.get("drift_drag_ref", 0.6))
	drag_full_speed = float(d.get("drift_drag_full_mps", 14.0))
	release_turn = float(d.get("release_turn", 0.6))
	handbrake_min = float(d.get("handbrake_min_mps", 6.0))
	straight_brake = float(d.get("handbrake_straight_mps2", 4.0))
	straight_rad = deg_to_rad(float(d.get("handbrake_straight_deg", 2.0)))
	min_slip_speed = float(d.get("min_slip_speed", min_slip_speed))
	# drift grip: a loose car (Powerhouse) slides wider and swings slower, a grippy one is tighter and quicker
	var ratio := float(v.grip_drift) / maxf(float(d.get("grip_drift", 4.5)), 0.1)
	var span: Array = d.get("drift_grip_span", [0.92, 1.1])
	var angle := 1.0 / clampf(ratio, float(span[0]), float(span[1]))
	var feel := sqrt(maxf(ratio, 0.1))
	drift_rad = deg_to_rad(float(d.get("drift_deg", 38.0)) * angle)
	hold_rad = deg_to_rad(float(d.get("drift_hold_deg", 11.0)) * angle)
	slip_in = float(d.get("slip_in_per_s", 4.5)) * feel
	slip_out = float(d.get("slip_out_per_s", 5.0)) * feel
	boost_top_mult = float(b.get("top_speed_mult", boost_top_mult))
	boost_thrust = float(b.get("thrust_mps2", 6.0)) * float(v.boost_thrust)
	var sl: Dictionary = physics.get("slipstream", {})
	slip_top_mult = float(sl.get("top_speed_mult", slip_top_mult))
	slip_thrust = float(sl.get("thrust_mps2", slip_thrust))


func reset(p: Vector2, h: float) -> void:
	pos = p
	heading = h
	vel = Vector2.ZERO
	beta = 0.0
	steer = 0.0
	drifting = false
	slip_strength = 0.0
	_last_side = 0.0


func speed() -> float:
	return vel.length()


func slip_deg() -> float:
	return rad_to_deg(beta)


## Fastest speed (m/s) at which the tyres alone follow a bend of this curvature, at full steering.
func grip_speed(kappa: float, mu: float) -> float:
	return sqrt(grip_lateral * mu * handling * steer_strength / maxf(absf(kappa), 0.0001))


## input: -1..1 (the arrows give -1, 0 or 1). throttle 0..1. brake_decel: m/s^2, never set for the player.
func step(input: float, handbrake: bool, throttle: float, brake_decel: float, boosting: bool, surface: Dictionary, dt: float) -> void:
	var mu := float(surface.get("mu", 1.0))
	var pressing := absf(input) > absf(steer) and input * steer >= 0.0
	steer = move_toward(steer, input, (steer_rise * steer_strength if pressing else steer_return) * dt)
	if input != 0.0:
		_last_side = signf(input)

	var v := vel.length()
	var fwd := Vector2(sin(heading), -cos(heading))
	if v > min_slip_speed and vel.dot(fwd) < 0.0:
		_roll_back(fwd, throttle, brake_decel, dt)
		return
	var a := atan2(vel.x, -vel.y) if v > min_slip_speed else heading
	var b := wrapf(heading - a, -PI, PI)

	# Slip and direction of travel.
	var turn := drift_turn * handling * mu
	if handbrake and v > handbrake_min:
		var want := steer * drift_rad if input != 0.0 else _last_side * hold_rad
		b += (want - b) * (1.0 - exp(-slip_in * dt))
		a += turn * sin(b) / sin(drift_rad) * dt
		var fade := clampf((v - handbrake_min) / maxf(drag_full_speed - handbrake_min, 0.1), 0.0, 1.0)
		v -= drift_drag * absf(sin(b)) / drift_drag_ref * fade * dt
		if absf(b) > deg_to_rad(float(surface.get("drift_enter_deg", 5.5))):
			drifting = true
	else:
		b -= b * (1.0 - exp(-slip_out * dt))
		var grip := minf(grip_yaw_max, grip_lateral * mu / maxf(v, 0.1)) * minf(1.0, v / low_speed)
		a += (steer * steer_strength * grip * handling + release_turn * turn * sin(b)) * dt
		if absf(b) < deg_to_rad(float(surface.get("drift_exit_deg", 3.5))):
			drifting = false
	if handbrake and absf(b) < straight_rad:
		v = maxf(v - straight_brake * dt, 0.0)

	v = _drive(v, throttle, brake_decel, boosting, dt)
	heading = a + b
	beta = -b if v > min_slip_speed else 0.0
	vel = Vector2(sin(a), -cos(a)) * v
	pos += vel * dt


## Thrust tapering toward top speed (drag is folded into the taper), then the brake.
func _drive(v: float, throttle: float, brake_decel: float, boosting: bool, dt: float) -> float:
	var top_mult := boost_top_mult if boosting else 1.0
	var thrust := accel * throttle + (boost_thrust if boosting else 0.0)
	if slip_strength > 0.0 and throttle > 0.0:   # GDM-19: the higher top speed (never the product), the thrusts add
		top_mult = maxf(top_mult, 1.0 + (slip_top_mult - 1.0) * slip_strength)
		thrust += slip_thrust * slip_strength * throttle
	var top := top_speed * top_mult
	var frac := clampf(v / top, 0.0, 1.0)
	v += thrust * (1.0 - (frac if accel_power == 1.0 else pow(frac, accel_power))) * dt
	if v > top:
		v = maxf(top, v - overspeed_decay * dt)
	return maxf(v - brake_decel * dt, 0.0) if brake_decel > 0.0 else v


## Thrown backwards by a hit: the nose stays where it is while the car stops and pulls away again.
func _roll_back(fwd: Vector2, throttle: float, brake_decel: float, dt: float) -> void:
	drifting = false
	var right := Vector2(-fwd.y, fwd.x)
	var v_l := vel.dot(right)
	v_l -= v_l * minf(slip_out * dt, 1.0)
	var v_f := minf(vel.dot(fwd) + (accel * throttle + brake_decel) * dt, 0.0)
	vel = fwd * v_f + right * v_l
	beta = atan2(v_l, v_f)
	pos += vel * dt
