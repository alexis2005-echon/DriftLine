class_name CarCollision
extends RefCounted
## Car-to-car contact (players and AI alike). Pure. Each car is two circles (front and rear of the body) so a
## nose-to-tail or side-on touch is felt along the whole car, not only at its centre.
## `cfg` = data/walls.json -> collision.

## Deepest overlap between two cars: {hit: bool, normal: Vector2 (from b towards a), depth: float}.
static func contact(a_pos: Vector2, a_heading: float, b_pos: Vector2, b_heading: float, cfg: Dictionary) -> Dictionary:
	var r := float(cfg.radius_m)
	var reach := float(cfg.offset_m) * 2.0 + r * 2.0
	if a_pos.distance_squared_to(b_pos) > reach * reach:
		return {"hit": false, "normal": Vector2.ZERO, "depth": 0.0}
	var off := float(cfg.offset_m)
	var best_depth := 0.0
	var best_n := Vector2.ZERO
	var fa := Vector2(sin(a_heading), -cos(a_heading))
	var fb := Vector2(sin(b_heading), -cos(b_heading))
	for sa in [-1.0, 1.0]:
		var ca: Vector2 = a_pos + fa * off * sa
		for sb in [-1.0, 1.0]:
			var cb: Vector2 = b_pos + fb * off * sb
			var d := ca - cb
			var dist := d.length()
			var depth := 2.0 * r - dist
			if depth > best_depth:
				best_depth = depth
				best_n = d / dist if dist > 0.0001 else (a_pos - b_pos).normalized()
	if best_depth <= 0.0:
		return {"hit": false, "normal": Vector2.ZERO, "depth": 0.0}
	if best_n.length() < 0.5:
		best_n = Vector2.RIGHT
	return {"hit": true, "normal": best_n, "depth": best_depth}


## Equal-mass bounce along the contact normal. Returns {impulse_a, impulse_b, closing, push} or an empty
## dictionary when the cars are already moving apart. Each car also loses cfg.speed_loss of its speed (the caller applies it).
static func bounce(a_vel: Vector2, b_vel: Vector2, normal: Vector2, depth: float, cfg: Dictionary) -> Dictionary:
	var closing := -(a_vel - b_vel).dot(normal)
	if closing < float(cfg.min_closing_mps):
		return {}
	var j := (1.0 + float(cfg.restitution)) * closing * 0.5
	return {"impulse_a": normal * j, "impulse_b": -normal * j, "closing": closing, "push": normal * depth * 0.5}
