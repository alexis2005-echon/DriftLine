class_name AirMotion
extends RefCounted
## The height of one car: on the ground it follows the road, and it takes off when the ground falls away faster than
## the car would fall. Used by VehicleSim (player, rivals, police) and, fed with recorded positions, by ghosts and
## replays, which store no height. Pure. Numbers: data/physics.json -> air.

const FOLLOW_MAX := 10.0   # m/s: a steeper step of the ground is not a climb rate to carry on with

var y := 0.0
var vz := 0.0
var airborne := false
var air_t := 0.0
var landed_s := 0.0        # > 0 only on the step that ends a flight: how long it was
var took_off := false      # true only on the step that starts one
var takeoff_pos := Vector2.ZERO
var rise := 0.0            # how much the ground went up in the last step (a wall face when large)

# 4-wheel ramp roll/pitch and landing quality (Most Wanted heavy-air feel)
var air_pitch := 0.0       # radians (+ = nose up, - = nose down)
var air_roll := 0.0        # radians (+ = roll left, - = roll right; can reach +/-PI on 2-wheel ramps)
var pitch_vel := 0.0       # rad/s
var roll_vel := 0.0        # rad/s
var landing_quality := ""  # "clean" | "sloppy" | "flipped" | "" (set on landing step)
var impact_vz := 0.0       # downward vertical speed on landing (m/s, positive)
var bounce_y := 0.0        # post-landing suspension bounce offset (m)
var bounce_vy := 0.0
var flipped := false       # landed on roof or side and cannot self-right

var _have := false
var _last := Vector2.ZERO
var _prev_roll := 0.0
var _prev_pitch := 0.0
var _prev_dh_lr := 0.0

static var _cfg: Dictionary = {}


static func config() -> Dictionary:
	if _cfg.is_empty():
		_cfg = JsonData.load_file("res://data/physics.json").air
	return _cfg


func reset() -> void:
	_have = false
	airborne = false
	vz = 0.0
	air_t = 0.0
	landed_s = 0.0
	took_off = false
	rise = 0.0
	air_pitch = 0.0
	air_roll = 0.0
	pitch_vel = 0.0
	roll_vel = 0.0
	landing_quality = ""
	impact_vz = 0.0
	bounce_y = 0.0
	bounce_vy = 0.0
	flipped = false
	_prev_roll = 0.0
	_prev_pitch = 0.0
	_prev_dh_lr = 0.0


