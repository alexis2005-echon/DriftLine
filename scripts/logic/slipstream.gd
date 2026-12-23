class_name Slipstream
extends RefCounted
## GDM-19: the tow behind a lead car. Pure (no nodes), no per-tick allocations. Numbers: data/physics.json → slipstream.
## The director asks in_tow() for each lead, then tick() once; CarModel turns the strength into speed.

var strength := 0.0
var _hold := 0.0

var min_m := 5.0
var max_m := 20.0
var side_m := 1.8
var cos_angle := cos(deg_to_rad(25.0))
var min_speed := 15.0
var lead_min_speed := 12.0
var fill_s := 0.6
var hold_s := 0.5
var fade_s := 0.8
var lines_above := 0.8
var lines_alpha := 0.5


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
	lines_above = float(cfg.get("lines_above", lines_above))
	lines_alpha = float(cfg.get("lines_alpha", lines_alpha))


## Whether a follower is in this lead's tow. Uses travel directions, so a drifting car still counts.
func in_tow(pos: Vector2, vel: Vector2, lead_pos: Vector2, lead_vel: Vector2) -> bool:
	var spd := vel.length()
	var lead_spd := lead_vel.length()
	if spd < min_speed or lead_spd < lead_min_speed or lead_spd <= 0.0 or spd <= 0.0:
		return false
	var dir := lead_vel / lead_spd
	var rel := lead_pos - pos
	var behind := rel.dot(dir)
	return behind >= min_m and behind <= max_m and absf(rel.cross(dir)) <= side_m and vel.dot(dir) >= cos_angle * spd


## Advances the strength one step and returns it (0..1).
func tick(towed: bool, dt: float) -> float:
	if towed:
		_hold = hold_s
		strength = minf(strength + dt / maxf(fill_s, 0.001), 1.0)
	elif _hold > 0.0:
		_hold -= dt
	else:
		strength = maxf(strength - dt / maxf(fade_s, 0.001), 0.0)
	return strength


func reset() -> void:
	strength = 0.0
	_hold = 0.0
