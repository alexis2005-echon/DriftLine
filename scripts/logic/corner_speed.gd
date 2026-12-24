class_name CornerSpeed
extends RefCounted
## SYS-03 pure maths for cars that brake by themselves (rivals, suspects, traffic): how fast a bend may be taken and how
## hard to brake for it. The player's car never uses it.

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
