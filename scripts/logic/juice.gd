class_name Juice
extends RefCounted
## ENV-07 game-feel timers: hit-stop (40 ms on a wall hit or bump), boost zoom-out (0.1 s), slow-motion (0.3 s on a
## combo of x4 or more), camera punch, and the camera roll into corners (max 3 degrees). Pure logic: the director asks
## it what to do each frame. Reduced motion switches all of it off (sparks and tags are not part of this class).
## Config: data/feedback.json "juice". All timers run on real time, so slow-motion and hit-stop cannot stretch themselves.

var cfg: Dictionary = {}
var reduced_motion := false
var time_effects := true    # SYS-08: a ranked race has no hit-stop and no slow motion, for everybody
var hitstop_left := 0.0
var slowmo_left := 0.0
var zoom_left := 0.0
var punch_left := 0.0
var speed_mps := 0.0        # the player's speed, for the wider view
var sense: Dictionary = {}   # feedback.json "speed_sense"
var sling := 0.0            # GDM-19: the slingshot, already eased 0..1
var dark := 0.0             # GDM-15: driving without headlights, already eased 0..1
var _last_combo := 0


func configure(juice_cfg: Dictionary) -> void:
	cfg = juice_cfg
	reset()


func reset() -> void:
	hitstop_left = 0.0
	slowmo_left = 0.0
	zoom_left = 0.0
	punch_left = 0.0
	sling = 0.0
	dark = 0.0
	_last_combo = 0
	speed_mps = 0.0


## 0..1 of a sense-of-speed effect at v, between two speeds, eased at both ends.
static func speed_amount(v: float, from: float, full: float) -> float:
	return smoothstep(from, maxf(full, from + 0.1), v)


## Wall hit or car bump: freeze the sim for dur_s (defaults to hitstop_s).
func on_impact(dur_s: float = -1.0) -> void:
	if not reduced_motion:
		var d := float(cfg.get("hitstop_s", 0.04)) if dur_s < 0.0 else dur_s
		if d > 0.0:
			hitstop_left = maxf(hitstop_left, d)


func on_boost_start() -> void:
	if not reduced_motion:
		zoom_left = float(cfg.get("zoom_s", 0.1))


## Call every frame with the current combo. Fires slow-motion and a camera punch once when the combo reaches the
## threshold (x4); returns true on the frame it fires (the crowd cheers then, on maps that have one).
func on_combo(combo: int) -> bool:
	var fired := false
	var at := int(cfg.get("slowmo_combo", 4))
	if combo >= at and _last_combo < at:
		fired = true
		if not reduced_motion:
			slowmo_left = float(cfg.get("slowmo_s", 0.3))
			punch_left = float(cfg.get("punch_s", 0.25))
	_last_combo = combo
	return fired


## Advance with REAL elapsed seconds (not game time).
func tick(real_dt: float) -> void:
	hitstop_left = maxf(hitstop_left - real_dt, 0.0)
	slowmo_left = maxf(slowmo_left - real_dt, 0.0)
	zoom_left = maxf(zoom_left - real_dt, 0.0)
	punch_left = maxf(punch_left - real_dt, 0.0)


func hitstop_active() -> bool:
	return hitstop_left > 0.0 and not reduced_motion and time_effects


func time_scale() -> float:
	return float(cfg.get("slowmo_scale", 0.35)) if slowmo_left > 0.0 and not reduced_motion and time_effects else 1.0


## Extra field of view (degrees) from the boost zoom-out (wider) and the combo punch (tighter): one smooth pulse each.
func fov_add() -> float:
	if reduced_motion:
		return 0.0
	var add := float(cfg.get("sling_fov", 7.0)) * sling + float(cfg.get("dark_fov", -4.0)) * dark
	if not sense.is_empty():
		add += float(sense.fov_max_deg) * speed_amount(speed_mps, float(sense.fov_from_mps), float(sense.fov_full_mps))
	var zs := float(cfg.get("zoom_s", 0.1))
	if zoom_left > 0.0:
		add += float(cfg.get("zoom_fov", 4.0)) * sin(PI * (1.0 - zoom_left / maxf(zs, 0.001)))
	var ps := float(cfg.get("punch_s", 0.25))
	if punch_left > 0.0:
		add += float(cfg.get("punch_fov", -3.0)) * sin(PI * (1.0 - punch_left / maxf(ps, 0.001)))
	return add


## Camera roll in degrees from the lateral acceleration (speed x yaw rate, m/s^2); smooth and capped at roll_max_deg.
func roll_deg(speed: float, yaw_rate: float) -> float:
	if reduced_motion:
		return 0.0
	var a := speed * yaw_rate
	var k := clampf(a / float(cfg.get("roll_accel_ref", 28.0)), -1.0, 1.0)
	return k * float(cfg.get("roll_max_deg", 3.0))
