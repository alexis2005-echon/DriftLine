class_name DriftScorer
extends RefCounted
## GDM-05 drift scoring. Points/tick = |beta|deg * speed * dt * combo * angle_factor(beta).
## Small angles earn little and build the combo slowly (the same factor paces the combo timer).
## Combo +1 per 1.5 s of continuous drift (max x5). A new drift within 0.8 s of the
## last one keeps the combo. Wall hit, or no drift for 2 s, breaks the chain and banks points.

const EPS := 0.0001

var step_s := 1.5
var combo_max := 5
var link_gap_s := 0.8
var idle_break_s := 2.0
var dd_divisor := 20.0
var angle_low_deg := 5.5
var angle_full_deg := 20.0
var angle_low_factor := 0.15

var combo := 0
var pending := 0.0
var banked := 0.0
var drift_time := 0.0
var gap_time := 0.0

var best_chain := 0.0      # SYS-07: most points in one chain, highest combo, longest time held at the top combo
var max_combo := 0
var best_hold_s := 0.0

var _hold_s := 0.0
var _in_drift := false
var _chain_active := false
var _start_combo := 1


func configure(cfg: Dictionary) -> void:
	step_s = float(cfg.get("combo_step_s", step_s))
	combo_max = int(cfg.get("combo_max", combo_max))
	link_gap_s = float(cfg.get("link_gap_s", link_gap_s))
	idle_break_s = float(cfg.get("idle_break_s", idle_break_s))
	dd_divisor = float(cfg.get("dd_divisor", dd_divisor))
	angle_low_deg = float(cfg.get("angle_low_deg", angle_low_deg))
	angle_full_deg = float(cfg.get("angle_full_deg", angle_full_deg))
	angle_low_factor = float(cfg.get("angle_low_factor", angle_low_factor))


func reset() -> void:
	combo = 0
	pending = 0.0
	banked = 0.0
	best_chain = 0.0
	max_combo = 0
	best_hold_s = 0.0
	_hold_s = 0.0
	drift_time = 0.0
	gap_time = 0.0
	_in_drift = false
	_chain_active = false
	_start_combo = 1


## Smooth ramp from angle_low_factor at angle_low_deg to 1 at angle_full_deg.
func angle_factor(beta_deg: float) -> float:
	return lerpf(angle_low_factor, 1.0, smoothstep(angle_low_deg, angle_full_deg, absf(beta_deg)))


## Strength of smoke, skid marks and the drift haptic: 0 until the slide is visible, then `low` rising to 1.
static func fx_strength(beta_deg: float, drifting: bool, cfg: Dictionary) -> float:
	var a := absf(beta_deg)
	var from := float(cfg.get("min_deg", 9.0))
	if not drifting or a < from:
		return 0.0
	return lerpf(float(cfg.get("low", 0.5)), 1.0, clampf(inverse_lerp(from, float(cfg.get("full_deg", 30.0)), a), 0.0, 1.0))


## Returns the points earned this tick.
func tick(beta_deg: float, speed: float, drifting: bool, dt: float) -> float:
	if drifting:
		if not _in_drift:
			_in_drift = true
			drift_time = 0.0
			if _chain_active and gap_time < link_gap_s:
				_start_combo = maxi(combo, 1)
			else:
				_start_combo = 1
			_chain_active = true
		gap_time = 0.0
		var factor := angle_factor(beta_deg)
		drift_time += dt * factor
		combo = mini(combo_max, _start_combo + int(floor((drift_time + EPS) / step_s)))
		var pts := absf(beta_deg) * speed * dt * combo * factor
		pending += pts
		max_combo = maxi(max_combo, combo)
		_hold_s = _hold_s + dt if combo >= combo_max else 0.0
		best_hold_s = maxf(best_hold_s, _hold_s)
		return pts
	_in_drift = false
	_hold_s = 0.0
	if _chain_active:
		gap_time += dt
		if gap_time >= idle_break_s:
			break_chain()
	return 0.0


func on_wall_hit() -> void:
	break_chain()


func break_chain() -> void:
	banked += pending
	best_chain = maxf(best_chain, pending)
	_hold_s = 0.0
	pending = 0.0
	combo = 0
	drift_time = 0.0
	gap_time = 0.0
	_chain_active = false
	_in_drift = false


## Drift bonus DD = banked points / 20.
func dd_bonus() -> float:
	return banked / dd_divisor
