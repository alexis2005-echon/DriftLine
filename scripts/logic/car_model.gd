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
var handling := 1.0
var steer_strength := 0.85     # the player's setting; everyone else keeps the value of physics.json
var steer_rise := 3.4
var steer_rate := 0.0         # > 0: wheel and tilt, already analog: the wheel follows the input this fast both ways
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
var slip_in_start := 0.25     # share of slip_in when the handbrake comes on; all of it after slip_in_ramp
var slip_in_ramp := 0.3
var slip_out_start := 0.3     # the same for slip_out after it is let go
var slip_out_ramp := 0.3
var hill := 0.0               # + = uphill: top speed and thrust shrink by this share (set by VehicleSim)
var damage := 0.0             # the same for a damaged car (CarHealth, set by VehicleSim)
var _hb_on := false
var _hb_t := 1.0e9            # seconds since the handbrake came on or was let go
var handbrake_min := 6.0
var straight_brake := 4.0
var straight_rad := deg_to_rad(2.0)
var overspeed_decay := 6.0
var roll_back := 7.0       # m/s2: the least a car thrown backwards pushes with to stop rolling
var brake_power := 12.0     # the player's brake button
var brake_turn := 0.0       # extra share of turn while braking (CarSetup brake balance)
var reverse_speed := 5.0
var reverse_accel := 4.0
var min_slip_speed := 1.0
var boost_top_mult := 1.12
var boost_thrust := 6.0
var boost_slow_mps := 11.111  # nitrous pushes only boost_slow_share as hard under this
var boost_slow_share := 0.5
var gearbox := Gearbox.new()
var _nitrous_cfg: Dictionary = {}
var _boost_stat := 1.0
var slip_top := 0.0        # GDM-19 tow and slingshot: extra share of top speed and thrust; only the player's are ever set
var slip_push := 0.0
var grip_mult := 1.0       # weather and leaf piles, on top of the surface's mu
var _last_side := 0.0

# Brake-first handling (physics.json brake / drift). The three read-only values below are set by step() only;
# visuals, sound and haptics read them.
var nose_load := 0.0        # 0..1 weight on the front axle: rises while braking, falls over nose_fall_s after
var understeering := 0.0    # 0..1 the handbrake at a speed the tyres cannot turn: the car washes wide
var oversteer_warn := 0.0   # 0..1 the tail is stepping out; 1 = about 0.25 s from the spin
var nose_rise_s := 0.12
var nose_fall_s := 0.4
var nose_turn := 0.12       # share of grip turn rate that full nose load adds
var brake_mu_floor := 0.7   # the brake works at clamp(mu, this, 1) of its rate
var trail_min := 14.0       # trail braking slides above this speed ...
var trail_full := 22.0      # ... fully from this one
var trail_steer_min := 0.7
var trail_rad := deg_to_rad(14.0)
var trail_cap := deg_to_rad(20.0)
var trail_k := 3.0          # brake_turn (CarSetup brake balance) widens or narrows the slide by 1 + trail_k * brake_turn
var trail_slip := 0.6       # share of slip_in a trail slide opens at
var trail_turn := 1.2       # release_turn while trail braking
var sweet_frac := 0.7       # the handbrake turns the car crisply up to this share of top speed ...
var sweet_nose := 0.3       # ... and this much more with full nose load
var over_span := 0.35       # past the sweet speed the turn fades out over this share of top speed
var eff_min := 0.5          # share of the drift turn rate left at the end of that fade
var drift_ay := 80.0        # m/s2: the most sideways pull a drift gives
var under_drag := 1.5       # extra drift drag at full understeer
var hold_ok_s := 0.6        # a handbrake held longer than this, steering into the slide, starts to oversteer
var over_ramp_s := 0.9
var over_fall_s := 0.35
var over_ratio := 1.9       # slip the oversteer opens towards, in drift_rad
var over_collapse := 0.85   # share of the drift turn lost at full oversteer
var over_drag := 3.0
var spin_at := 0.7          # _over past this cannot be caught
var warn_from := 0.42
var spin_out := 0.35        # slip_out share while spinning
var sustain_out := 0.25     # slip_out share while a slide is held on the throttle
var sustain_rad := deg_to_rad(20.0)
var sustain_turn := 1.0
var sustain_drag := 0.5
var counter_gain := 1.0
var exit_s := 0.8
var exit_snap := 0.5
var exit_thrust := 0.15
var bog_thrust := 0.25
var flick_window := 0.6
var flick_s := 0.45
var flick_bonus := 0.5
var _over := 0.0
var _spun := false
var _entry_clean := false
var _exit := 0.0            # +1 clean hookup after a handbrake from the sweet spot, -1 bog after a spin; fades to 0
var _flick := 0.0
var _flick_arm := 0.0
var _flick_side := 0.0
var _thrust_mult := 1.0


