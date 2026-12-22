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


## Radius of the drawn ring: the full-lock travel, scaled down (visual only).
static func ring_radius(width: float, full_lock: float, scale: float) -> float:
	return full_lock * width * scale


## Centre of the fixed ring: across the middle, `bottom_px` (measured at 1080 wide) above the bottom safe edge.
static func ring_centre(view: Vector2, bottom_inset: float, bottom_px: float) -> Vector2:
	return Vector2(view.x * 0.5, view.y - bottom_inset - bottom_px * view.x / 1080.0)


## Whether a touch is close enough to the fixed ring to take hold of it.
static func grabs(point: Vector2, centre: Vector2, radius: float, grab_scale: float) -> bool:
	return point.distance_to(centre) <= radius * grab_scale
