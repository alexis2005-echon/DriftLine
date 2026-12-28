class_name Tandem
extends RefCounted
## Big Rework page 11: tandem drift scoring. Points while the lead car drifts, for distance, angle and line; a corner's
## points count once the lead grips again, and a touch loses that corner. Pure. Numbers: data/modes.json -> tandem.

var total := 0.0        # banked corners
var corner := 0.0       # the corner being driven
var mult := 1
var in_corner := false
var spoiled := false    # touched: this corner gives nothing
var rate := 1.0         # this road's share of points_per_s
var _hold := 0.0
var _quiet := 0.0


## How well the follower drives right now, each 0..1. dist: bumper to bumper (m); slips in degrees with their sign;
## line_diff: metres beside the lead's line at the same place on the road.
static func grade(dist: float, slip: float, lead_slip: float, line_diff: float, cfg: Dictionary) -> Dictionary:
	var lo := float(cfg.close_m[0])
	var hi := float(cfg.close_m[1])
	var near := 1.0
	if dist < lo:
		near = clampf(inverse_lerp(float(cfg.touch_m), lo, dist), 0.0, 1.0)
	elif dist > hi:
		near = clampf(inverse_lerp(float(cfg.far_m), hi, dist), 0.0, 1.0)
	return {"close": near, "angle": clampf(inverse_lerp(float(cfg.angle_deg[1]), float(cfg.angle_deg[0]), absf(slip - lead_slip)), 0.0, 1.0),
		"line": clampf(inverse_lerp(float(cfg.line_m[1]), float(cfg.line_m[0]), absf(line_diff)), 0.0, 1.0)}


## One step. touched: the follower hit the lead car in this step.
func tick(dt: float, lead_slip: float, g: Dictionary, touched: bool, cfg: Dictionary) -> void:
	var drifting := absf(lead_slip) >= float(cfg.drift_deg)
	if drifting:
		in_corner = true
		_quiet = 0.0
	elif in_corner:
		_quiet += dt
		if _quiet >= float(cfg.corner_gap_s):
			bank()
	if touched and in_corner:
		spoiled = true
		corner = 0.0
		_hold = 0.0
	var good := float(cfg.good)
	var well: bool = drifting and g.close >= good and g.angle >= good and g.line >= good
	_hold = _hold + dt if well else maxf(_hold - dt * 2.0, 0.0)
	mult = 1 + mini(floori(_hold / float(cfg.mult_step_s)), int(cfg.mult_max) - 1)
	if drifting and not spoiled and g.close > 0.0:
		var w: Array = cfg.weights
		corner += float(cfg.points_per_s) * rate * dt * (float(w[0]) * g.close + float(w[1]) * g.angle + float(w[2]) * g.line) * mult


func bank() -> void:
	total += corner
	corner = 0.0
	in_corner = false
	spoiled = false
	_quiet = 0.0


func score() -> int:
	return roundi(total + corner)


## 0 = none, 1..3 = bronze, silver, gold.
static func medal(points: int, cfg: Dictionary) -> int:
	var n := 0
	for need: float in cfg.medals:
		if points >= need:
			n += 1
	return n
