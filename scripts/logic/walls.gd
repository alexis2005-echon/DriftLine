class_name Walls
extends RefCounted
## Phase 7 wall physics (GDM-05 wall contact, GDM-02 throttle ramp). Pure. `cfg` = data/walls.json.

## Resolves a contact with a wall. `normal` points from the wall into free space.
## Returns {kind: "none" | "hit", vel: Vector2, sin_angle: float, graze: bool}.
## Every contact slows the car down. A head-on hit reflects with a small bounce and loses speed_loss (30%) of the speed.
## A graze (impact angle under ~20 deg) slides along the wall and loses graze_loss (15%) instead: still a penalty, never a reward.
static func resolve(vel: Vector2, normal: Vector2, _drifting: bool, cfg: Dictionary) -> Dictionary:
	var speed := vel.length()
	var vn := vel.dot(normal)
	if speed < 0.5 or vn >= 0.0:
		return {"kind": "none", "vel": vel, "sin_angle": 0.0, "graze": false}
	var sin_a := -vn / speed
	if sin_a <= float(cfg.graze.max_sin):
		var tangent := vel - vn * normal
		return {"kind": "hit", "vel": tangent.normalized() * speed * (1.0 - float(cfg.graze.speed_loss)), "sin_angle": sin_a, "graze": true}
	var reflected := vel - (1.0 + float(cfg.bounce)) * vn * normal
	var out := reflected.normalized() * speed * (1.0 - float(cfg.speed_loss))
	return {"kind": "hit", "vel": out, "sin_angle": sin_a, "graze": false}


## 0 -> 1 over throttle_ramp_s after a wall hit.
static func throttle_ramp(seconds_since_hit: float, cfg: Dictionary) -> float:
	return clampf(seconds_since_hit / maxf(float(cfg.throttle_ramp_s), 0.001), 0.0, 1.0)
