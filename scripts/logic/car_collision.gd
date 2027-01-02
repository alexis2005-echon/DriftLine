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
	var h: Dictionary = cfg.get("hit", {}) if hard else {}
	for i in n:
		for j in range(i + 1, n):
			var a := sims[i]
			var b := sims[j]
			if absf(a.air.y - b.air.y) > 1.5:   # one of them is over the other
				continue
			var c := contact(a.model.pos, a.model.heading, b.model.pos, b.model.heading, cfg)
			if not c.hit:
				continue
			if a.ghost_t > 0.0 or b.ghost_t > 0.0:
				if a.ghost_t > 0.0:
					a.ghost_overlap = true
				if b.ghost_t > 0.0:
					b.ghost_overlap = true
				continue
			if h.is_empty():
				_resolve_light(a, b, i, j, c, cfg, bumped, player_floor)
			else:
				_resolve_hard(a, b, i, j, c, cfg, h, bumped, player_floor)


## Unchanged light-bump path for Police Pursuit and Tandem.
static func _resolve_light(a: VehicleSim, b: VehicleSim, i: int, j: int, c: Dictionary, cfg: Dictionary, bumped: Array[int], player_floor: float) -> void:
	var bo := bounce(a.model.vel, b.model.vel, c.normal, c.depth, cfg)
	a.model.pos += c.normal * c.depth * 0.5
	b.model.pos -= c.normal * c.depth * 0.5
	if bo.is_empty():
		return
	var a_into := -a.model.vel.dot(c.normal)
	var b_into := b.model.vel.dot(c.normal)
	var light := float(cfg.speed_loss)
	for side in 2:
		var me := a if side == 0 else b
		var push: Vector2 = bo.impulse_a if side == 0 else bo.impulse_b
		var floor_hp := player_floor if side == 1 and i == 0 else 0.0
		me.apply_bump(push, light, float(cfg.cooldown_s), (a_into >= b_into) if side == 0 else (b_into >= a_into), bo.closing, floor_hp)
	bumped.append(i)
	bumped.append(j)


