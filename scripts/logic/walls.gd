class_name Walls
extends RefCounted
## Phase 7 wall physics (GDM-05 wall hit and wall kiss, GDM-02 throttle ramp). Pure. `cfg` = data/walls.json.

## Resolves a contact with a wall. `normal` points from the wall into free space.
## Returns {kind: "none" | "hit" | "kiss", vel: Vector2, sin_angle: float}.
## kiss = a shallow contact (impact angle under ~20 deg) while drifting: slide along the wall, almost no speed loss.
## hit = anything else: reflect with a small bounce and lose speed_loss (30%) of the speed.
static func resolve(vel: Vector2, normal: Vector2, drifting: bool, cfg: Dictionary) -> Dictionary:
	var speed := vel.length()
	var vn := vel.dot(normal)
	if speed < 0.5 or vn >= 0.0:
		return {"kind": "none", "vel": vel, "sin_angle": 0.0}
	var sin_a := -vn / speed
	if drifting and sin_a <= float(cfg.kiss.max_sin):
		var tangent := vel - vn * normal
		return {"kind": "kiss", "vel": tangent * (1.0 - float(cfg.kiss.speed_loss)), "sin_angle": sin_a}
	var reflected := vel - (1.0 + float(cfg.bounce)) * vn * normal
	var out := reflected.normalized() * speed * (1.0 - float(cfg.speed_loss))
	return {"kind": "hit", "vel": out, "sin_angle": sin_a}


## 0 -> 1 over throttle_ramp_s after a wall hit.
static func throttle_ramp(seconds_since_hit: float, cfg: Dictionary) -> float:
	return clampf(seconds_since_hit / maxf(float(cfg.throttle_ramp_s), 0.001), 0.0, 1.0)