func configure(car: CarStats, physics: Dictionary) -> void:
	var v := car.physics_values(physics)
	var a: Dictionary = physics.get("accel", {})
	var d: Dictionary = physics.get("drift", {})
	var br: Dictionary = physics.get("brake", {})
	brake_power = car.brake_mps2 if car.brake_mps2 > 0.0 else float(br.get("decel_mps2", brake_power))
	reverse_speed = float(br.get("reverse_mps", reverse_speed))
	reverse_accel = float(br.get("reverse_accel_mps2", reverse_accel))
	top_speed = float(v.top_speed)
	accel = float(v.accel)
	overspeed_decay = float(a.get("overspeed_decay_mps2", overspeed_decay))
	roll_back = float(a.get("roll_back_mps2", roll_back))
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
	slip_in_start = float(d.get("slip_in_start", slip_in_start))
	slip_in_ramp = float(d.get("slip_in_ramp_s", slip_in_ramp))
	slip_out_start = float(d.get("slip_out_start", slip_out_start))
	slip_out_ramp = float(d.get("slip_out_ramp_s", slip_out_ramp))
	handbrake_min = float(d.get("handbrake_min_mps", 6.0))
	straight_brake = float(d.get("handbrake_straight_mps2", 4.0))
	straight_rad = deg_to_rad(float(d.get("handbrake_straight_deg", 2.0)))
	min_slip_speed = float(d.get("min_slip_speed", min_slip_speed))
	nose_rise_s = float(br.get("nose_rise_s", nose_rise_s))
	nose_fall_s = float(br.get("nose_fall_s", nose_fall_s))
	nose_turn = float(br.get("nose_turn", nose_turn))
	brake_mu_floor = float(br.get("mu_floor", brake_mu_floor))
	trail_min = float(br.get("trail_min_mps", trail_min))
	trail_full = float(br.get("trail_full_mps", trail_full))
	trail_steer_min = float(br.get("trail_steer_min", trail_steer_min))
	trail_rad = deg_to_rad(float(br.get("trail_deg", 14.0)))
	trail_cap = deg_to_rad(float(br.get("trail_cap_deg", 20.0)))
	trail_k = float(br.get("trail_turn_k", trail_k))
	trail_slip = float(br.get("trail_slip", trail_slip))
	trail_turn = float(br.get("trail_turn", trail_turn))
	sweet_frac = float(d.get("sweet_frac", sweet_frac))
	sweet_nose = float(d.get("sweet_nose", sweet_nose))
	over_span = float(d.get("over_span", over_span))
	eff_min = float(d.get("eff_min", eff_min))
	drift_ay = float(d.get("drift_ay_mps2", drift_ay))
	under_drag = float(d.get("under_drag", under_drag))
	hold_ok_s = float(d.get("hold_ok_s", hold_ok_s))
	over_ramp_s = float(d.get("over_ramp_s", over_ramp_s))
	over_fall_s = float(d.get("over_fall_s", over_fall_s))
	over_ratio = float(d.get("over_deg_ratio", over_ratio))
	over_collapse = float(d.get("over_collapse", over_collapse))
	over_drag = float(d.get("over_drag", over_drag))
	spin_at = float(d.get("spin_at", spin_at))
	warn_from = float(d.get("warn_from", warn_from))
	spin_out = float(d.get("spin_out", spin_out))
	sustain_out = float(d.get("sustain_out", sustain_out))
	sustain_rad = deg_to_rad(float(d.get("sustain_deg", 20.0)))
	sustain_turn = float(d.get("sustain_turn", sustain_turn))
	sustain_drag = float(d.get("sustain_drag", sustain_drag))
	counter_gain = float(d.get("counter_gain", counter_gain))
	exit_s = float(d.get("exit_s", exit_s))
	exit_snap = float(d.get("exit_snap", exit_snap))
	exit_thrust = float(d.get("exit_thrust", exit_thrust))
	bog_thrust = float(d.get("bog_thrust", bog_thrust))
	flick_window = float(d.get("flick_window_s", flick_window))
	flick_s = float(d.get("flick_s", flick_s))
	flick_bonus = float(d.get("flick_bonus", flick_bonus))
	# drift grip: a loose car (Powerhouse) slides wider and swings slower, a grippy one is tighter and quicker
	var ratio := float(v.grip_drift) / maxf(float(d.get("grip_drift", 4.5)), 0.1)
	var span: Array = d.get("drift_grip_span", [0.92, 1.1])
	var angle := 1.0 / clampf(ratio, float(span[0]), float(span[1]))
	var feel := sqrt(maxf(ratio, 0.1))
	drift_rad = deg_to_rad(float(d.get("drift_deg", 38.0)) * angle)
	hold_rad = deg_to_rad(float(d.get("drift_hold_deg", 11.0)) * angle)
	slip_in = float(d.get("slip_in_per_s", 4.5)) * feel
	slip_out = float(d.get("slip_out_per_s", 5.0)) * feel
	var tyre: Dictionary = physics.get("tyres", {}).get("type_info", {}).get(car.tyre_type, {})
	drift_rad *= float(tyre.get("angle", 1.0))
	hold_rad *= float(tyre.get("angle", 1.0))
	slip_in *= float(tyre.get("slip_in", 1.0))
	gearbox.configure(physics.get("gearbox", {}), physics.get("turbo", {}), car.gearbox_tier, car.turbo_tier, car.is_electric())
	_nitrous_cfg = physics.get("nitrous", {})
	_boost_stat = float(v.boost_thrust)
	set_nitrous(car.nitrous_tier)


