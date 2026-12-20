class_name DriftScorer
extends RefCounted
## GDM-05 drift scoring. Points/tick = |beta|deg * speed * dt * combo.
## Combo +1 per 1.5 s of continuous drift (max x5). A new drift within 0.8 s of the
## last one keeps the combo. Wall hit, or no drift for 2 s, breaks the chain and banks points.

const EPS := 0.0001

var step_s := 1.5
var combo_max := 5
var link_gap_s := 0.8
var idle_break_s := 2.0
var dd_divisor := 20.0

var combo := 0
var pending := 0.0
var banked := 0.0
var drift_time := 0.0
var gap_time := 0.0

var _in_drift := false
var _chain_active := false
var _start_combo := 1


func configure(cfg: Dictionary) -> void:
	step_s = float(cfg.get("combo_step_s", step_s))
	combo_max = int(cfg.get("combo_max", combo_max))
	link_gap_s = float(cfg.get("link_gap_s", link_gap_s))
	idle_break_s = float(cfg.get("idle_break_s", idle_break_s))
	dd_divisor = float(cfg.get("dd_divisor", dd_divisor))


func reset() -> void:
	combo = 0
	pending = 0.0
	banked = 0.0
	drift_time = 0.0
	gap_time = 0.0
	_in_drift = false
	_chain_active = false
	_start_combo = 1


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
		drift_time += dt
		combo = mini(combo_max, _start_combo + int(floor((drift_time + EPS) / step_s)))
		var pts := absf(beta_deg) * speed * dt * combo
		pending += pts
		return pts
	_in_drift = false
	if _chain_active:
		gap_time += dt
		if gap_time >= idle_break_s:
			break_chain()
	return 0.0


func on_wall_hit() -> void:
	break_chain()


func break_chain() -> void:
	banked += pending
	pending = 0.0
	combo = 0
	drift_time = 0.0
	gap_time = 0.0
	_chain_active = false
	_in_drift = false


## Drift bonus DD = banked points / 20.
func dd_bonus() -> float:
	return banked / dd_divisor
