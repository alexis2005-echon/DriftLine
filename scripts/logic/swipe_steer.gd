class_name SwipeSteer
extends RefCounted
## GDM-03 pure steering maths.

## s = ((|dx| - dz) / (sat - dz))^exp, signed. dx_frac = horizontal offset / screen width.
static func steer_from_offset(dx_frac: float, dead_zone: float, full_lock: float, exponent: float, sensitivity: float = 1.0) -> float:
	var a := absf(dx_frac) * sensitivity
	if a <= dead_zone:
		return 0.0
	var t := clampf((a - dead_zone) / (full_lock - dead_zone), 0.0, 1.0)
	return signf(dx_frac) * pow(t, exponent)


## Linear ease to 0 so that the value released at `s_at_release` reaches 0 in `ease_time`.
static func ease_release(s: float, s_at_release: float, dt: float, ease_time: float) -> float:
	var step := absf(s_at_release) / maxf(ease_time, 0.0001) * dt
	return move_toward(s, 0.0, step)
