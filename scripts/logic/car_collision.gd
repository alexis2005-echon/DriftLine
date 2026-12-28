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


## Every pair of cars: pulls touching cars apart and bounces them. `bumped` receives the index pairs that bounced
## (cleared first). Shared by the race and the AI pack soak. The first sim is the player: its bumps take the
## others' health no lower than `player_floor`. hard = false: only the light bump (Police Pursuit, tandem).
static func resolve_all(sims: Array[VehicleSim], cfg: Dictionary, bumped: Array[int], player_floor: float = 0.0, hard: bool = true) -> void:
	bumped.clear()
	var n := sims.size()
	for i in n:
		for j in range(i + 1, n):
			var a := sims[i]
			var b := sims[j]
			if absf(a.air.y - b.air.y) > 1.5:   # one of them is over the other
				continue
			var c := contact(a.model.pos, a.model.heading, b.model.pos, b.model.heading, cfg)
			if not c.hit:
				continue
			var bo := bounce(a.model.vel, b.model.vel, c.normal, c.depth, cfg)
			a.model.pos += c.normal * c.depth * 0.5   # always pull the cars apart
			b.model.pos -= c.normal * c.depth * 0.5
			if bo.is_empty():
				continue
			var a_into := -a.model.vel.dot(c.normal)   # how fast each drove into the other
			var b_into := b.model.vel.dot(c.normal)
			var light := float(cfg.speed_loss)
			var h: Dictionary = cfg.get("hit", {}) if hard else {}
			var power := 0.0 if h.is_empty() else clampf((float(bo.closing) - float(h.rub_mps)) / (float(h.hard_mps) - float(h.rub_mps)), 0.0, 1.0)
			# how much of the hitter each car is: 1 = it drove in, 0 = it was run into, a half each when about equal
			var share_a := 0.5
			if absf(a_into - b_into) > float(h.get("equal_share", 0.1)) * maxf(absf(a_into), absf(b_into)):
				share_a = 1.0 if a_into > b_into else 0.0
			for side in 2:
				var me := a if side == 0 else b
				var other := b if side == 0 else a
				var share := share_a if side == 0 else 1.0 - share_a
				var away: Vector2 = c.normal if side == 0 else -c.normal
				var loss := lerpf(light, float(h.get("hitter_loss", light)), power * share)
				var push: Vector2 = (bo.impulse_a if side == 0 else bo.impulse_b) * (1.0 - power * share)   # the hitter does not bounce off faster
				var floor_hp := player_floor if side == 1 and i == 0 else 0.0
				if me.apply_bump(push, loss, float(cfg.cooldown_s), (a_into >= b_into) if side == 0 else (b_into >= a_into), bo.closing, floor_hp) and power * (1.0 - share) > 0.0:
					me.lose_control(power * (1.0 - share), other.model.pos, away, h)
			bumped.append(i)
			bumped.append(j)


## Equal-mass bounce along the contact normal. Returns {impulse_a, impulse_b, closing, push} or an empty
## dictionary when the cars are already moving apart. Each car also loses cfg.speed_loss of its speed (the caller applies it).
static func bounce(a_vel: Vector2, b_vel: Vector2, normal: Vector2, depth: float, cfg: Dictionary) -> Dictionary:
	var closing := -(a_vel - b_vel).dot(normal)
	if closing < float(cfg.min_closing_mps):
		return {}
	var j := (1.0 + float(cfg.restitution)) * closing * 0.5
	return {"impulse_a": normal * j, "impulse_b": -normal * j, "closing": closing, "push": normal * depth * 0.5}