## The push of a Nitrous part of this tier (0 = none); VehicleSim also calls it for a lent one.
func set_nitrous(tier: int) -> void:
	if _nitrous_cfg.is_empty():
		return
	boost_top_mult = float(_nitrous_cfg.top_mult[tier])
	boost_thrust = float(_nitrous_cfg.thrust_mps2[tier]) * _boost_stat
	boost_slow_mps = float(_nitrous_cfg.slow_mps)
	boost_slow_share = float(_nitrous_cfg.slow_share)


func reset(p: Vector2, h: float) -> void:
	pos = p
	heading = h
	vel = Vector2.ZERO
	beta = 0.0
	steer = 0.0
	drifting = false
	slip_top = 0.0
	slip_push = 0.0
	_last_side = 0.0
	hill = 0.0
	damage = 0.0
	_hb_on = false
	_hb_t = 1.0e9
	nose_load = 0.0
	understeering = 0.0
	oversteer_warn = 0.0
	_over = 0.0
	_spun = false
	_entry_clean = false
	_exit = 0.0
	_flick = 0.0
	_flick_arm = 0.0
	_flick_side = 0.0
	_thrust_mult = 1.0
	gearbox.reset()


## The share of a slip rate that acts `t` seconds after the handbrake changed: from `start` up to 1 over `ramp` seconds.
static func ramped(t: float, start: float, ramp: float) -> float:
	return 1.0 if ramp <= 0.0 else lerpf(start, 1.0, clampf(t / ramp, 0.0, 1.0))


func speed() -> float:
	return vel.length()


func slip_deg() -> float:
	return rad_to_deg(beta)


## Fastest turn (rad/s) that steering alone gives at this speed. `load`: nose_load, the front axle bites harder while braking.
func grip_rate(spd: float, mu: float, load: float = 0.0) -> float:
	return steer_strength * minf(grip_yaw_max, grip_lateral * mu / maxf(spd, 0.1)) * minf(1.0, spd / low_speed) * handling * (1.0 + nose_turn * load)


