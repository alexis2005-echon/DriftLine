class_name Slipstream
extends RefCounted
## GDM-19: the tow behind a lead car. Pure (no nodes), no per-tick allocations. Numbers: data/physics.json -> slipstream.
## Following charges it and helps a little; pulling out with a full charge gives the slingshot, once per wait_s. The
## director asks in_tow() for each lead, then tick() once, and hands top_bonus() and push() to CarModel.

var strength := 0.0        # the charge, 0..1
var sling := 0.0           # the slingshot, eased 0..1 in and out
var _hold := 0.0
var _sling_left := 0.0
var _wait := 0.0

var min_m := 4.0
var max_m := 12.0
var side_m := 1.2
var cos_angle := cos(deg_to_rad(25.0))
var min_speed := 18.0
var lead_min_speed := 12.0
var fill_s := 1.5
var hold_s := 0.15
var fade_s := 0.8
var tow_top := 0.03
var tow_push := 1.0
var sling_top := 0.05
var sling_push := 4.0
var sling_s := 1.2
var sling_in_s := 0.2
var sling_out_s := 0.45
var wait_s := 4.0


func configure(cfg: Dictionary) -> void:
	min_m = float(cfg.get("min_m", min_m))
	max_m = float(cfg.get("max_m", max_m))
	side_m = float(cfg.get("side_m", side_m))
	cos_angle = cos(deg_to_rad(float(cfg.get("angle_deg", 25.0))))
	min_speed = float(cfg.get("min_speed_mps", min_speed))
	lead_min_speed = float(cfg.get("lead_min_speed_mps", lead_min_speed))
	fill_s = float(cfg.get("fill_s", fill_s))
	hold_s = float(cfg.get("hold_s", hold_s))
	fade_s = float(cfg.get("fade_s", fade_s))
	tow_top = float(cfg.get("tow_top", tow_top))
	tow_push = float(cfg.get("tow_push_mps2", tow_push))
	sling_top = float(cfg.get("sling_top", sling_top))
	sling_push = float(cfg.get("sling_push_mps2", sling_push))
	sling_s = float(cfg.get("sling_s", sling_s))
	sling_in_s = float(cfg.get("sling_in_s", sling_in_s))
	sling_out_s = float(cfg.get("sling_out_s", sling_out_s))
	wait_s = float(cfg.get("wait_s", wait_s))


## Whether a follower is in this lead's tow. Uses travel directions, so a lead that drifts still tows.
func in_tow(pos: Vector2, vel: Vector2, lead_pos: Vector2, lead_vel: Vector2) -> bool:
	var spd := vel.length()
	var lead_spd := lead_vel.length()
	if spd < min_speed or lead_spd < lead_min_speed or lead_spd <= 0.0 or spd <= 0.0:
		return false
	var dir := lead_vel / lead_spd
	var rel := lead_pos - pos
	var behind := rel.dot(dir)
	return behind >= min_m and behind <= max_m and absf(rel.cross(dir)) <= side_m and vel.dot(dir) >= cos_angle * spd


## Advances one step. True on the step the slingshot fires.
func tick(towed: bool, dt: float, charging: bool = true) -> bool:
	var fired := false
	_wait = maxf(_wait - dt, 0.0)
	if _sling_left > 0.0:
		_sling_left -= dt
		sling = move_toward(sling, 1.0, dt / maxf(sling_in_s, 0.001))
	else:
		sling = move_toward(sling, 0.0, dt / maxf(sling_out_s, 0.001))
	if towed and _wait <= 0.0:
		_hold = hold_s
		if charging:
			strength = minf(strength + dt / maxf(fill_s, 0.001), 1.0)
	elif _hold > 0.0:
		_hold -= dt
	elif strength >= 1.0:
		strength = 0.0
		_sling_left = sling_s
		_wait = wait_s
		fired = true
	else:
		strength = maxf(strength - dt / maxf(fade_s, 0.001), 0.0)
	return fired


func eased() -> float:
	return smoothstep(0.0, 1.0, sling)


## Extra top speed as a share of the car's own (0.05 = 5%).
func top_bonus() -> float:
	return maxf(tow_top * strength, sling_top * eased())


## Extra thrust in m/s2.
func push() -> float:
	return maxf(tow_push * strength, sling_push * eased())


func reset() -> void:
	strength = 0.0
	sling = 0.0
	_hold = 0.0
	_sling_left = 0.0