## Hard rival contact: closing-speed exchange, shove instead of boosting the victim, per-pair cooldown.
static func _resolve_hard(a: VehicleSim, b: VehicleSim, i: int, j: int, c: Dictionary, cfg: Dictionary, h: Dictionary, bumped: Array[int], player_floor: float) -> void:
	var normal: Vector2 = c.normal
	var total_m := maxf(a.mass + b.mass, 0.01)
	var wa := b.mass / total_m   # share of impulse/push taken by a (heavier b pushes a more)
	var wb := a.mass / total_m   # share taken by b
	a.model.pos += normal * c.depth * wa   # mass-weighted separation
	b.model.pos -= normal * c.depth * wb
	var fa := Vector2(sin(a.model.heading), -cos(a.model.heading))
	var fb := Vector2(sin(b.model.heading), -cos(b.model.heading))
	var same_way := a.model.vel.dot(b.model.vel) >= 0.0 and fa.dot(fb) >= 0.0
	var nose_dot := float(h.get("nose_dot", 0.7))
	var nose_to_tail := absf(normal.dot(fa)) > nose_dot or absf(normal.dot(fb)) > nose_dot
	var is_sideswipe := same_way and not nose_to_tail
	if is_sideswipe:
		var rel_spd := (a.model.vel - b.model.vel).length()
		var avg_spd := (a.model.speed() + b.model.speed()) * 0.5
		if avg_spd > 4.0:
			var intensity := clampf((rel_spd + avg_spd * 0.15) / 22.0, 0.25, 1.0)
			var ra := Vector2(-fa.y, fa.x)
			var rb := Vector2(-fb.y, fb.x)
			a.sideswipe_t = maxf(a.sideswipe_t, 0.20)
			a.sideswipe_side = -1.0 if normal.dot(ra) > 0.0 else 1.0
			a.sideswipe_intensity = maxf(a.sideswipe_intensity, intensity)
			b.sideswipe_t = maxf(b.sideswipe_t, 0.20)
			b.sideswipe_side = 1.0 if normal.dot(rb) > 0.0 else -1.0
			b.sideswipe_intensity = maxf(b.sideswipe_intensity, intensity)
	var closing := -(a.model.vel - b.model.vel).dot(normal)
	if closing < float(cfg.min_closing_mps):
		return
	# Per-pair window: separate and match speed along the normal without extra loss, damage or cue.
	if a.same_contact_active(b) or b.same_contact_active(a):
		var vn_a := a.model.vel.dot(normal)
		var vn_b := b.model.vel.dot(normal)
		var avg_n := vn_a * wb + vn_b * wa
		var va_new := a.model.vel + (avg_n - vn_a) * normal
		var vb_new := b.model.vel + (avg_n - vn_b) * normal
		var a_ok := va_new.length_squared() <= a.model.vel.length_squared() + 0.0001
		var b_ok := vb_new.length_squared() <= b.model.vel.length_squared() + 0.0001
		if a_ok and b_ok:
			a.model.vel = va_new
			b.model.vel = vb_new
		elif not b_ok:
			a.model.vel += normal * closing
		else:
			b.model.vel -= normal * closing
		return
	var sc_s := float(h.get("same_contact_s", 1.0))
	a.mark_pair_contact(b, sc_s)
	b.mark_pair_contact(a, sc_s)
	var e := float(h.get("restitution", 0.10))
	var exchange := (1.0 + e) * closing
	var max_loss := float(h.get("max_loss", 0.30))
	var scrub := float(h.get("scrub", 0.02))
	var shove_s := float(h.get("shove_s", 0.6))
	var shove_side_max := float(h.get("shove_side_max_mps", 3.0))
	var power := clampf((closing - float(h.rub_mps)) / maxf(float(h.hard_mps) - float(h.rub_mps), 0.1), 0.0, 1.0)
	var share_a := 0.5
	if same_way:
		if nose_to_tail:
			var a_into := -a.model.vel.dot(normal)
			var b_into := b.model.vel.dot(normal)
			if absf(a_into - b_into) > float(h.get("equal_share", 0.1)) * maxf(absf(a_into), absf(b_into)):
				share_a = 1.0 if a_into > b_into else 0.0
		elif a.track != null and b.track != null and a.track.main != null and b.track.main != null and a.track.main.count > 0 and b.track.main.count > 0:
			var ra := a.track.main.right_of(clampi(a.main_idx, 0, a.track.main.count - 1))
			var rb := b.track.main.right_of(clampi(b.main_idx, 0, b.track.main.count - 1))
			var a_across := a.model.vel.dot(ra) * signf((b.model.pos - a.model.pos).dot(ra))
			var b_across := b.model.vel.dot(rb) * signf((a.model.pos - b.model.pos).dot(rb))
			if absf(a_across - b_across) > float(h.get("side_equal_mps", 0.3)):
				share_a = 1.0 if a_across > b_across else 0.0
	var imp_a := Vector2.ZERO
	var imp_b := Vector2.ZERO
	var shove_a := Vector2.ZERO
	var shove_b := Vector2.ZERO
	if not same_way:
		# True head-on splits the exchange by mass ratio with no max_loss cap.
		imp_a = normal * (exchange * wa)
		imp_b = -normal * (exchange * wb)
	elif is_sideswipe:
		# MW sideswipe: push and scrape both cars laterally without stopping the player or launching the other car.
		var push_a := clampf(exchange * wa, 0.0, shove_side_max)
		var push_b := clampf(exchange * wb, 0.0, shove_side_max)
		shove_a = _clamp_shove_side(normal * push_a, a.model.heading, shove_side_max)
		shove_b = _clamp_shove_side(-normal * push_b, b.model.heading, shove_side_max)
		# Small lateral velocity correction only (never kills forward speed).
		var vn_a := a.model.vel.dot(normal)
		var vn_b := b.model.vel.dot(normal)
		var avg_n := vn_a * wb + vn_b * wa
		if (a.model.vel + (avg_n - vn_a) * normal).length_squared() <= a.model.vel.length_squared() + 0.01:
			imp_a = normal * (avg_n - vn_a)
		if (b.model.vel + (avg_n - vn_b) * normal).length_squared() <= b.model.vel.length_squared() + 0.01:
			imp_b = normal * (avg_n - vn_b)
		power *= 0.35   # sideswipes shouldn't spin out or stun heavily
	elif share_a == 1.0 or share_a == 0.0:
		var hi := a if share_a == 1.0 else b
		var lo := b if share_a == 1.0 else a
		var w_hi := wa if share_a == 1.0 else wb
		var n_hi := normal if share_a == 1.0 else -normal
		var loss_hi := minf(exchange * w_hi, max_loss * hi.model.speed())
		var imp_hi := n_hi * loss_hi
		var sh_lo := _clamp_shove_side(-n_hi * (exchange - loss_hi), lo.model.heading, shove_side_max)
		var sh_hi := Vector2.ZERO
		if nose_to_tail:
			var lo_fwd := Vector2(sin(lo.model.heading), -cos(lo.model.heading))
			var lo_right := Vector2(-lo_fwd.y, lo_fwd.x)
			var lat_off := (hi.model.pos - lo.model.pos).dot(lo_right)
			var slide_sign := 1.0 if lat_off > 0.02 else (-1.0 if lat_off < -0.02 else (-1.0 if lo.track != null and lo.main_side() > 0.0 else 1.0))
			sh_hi += lo_right * slide_sign * float(h.get("slide_hitter_mps", 4.5))
			sh_lo = _clamp_shove_side(sh_lo - lo_right * slide_sign * float(h.get("slide_hit_mps", 2.0)), lo.model.heading, shove_side_max)
		if share_a == 1.0:
			imp_a = imp_hi
			shove_a = sh_hi
			shove_b = sh_lo
		else:
			imp_b = imp_hi
			shove_b = sh_hi
			shove_a = sh_lo
	else:
		# Equal share same-way: slow each car by mass share if the normal impulse reduces speed, otherwise shove it.
		for side in 2:
			var me := a if side == 0 else b
			var away := normal if side == 0 else -normal
			var w_me := wa if side == 0 else wb
			var amt := minf(exchange * w_me, max_loss * me.model.speed())
			var cand := me.model.vel + away * amt
			if cand.length_squared() <= me.model.vel.length_squared() + 0.0001:
				if side == 0:
					imp_a = cand - me.model.vel
				else:
					imp_b = cand - me.model.vel
			else:
				var sh := _clamp_shove_side(away * (exchange * w_me), me.model.heading, shove_side_max)
				if side == 0:
					shove_a = sh
				else:
					shove_b = sh
	var eff_scrub := scrub * (0.5 if is_sideswipe else 1.0)
	for side in 2:
		var me := a if side == 0 else b
		var other := b if side == 0 else a
		var share := share_a if side == 0 else 1.0 - share_a
		var away := normal if side == 0 else -normal
		var imp := imp_a if side == 0 else imp_b
		var sh := shove_a if side == 0 else shove_b
		var floor_hp := player_floor if side == 1 and i == 0 else 0.0
		me.last_impact_kind = "sideswipe" if is_sideswipe else "rival"
		me.last_hit_dir = -away
		me.apply_bump(imp, eff_scrub, 0.0, share >= 0.5, closing, floor_hp)
		if sh.length_squared() > 0.0001:
			me.add_shove(sh, shove_s)
		if power > 0.0 and (1.0 - share) > 0.0 and not is_sideswipe:
			me.lose_control(power * (1.0 - share), other.model.pos, away, h)
	bumped.append(i)
	bumped.append(j)


## Limits the sideways part of a shove relative to the car's heading so it never throws the car off the road.
static func _clamp_shove_side(v: Vector2, heading: float, max_side: float) -> Vector2:
	var fwd := Vector2(sin(heading), -cos(heading))
	var right := Vector2(-fwd.y, fwd.x)
	var lat := v.dot(right)
	if absf(lat) <= max_side:
		return v
	return v + right * (clampf(lat, -max_side, max_side) - lat)


## Equal-mass bounce along the contact normal. Returns {impulse_a, impulse_b, closing, push} or an empty
## dictionary when the cars are already moving apart. Each car also loses cfg.speed_loss of its speed (the caller applies it).
static func bounce(a_vel: Vector2, b_vel: Vector2, normal: Vector2, depth: float, cfg: Dictionary) -> Dictionary:
	var closing := -(a_vel - b_vel).dot(normal)
	if closing < float(cfg.min_closing_mps):
		return {}
	var j := (1.0 + float(cfg.restitution)) * closing * 0.5
	return {"impulse_a": normal * j, "impulse_b": -normal * j, "closing": closing, "push": normal * depth * 0.5}