## Speed up to which the handbrake turns the car crisply: more with weight on the nose (braked first).
func sweet_speed(load: float = 0.0) -> float:
	return top_speed * sweet_frac * (1.0 + sweet_nose * load)


## Share of the drift turn that is left at speed `v`: 1 up to the sweet speed, eff_min a fade-span above it.
func drift_eff(v: float, load: float = 0.0) -> float:
	return 1.0 - (1.0 - eff_min) * clampf((v - sweet_speed(load)) / maxf(over_span * top_speed, 0.1), 0.0, 1.0)


## Turn (rad/s) of a full drift. Without a speed (v < 0) the rate of a drift in the sweet spot; with one, a car that is too
## fast turns less (understeers), and the sideways pull never passes drift_ay.
func drift_rate(mu: float, v: float = -1.0, load: float = 0.0) -> float:
	var r := drift_turn * handling * mu
	if v < 0.0:
		return r
	return minf(r * drift_eff(v, load), drift_ay * mu / maxf(v, 1.0))


## The share of a requested brake that works on this grip (mu with weather and tyres): a loose road needs an earlier brake.
func brake_grip(mu: float) -> float:
	return clampf(mu, brake_mu_floor, 1.0)


## input: -1..1 (the arrows give -1, 0 or 1). throttle 0..1. brake_decel: m/s^2. reverse: the player's brake is held, so a
## car that has stopped backs up.
func step(input: float, handbrake: bool, throttle: float, brake_decel: float, boosting: bool, surface: Dictionary, dt: float, reverse: bool = false) -> void:
	var mu := float(surface.get("mu", 1.0)) * grip_mult
	var braking := brake_decel > 0.0
	if braking:
		nose_load = minf(nose_load + dt / maxf(nose_rise_s, 0.01), 1.0)
	else:
		nose_load = maxf(nose_load - dt / maxf(nose_fall_s, 0.01), 0.0)
	var pressing := absf(input) > absf(steer) and input * steer >= 0.0
	steer = move_toward(steer, input, (steer_rate if steer_rate > 0.0 else steer_rise * steer_strength if pressing else steer_return) * dt)
	if input != 0.0:
		_last_side = signf(input)
	# a flick: a wheel held one way on the brake, then snapped the other way
	_flick = maxf(_flick - dt / maxf(flick_s, 0.01), 0.0)
	_flick_arm = maxf(_flick_arm - dt, 0.0)
	if _flick_arm > 0.0 and input * _flick_side < 0.0 and nose_load > 0.1:
		_flick = 1.0
		_flick_arm = 0.0
	elif absf(steer) > 0.35 and input * steer > 0.0 and nose_load > 0.3:
		_flick_side = signf(steer)
		_flick_arm = flick_window

	var v := vel.length()
	var fwd := Vector2(sin(heading), -cos(heading))
	if reverse and (v <= min_slip_speed or vel.dot(fwd) < 0.0):
		_reverse(fwd, mu, dt)
		return
	if v > min_slip_speed and vel.dot(fwd) < 0.0:
		_roll_back(fwd, throttle, brake_decel, dt)
		return
	var a := atan2(vel.x, -vel.y) if v > min_slip_speed else heading
	var b := wrapf(heading - a, -PI, PI)

	# Slip and direction of travel.
	var turn := drift_rate(mu, v, nose_load)
	var pulled := handbrake and v > handbrake_min
	if pulled != _hb_on:
		_hb_on = pulled
		_hb_t = 0.0
		if pulled:
			_entry_clean = v <= sweet_speed(nose_load) * 1.05
		elif _entry_clean and not _spun and _over < spin_at * 0.5:
			_exit = 1.0
	_hb_t += dt
	var under_t := 0.0
	var trail_on := false
	var sustain := false
	var flick_k := 1.0 + flick_bonus * _flick
	if pulled:
		# held too long, steering into the slide: the tail steps out, and past spin_at nothing catches it
		var into := steer * b >= 0.0
		var push := smoothstep(0.5, 0.9, absf(steer)) if into else 0.0
		if _spun:
			_over = minf(_over + dt / over_ramp_s, 1.0)
		elif _hb_t > hold_ok_s and push > 0.0:
			_over = minf(_over + push * dt / over_ramp_s, 1.0)
		else:
			_over = maxf(_over - dt / over_fall_s, 0.0)
		if _over >= spin_at:
			_spun = true
		if _over > 0.3:
			_entry_clean = false
		var os := smoothstep(0.0, 1.0, _over)
		var base := steer * drift_rad if input != 0.0 else _last_side * hold_rad
		if _spun:
			base = signf(b if absf(b) > 0.01 else _last_side) * drift_rad
		b += (base * lerpf(1.0, over_ratio, os) - b) * (1.0 - exp(-slip_in * ramped(_hb_t, slip_in_start, slip_in_ramp) * flick_k * dt))
		var sin_ref := sin(drift_rad)
		var sb := signf(b) * sin(minf(absf(b), drift_rad))
		a += turn * sb / sin_ref * (1.0 - over_collapse * os) * dt
		under_t = (1.0 - drift_eff(v, nose_load)) / maxf(1.0 - eff_min, 0.01) * clampf(absf(sb) / sin_ref, 0.0, 1.0)
		var fade := clampf((v - handbrake_min) / maxf(drag_full_speed - handbrake_min, 0.1), 0.0, 1.0)
		v -= drift_drag * absf(sin(b)) / drift_drag_ref * fade * (1.0 + under_drag * understeering + over_drag * os) * dt
		if absf(b) > deg_to_rad(float(surface.get("drift_enter_deg", 5.5))):
			drifting = true
	else:
		if not _spun:
			_over = maxf(_over - dt / over_fall_s, 0.0)
		var enter := deg_to_rad(float(surface.get("drift_enter_deg", 5.5)))
		var trail := 0.0
		var trail_b := 0.0
		if braking and not _spun and absf(steer) >= trail_steer_min and v > trail_min:
			trail = clampf((v - trail_min) / maxf(trail_full - trail_min, 0.1), 0.0, 1.0) * nose_load
			trail_b = signf(steer) * minf(trail_rad * trail * clampf(1.0 + trail_k * brake_turn, 0.5, 1.5), trail_cap)
		var out := slip_out * ramped(_hb_t, slip_out_start, slip_out_ramp)
		var rel := release_turn
		var target := 0.0
		if trail > 0.0:
			trail_on = true
			rel = trail_turn
		elif _spun:
			out *= spin_out
		else:
			sustain = drifting and throttle > 0.5 and absf(steer) > 0.3 and steer * b > 0.0
			if sustain:
				out *= sustain_out
				rel = sustain_turn
				target = signf(b) * minf(absf(b), sustain_rad)
			elif _exit > 0.0:
				out *= 1.0 + exit_snap * _exit
		out *= 1.0 + counter_gain * clampf(-steer * signf(b), 0.0, 1.0)
		if trail_on:
			b += (trail_b - b) * (1.0 - exp(-slip_in * trail_slip * flick_k * dt))
		else:
			b += (target - b) * (1.0 - exp(-out * dt))
		a += (steer * grip_rate(v, mu, nose_load) * (1.0 + (brake_turn if braking else 0.0)) + rel * turn * sin(b)) * dt
		if sustain:
			var fade2 := clampf((v - handbrake_min) / maxf(drag_full_speed - handbrake_min, 0.1), 0.0, 1.0)
			v -= drift_drag * absf(sin(b)) / drift_drag_ref * fade2 * sustain_drag * dt
		if (trail_on or sustain) and absf(b) > enter:
			drifting = true
		elif absf(b) < deg_to_rad(float(surface.get("drift_exit_deg", 3.5))):
			drifting = false
			if _spun:
				_spun = false
				_over = 0.0
				_exit = -1.0
	if handbrake and absf(b) < straight_rad:
		v = maxf(v - straight_brake * dt, 0.0)
	understeering += (under_t - understeering) * (1.0 - exp(-8.0 * dt))
	oversteer_warn = 1.0 if _spun else smoothstep(warn_from, spin_at, _over)
	_exit = move_toward(_exit, 0.0, dt / maxf(exit_s, 0.01))
	_thrust_mult = 1.0 + (exit_thrust * _exit if _exit > 0.0 else bog_thrust * _exit)

	v = _drive(v, throttle, brake_decel * brake_grip(mu), boosting, dt)
	heading = a + b
	beta = -b if v > min_slip_speed else 0.0
	vel = Vector2(sin(a), -cos(a)) * v
	pos += vel * dt


