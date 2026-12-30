class_name Speedbreaker
extends RefCounted
## NFS:MW-style slow-motion ability, strictly for single-player story mode.
## Limited meter (0..1) drains on real time while active and refills through driving (faster when drifting).

var meter := 1.0
var active := false
var blend := 0.0   # eased 0..1 for the vignette and the audio filter
var blend_s := 0.35
var _cooldown := 0.0

var slow_scale := 0.38
var drain_per_s := 0.18
var min_activate := 0.15
var refill_base_per_s := 0.075
var drift_refill_mult := 1.5
var cooldown_s := 0.35
var steer_boost := 1.22


func configure(cfg: Dictionary) -> void:
	if cfg.is_empty():
		return
	slow_scale = float(cfg.get("time_scale", slow_scale))
	drain_per_s = float(cfg.get("drain_per_s", drain_per_s))
	min_activate = float(cfg.get("min_activate", min_activate))
	refill_base_per_s = float(cfg.get("refill_base_per_s", refill_base_per_s))
	drift_refill_mult = float(cfg.get("drift_refill_mult", drift_refill_mult))
	cooldown_s = float(cfg.get("cooldown_s", cooldown_s))
	steer_boost = float(cfg.get("steer_boost", steer_boost))


func reset() -> void:
	meter = 1.0
	active = false
	blend = 0.0
	_cooldown = 0.0


func toggle() -> bool:
	if active:
		deactivate()
		return false
	if _cooldown > 0.0 or meter < min_activate:
		return false
	active = true
	return true


func deactivate() -> void:
	if active:
		active = false
		_cooldown = cooldown_s


func tick(real_dt: float, speed_mps: float, top_speed_mps: float, drifting: bool) -> void:
	_cooldown = maxf(_cooldown - real_dt, 0.0)
	blend = move_toward(blend, 1.0 if active else 0.0, real_dt / maxf(blend_s, 0.01))
	if active:
		meter = maxf(meter - drain_per_s * real_dt, 0.0)
		if meter <= 0.0:
			deactivate()
	else:
		var spd_ratio := clampf(speed_mps / maxf(top_speed_mps, 1.0), 0.0, 1.0)
		var rate := refill_base_per_s * spd_ratio * (drift_refill_mult if drifting else 1.0)
		meter = minf(meter + rate * real_dt, 1.0)


func time_scale() -> float:
	return slow_scale if active else 1.0


func steer_mult() -> float:
	return steer_boost if active else 1.0
