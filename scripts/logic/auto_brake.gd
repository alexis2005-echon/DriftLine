class_name AutoBrake
extends RefCounted
## GDM-04 pure auto-brake maths.

## v_safe = sqrt(mu * g / kappa) * (1 + allowance). Straights (kappa <= straight_kappa) -> INF.
static func v_safe(kappa: float, mu: float, allowance: float, g: float = 9.81, straight_kappa: float = 0.002) -> float:
	var k := absf(kappa)
	if k <= straight_kappa:
		return INF
	return sqrt(mu * g / k) * (1.0 + allowance)


## Brake deceleration (m/s^2) proportional to (v - v_safe), capped. Never while boosting.
static func brake_decel(v: float, v_safe_value: float, k_b: float, max_brake: float, boosting: bool) -> float:
	if boosting or v <= v_safe_value:
		return 0.0
	return minf(k_b * (v - v_safe_value), max_brake)


## Assist calibrator (SYS-02): level -1 (less assist) .. +1 (more assist) on top of the Full / Light preset.
## More assist = harder braking and a lower speed allowance in corners; less = softer braking and more allowance.
## Returns {k_b, allowance, brake_pct, corner_pct} where the two percentages compare with level 0.
static func calibrate(level: float, base_k_b: float, base_allowance: float, cfg: Dictionary) -> Dictionary:
	var l := clampf(level, -1.0, 1.0)
	var k_b := base_k_b * (1.0 + l * float(cfg.k_b_span))
	var allowance := base_allowance - l * float(cfg.allowance_more if l > 0.0 else cfg.allowance_less)
	allowance = maxf(allowance, float(cfg.allowance_floor))
	return {"k_b": k_b, "allowance": allowance, "brake_pct": roundi(100.0 * k_b / maxf(base_k_b, 0.001)),
		"corner_pct": roundi(100.0 * (1.0 + allowance) / (1.0 + base_allowance))}


## Max |kappa| over `count` samples starting at `start`. Closed paths wrap, open paths clamp
## at the ends. dir = +1 looks along the sample order, -1 looks against it.
static func max_abs_curvature(kappas: PackedFloat32Array, start: int, count: int, closed: bool = true, dir: int = 1) -> float:
	var n := kappas.size()
	if n == 0:
		return 0.0
	var m := 0.0
	for i in mini(count, n):
		var j := start + i * dir
		if closed:
			j = posmod(j, n)
		elif j < 0 or j >= n:
			break
		m = maxf(m, absf(kappas[j]))
	return m