## `can_fly`: false on natural ground, where the car only ever follows (RaisedRoads.launches).
## Optional `heading`, `half_l`, `half_w` enable 4-wheel ramp sampling for natural 2-wheel roll/pitch.
func step(ground: Callable, pos: Vector2, vel: Vector2, dt: float, can_fly := true, heading: float = 0.0, half_l: float = 0.0, half_w: float = 0.0) -> void:
	landed_s = 0.0
	took_off = false
	landing_quality = ""
	var cfg := config()
	var g := float(cfg.gravity_mps2)
	var h := float(ground.call(pos))
	var g_pitch := 0.0
	var g_roll := 0.0
	var dh_lr := 0.0
	var two_wheel_lift := 0.0
	if half_w > 0.05 and half_l > 0.05:
		var fwd := Vector2(sin(heading), -cos(heading))
		var right := Vector2(-fwd.y, fwd.x)
		var h_fl := float(ground.call(pos + fwd * half_l - right * half_w))
		var h_fr := float(ground.call(pos + fwd * half_l + right * half_w))
		var h_rl := float(ground.call(pos - fwd * half_l - right * half_w))
		var h_rr := float(ground.call(pos - fwd * half_l + right * half_w))
		var h_left := (h_fl + h_rl) * 0.5
		var h_right := (h_fr + h_rr) * 0.5
		var h_front := (h_fl + h_fr) * 0.5
		var h_rear := (h_rl + h_rr) * 0.5
		dh_lr = h_left - h_right   # > 0 means left wheels are higher (car tilts right, -roll)
		g_roll = clampf(atan2(-dh_lr, half_w * 2.0), -0.65, 0.65)
		g_pitch = clampf(atan2(h_front - h_rear, half_l * 2.0), -0.55, 0.55)
		var h_avg := (h_fl + h_fr + h_rl + h_rr) * 0.25
		# Two-wheel ramp: one side of the car is on the ramp while the other side is on flat ground.
		if absf(dh_lr) > 0.14:
			two_wheel_lift = absf(dh_lr)
			h = maxf(h, h_avg)
	_last = pos
	if not _have or dt <= 0.0:
		_have = true
		y = h
		vz = 0.0
		airborne = false
		rise = 0.0
		air_pitch = g_pitch
		air_roll = g_roll
		_prev_roll = g_roll
		_prev_pitch = g_pitch
		_prev_dh_lr = dh_lr
		return
	# Decay post-landing suspension bounce when grounded.
	if not airborne and (bounce_y > 0.001 or absf(bounce_vy) > 0.01):
		bounce_vy -= g * 1.4 * dt
		bounce_y += bounce_vy * dt
		if bounce_y <= 0.0:
			bounce_y = 0.0
			bounce_vy = -bounce_vy * 0.25 if absf(bounce_vy) > 0.8 else 0.0
	if not airborne:
		rise = h - y
		var roll_rate := (g_roll - _prev_roll) / dt
		var pitch_rate := (g_pitch - _prev_pitch) / dt
		var spd := vel.length()
		var launch_from_two_wheel := can_fly and two_wheel_lift > 0.18 and absf(_prev_dh_lr) > 0.14 and h < y - 0.02 and spd > 10.0
		if can_fly and (h < y + vz * dt - 0.5 * g * dt * dt - 0.005 or launch_from_two_wheel):
			# the ground falls away; only a real gap a moment ahead counts, so bumps never do
			var t := float(cfg.lookahead_s)
			var ahead_h := float(ground.call(pos + vel * t))
			if y + vz * t - 0.5 * g * t * t > ahead_h + float(cfg.gap_m) or launch_from_two_wheel:
				airborne = true
				took_off = true
				air_t = 0.0
				takeoff_pos = pos
				air_pitch = clampf(g_pitch, -0.4, 0.5)
				air_roll = clampf(g_roll, -0.65, 0.65)
				# Natural roll torque from 2-wheel ramp asymmetry + speed + approach angle.
				var spd_factor := clampf(spd / 28.0, 0.35, 1.8)
				var asym := clampf(-_prev_dh_lr / maxf(half_w * 2.0, 0.5), -1.0, 1.0)
				roll_vel = clampf(roll_rate * 0.45 + asym * 3.8 * spd_factor, -5.5, 5.5)
				pitch_vel = clampf(pitch_rate * 0.35 + g_pitch * 0.9 * spd_factor, -2.5, 2.5)
		if not airborne:
			vz = clampf((h - y) / dt, -FOLLOW_MAX, FOLLOW_MAX)
			y = h
			if not flipped:
				air_pitch = lerpf(air_pitch, g_pitch, clampf(14.0 * dt, 0.0, 1.0))
				air_roll = lerpf(air_roll, g_roll, clampf(14.0 * dt, 0.0, 1.0))
			_prev_roll = g_roll
			_prev_pitch = g_pitch
			_prev_dh_lr = dh_lr
			return
	rise = 0.0
	air_t += dt
	# Heavy air feel: slightly stronger gravity past apex and subtle nose-heavy pitch torque.
	var eff_g := g * (1.18 if vz < 0.0 else 1.0)
	y += vz * dt - 0.5 * eff_g * dt * dt
	vz -= eff_g * dt
	pitch_vel -= 0.65 * dt   # front-engine weight gently dips the nose over longer jumps
	pitch_vel *= maxf(1.0 - 0.45 * dt, 0.0)
	roll_vel *= maxf(1.0 - 0.35 * dt, 0.0)
	air_pitch = clampf(air_pitch + pitch_vel * dt, -PI * 0.65, PI * 0.65)
	air_roll = wrapf(air_roll + roll_vel * dt, -PI, PI)
	if y <= h:
		airborne = false
		landed_s = air_t
		impact_vz = maxf(-vz, 0.0)
		y = h
		vz = clampf((float(ground.call(pos + vel * 0.05)) - h) / 0.05, -FOLLOW_MAX, FOLLOW_MAX)
		# Classify landing: inverted (roof/side), sloppy (nose-first/crooked), or clean 4-wheel.
		var abs_r := absf(air_roll)
		var pitch_err := absf(air_pitch - g_pitch)
		if abs_r > deg_to_rad(68.0) or absf(air_pitch) > deg_to_rad(68.0):
			landing_quality = "flipped"
			flipped = true
			air_roll = PI if abs_r > deg_to_rad(125.0) else signf(air_roll) * PI * 0.5
		elif abs_r > deg_to_rad(14.0) or pitch_err > deg_to_rad(16.0) or air_pitch < -deg_to_rad(15.0):
			landing_quality = "sloppy"
			bounce_vy = clampf(impact_vz * 0.32, 1.2, 3.8)
			bounce_y = 0.02
			air_roll = g_roll
			air_pitch = g_pitch
		else:
			landing_quality = "clean"
			air_roll = g_roll
			air_pitch = g_pitch
		roll_vel = 0.0
		pitch_vel = 0.0
		_prev_roll = g_roll
		_prev_pitch = g_pitch
		_prev_dh_lr = dh_lr


## For a ghost or a recording: positions only. A jump of the position (a respawn, a seek) starts over.
func follow(ground: Callable, pos: Vector2, dt: float, raised: RaisedRoads = null) -> void:
	if not _have or dt <= 0.0 or pos.distance_to(_last) > maxf(200.0 * dt, 8.0):
		reset()
		step(ground, pos, Vector2.ZERO, 0.0)
		return
	var vel := (pos - _last) / dt
	step(ground, pos, vel, dt, raised != null and raised.launches(pos, vel))