## Engine thrust by gear and revs against drag that grows with speed squared and cancels it at top speed, then the brake.
func _drive(v: float, throttle: float, brake_decel: float, boosting: bool, dt: float) -> float:
	var top_mult := boost_top_mult if boosting else 1.0
	var gear_mult := gearbox.tick(clampf(v / maxf(top_speed, 0.1), 0.0, 1.0), throttle, drifting, brake_decel > 0.0, dt)
	var thrust := accel * throttle * gear_mult
	if boosting:
		thrust += boost_thrust * (boost_slow_share if v < boost_slow_mps else 1.0)
	thrust *= _thrust_mult   # clean hookup out of a handbrake from the sweet spot, bog after a spin
	if throttle > 0.0:   # GDM-19: the higher top speed (never the product), the thrusts add
		top_mult = maxf(top_mult, 1.0 + slip_top)
		thrust += slip_push * throttle
	var slope := (1.0 - hill) * (1.0 - damage)
	var top := top_speed * top_mult * slope
	thrust *= slope
	var frac := v / top
	thrust -= accel * gearbox.top_push() * slope * frac * frac
	var was := v
	v = maxf(v + thrust * dt, 0.0)
	if v > top:   # nitrous and the tow push up to the top speed and no further; above it the car only slows
		v = maxf(top, minf(v, was) - overspeed_decay * dt)
	return maxf(v - brake_decel * dt, 0.0) if brake_decel > 0.0 else v


## What the engine adds (m/s2) at speed v after drag, in the gear that speed calls for. For things that move the car themselves.
func pull_at(v: float) -> float:
	var frac := v / maxf(top_speed, 0.1)
	var g := gearbox.gear_for(frac)
	var start := gearbox.ends[g - 1] if g > 0 else 0.0
	var t := clampf((frac - start) / (gearbox.ends[g] - start), 0.0, 1.0)
	var revs := t if g == 0 else lerpf(gearbox.shift_rpm, 1.0, t)
	return maxf(accel * (gearbox.thrust_mult * gearbox.factors[g] * gearbox.torque(revs) - gearbox.top_push() * frac * frac), 0.0)


## Backing up on the brake: an arrow turns the car the way it would with a real wheel, so the nose swings the other way.
func _reverse(fwd: Vector2, mu: float, dt: float) -> void:
	drifting = false
	gearbox.reset()
	var right := Vector2(-fwd.y, fwd.x)
	var v_l := vel.dot(right)
	v_l -= v_l * minf(slip_out * dt, 1.0)
	var v_f := vel.dot(fwd)
	v_f = move_toward(v_f, -reverse_speed, (brake_power if v_f > 0.0 or v_f < -reverse_speed else reverse_accel) * dt)
	heading -= steer * grip_rate(absf(v_f), mu) * dt * (1.0 if v_f < 0.0 else 0.0)
	fwd = Vector2(sin(heading), -cos(heading))
	vel = fwd * v_f + Vector2(-fwd.y, fwd.x) * v_l
	beta = atan2(v_l, v_f) if vel.length() > min_slip_speed else 0.0
	pos += vel * dt


## Thrown backwards by a hit: the nose stays where it is while the car stops and pulls away again.
func _roll_back(fwd: Vector2, throttle: float, brake_decel: float, dt: float) -> void:
	drifting = false
	var right := Vector2(-fwd.y, fwd.x)
	var v_l := vel.dot(right)
	v_l -= v_l * minf(slip_out * dt, 1.0)
	var v_f := minf(vel.dot(fwd) + (maxf(accel, roll_back) * throttle + brake_decel) * dt, 0.0)
	vel = fwd * v_f + right * v_l
	beta = atan2(v_l, v_f)
	pos += vel * dt
