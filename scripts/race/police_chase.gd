class_name PoliceChase
extends Node3D
## GDM-31: the police in a Circuit or Sprint race. Patrol cars drive by the same physics as everyone and go after the
## nearest racer, the player or a rival. Heat 2 brings spike strips and the chopper, heat 3 roadblocks.

signal heat_changed(heat: int)
signal heat_progress(heat: int, progress: float, capped: bool)
signal cut(i: int, what: String)   # "flat", "barrier" or "wall"
signal hazard_laid(kind: String)
signal hazard_dodged(kind: String)
signal air_called
signal player_contact
signal player_lost
signal player_found

var d: RaceDirector
var cars: Array[CarController] = []
var heat := 0
var heat_meter := 0.0             # continuous NFS-style meter 0..3
var _pending_damage_heat := 0.0
var fixed_heat := -1              # 0..3: a lesson sets the heat and lays the tools itself; -1 = the race decides
var most := 3
var hazard: RoadHazard            # the one on the road, null = none
var _pool := {}                   # kind -> RoadHazard, built at load and kept hidden
var chopper := Chopper.new()
var spots := PackedFloat32Array()
var _since := 0.0
var _on: Array[bool] = []
var _target: Array[int] = []
var _switch: Array[float] = []
var _back: Array[float] = []
var _lost: Array[float] = []
var _immobilized: Array[float] = []
var _avoid_points: Array[Dictionary] = []  # [{pos, radius, clear_lat}] from breakers/cargo
var _pause := 0.0
var _air := 0.0                    # seconds the chopper still stays
var _hit := false
var _hazard_hit_player := false
var _player_seen := true
var _strip_next := true
var _dodges := {}
var _rng := RandomNumberGenerator.new()
var _c: Dictionary = {}
var _sirens: Array[AudioStreamPlayer3D] = []


func setup(p_d: RaceDirector, tier: String, best: CarStats, p_most: int, seed_value: int) -> void:
	d = p_d
	most = p_most
	_c = PoliceRules.config()
	_rng.seed = seed_value + 41
	var main := d.track.main
	spots = PoliceRules.spots(main, _near_bridge)
	var n := int(_c.heat.cars[most])
	var unit_kinds := ["police", "police_suv", "police_tier_a"]
	var unit_ids := [4, 70, 73]
	for i in n:
		if LoadPacer.due():
			await LoadPacer.frame()
		var c := CarController.new()
		var u_idx := mini(i, unit_kinds.size() - 1)
		c.car_id = unit_ids[u_idx]
		c.stats_override = best.duplicate()
		if u_idx == 2:   # Heat 3 Tier A pursuit supercar
			var a_stats := Config.car(73)
			if a_stats != null:
				c.stats_override = a_stats.duplicate()
		c.stats_override.brake_mps2 = d.player.stats_override.brake_mps2
		c.police = true
		c.vehicle = unit_kinds[u_idx]
		add_child(c)
		c.setup(d.track, c.car_id, false)
		c.tag_on_hud = true
		c.visible = false
		c.frozen = true
		c.model.pos = Vector2(-9000.0 - 50.0 * i, -9000.0)
		var ai := AIDriver.new()
		ai.configure(Config.ai, "A" if u_idx == 2 else tier, 900 + i, c.model.top_speed)
		ai.mistake_per_s = 0.0
		ai.race_on(d.track.road_width)
		ai.speed_scale = float(_c.patrol.speed_scale) + (0.06 if u_idx == 2 else 0.0)
		ai.catch_dead = 0.0
		ai.catch_range = float(_c.patrol.range_m)
		ai.catch_effect = float(_c.patrol.effect)
		ai.think_at(float(Config.ai.think.hz), d.rivals.size() + i)
		c.ai = ai
		c.sim.auto_respawn = true
		d.track.main.build_line(ai._line_limit, ai.line_sweeps)   # so a first spawn never solves a line mid-race
		cars.append(c)
		_on.append(false)
		_target.append(0)
		_switch.append(0.0)
		_back.append(0.0)
		_lost.append(0.0)
		_immobilized.append(0.0)
		var p := AudioStreamPlayer3D.new()
		p.stream = AudioManager.load_sound("siren_loop")
		p.bus = "SFX"
		p.unit_size = 6.0
		p.max_distance = 110.0
		p.volume_db = -11.0
		c.add_child(p)
		_sirens.append(p)
	chopper.solid = d.track.solid_top
	add_child(chopper)
	if most >= 2:
		var at := spots[0] if not spots.is_empty() else 0.0
		for entry: Array in [["spikes", RoadHazard.SPIKES, false], ["block", RoadHazard.BLOCK, false], ["block_swat", RoadHazard.BLOCK, true]]:
			var h := RoadHazard.new()
			add_child(h)
			h.setup(d.track, main, str(entry[1]), at, 1, bool(entry[2]))
			h.stow()
			_pool[str(entry[0])] = h


func _near_bridge(p: Vector2) -> bool:
	if d.track.deck != null:
		return false
	for o: Vector2 in [Vector2.ZERO, Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
		if d.track.on_deck(p + o * float(_c.spot.bridge_m)):
			return true
	return false


func active(i: int) -> bool:
	return _on[i]


func _s(car: CarController) -> float:
	var m := d.track.main
	return m.s_of(car.sim.main_idx)


## Metres from car a to car b along the road, + = b is ahead.
func _gap(a: CarController, b: CarController) -> float:
	var m := d.track.main
	var g := _s(b) - _s(a)
	return wrapf(g, -m.length * 0.5, m.length * 0.5) if m.closed else g


func tick(dt: float) -> void:
	var t := d.race_time
	var before := heat
	if fixed_heat >= 0:
		heat = mini(fixed_heat, most)
	elif heat == 0:
		var start_s := float(_c.heat.get("start_s", _c.heat.at_s[0]))
		if t >= start_s or _hit or _pending_damage_heat > 0.0:
			heat_meter = maxf(heat_meter, 0.05)
			heat = mini(1, most)
	else:
		var res := PoliceRules.advance_heat(heat_meter, dt, true, _pending_damage_heat, most)
		heat_meter = float(res.meter)
		heat = int(res.heat)
	_pending_damage_heat = 0.0
	_hit = false
	if heat != before:
		_since = t
		heat_changed.emit(heat)
		if heat >= 3:
			_air = float(_c.chopper.stay_s)
			var yelp := AudioManager.load_sound("siren_yelp_loop")
			if yelp != null:
				for p in _sirens:
					var was_playing := p.playing
					p.stream = yelp
					if was_playing:
						p.play()
			if not chopper.here:
				air_called.emit()
	var frac := 0.0
	if heat >= 1 and heat < most:
		frac = fposmod(heat_meter, 1.0)
	elif heat >= most and most > 0:
		frac = 1.0
	heat_progress.emit(heat, frac, heat >= most and heat > 0)
	for i in cars.size():
		if i < int(_c.heat.cars[heat]):
			_patrol(i, dt)
	_tick_hazard(dt)
	_steer_racers()
	_tick_air(dt)
	_tick_sight()


func set_avoid_points(pts: Array[Dictionary]) -> void:
	_avoid_points = pts


## Immobilizes a pursuing police unit (used by Pursuit Breakers) and adds heat meter bonus.
func immobilize(i: int, dur_s: float = 8.0) -> void:
	if i < 0 or i >= cars.size() or not _on[i]:
		return
	_immobilized[i] = maxf(_immobilized[i], dur_s)
	cars[i].model.vel = Vector2.ZERO
	cars[i].spark_burst()
	cars[i].set_hazard_smoke(true)
	_pending_damage_heat += float(_c.heat.get("breaker_bonus", 0.45))


func is_immobilized(i: int) -> bool:
	return i >= 0 and i < _immobilized.size() and _immobilized[i] > 0.0


func _racer(i: int) -> CarController:
	return d.racer(i)


func _in_play(i: int) -> bool:
	return d.finish_time[i] == INF


## The nearest racer; never more than on_player of them on the player.
func _pick(i: int) -> int:
	var on_player := 0
	for k in cars.size():
		on_player += int(k != i and _on[k] and _target[k] == 0)
	var best := -1
	var near := INF
	for r in d.progress.size():
		if not _in_play(r) or (r == 0 and on_player >= int(_c.heat.on_player)):
			continue
		var g := absf(_gap(cars[i], _racer(r))) if _on[i] else absf(d.progress[r].unwrapped - d.progress[0].unwrapped) + 30.0 * i
		if g < near:
			near = g
			best = r
	return best


func _patrol(i: int, dt: float) -> void:
	if _immobilized[i] > 0.0:
		_immobilized[i] = maxf(_immobilized[i] - dt, 0.0)
		cars[i].model.vel *= maxf(1.0 - 4.0 * dt, 0.0)
		cars[i].set_hazard_smoke(_immobilized[i] > 0.0)
		return
	var p: Dictionary = _c.patrol
	var c := cars[i]
	_switch[i] -= dt
	if not _on[i] or _switch[i] <= 0.0 or not _in_play(_target[i]):
		var pick := _pick(i)
		_switch[i] = float(p.switch_s)
		if pick >= 0:
			_target[i] = pick
		if not _on[i]:
			if pick < 0 or not _spawn(i):
				return
	var who := _racer(_target[i])
	var g := _gap(c, who)
	var ai := c.ai
	var m := d.track.main
	_back[i] -= dt
	var leave := not _in_play(_target[i])
	ai.forced_lat = who.sim.main_side() if absf(g) < float(p.ram_m) and _back[i] <= 0.0 and not leave else NAN
	ai.speed_limit = INF
	if leave:
		ai.speed_limit = 12.0
	elif _back[i] > 0.0:
		ai.speed_limit = maxf(who.model.speed() - 3.0, 6.0)
	elif g < -6.0:   # ahead of it: wait
		ai.speed_limit = maxf(who.model.speed() - 5.0, 5.0)
	if not m.closed and _s(c) > m.length - 50.0:
		ai.speed_limit = minf(ai.speed_limit, 7.0)
	# Trailing police units steer around or slow down for collapsed pursuit breaker / spilled cargo debris
	for ap: Dictionary in _avoid_points:
		var rel: Vector2 = (ap.pos as Vector2) - c.model.pos
		var fwd := Vector2(sin(c.model.heading), -cos(c.model.heading))
		var along := rel.dot(fwd)
		if along > -2.0 and along < 42.0:
			ai.forced_lat = float(ap.get("clear_lat", 0.0))
			if along < 16.0:
				ai.speed_limit = minf(ai.speed_limit, 8.0)
	_avoid(c, 1.0)
	c.model.slip_top = float(p.extra_top) if g > 12.0 else 0.0
	c.model.slip_push = float(p.extra_push) if g > 12.0 else 0.0
	ai.craft.ignore = _target[i]
	c.tick_ai(-g, dt)
	_lost[i] = _lost[i] + dt if absf(g) > float(p.lost_m) else 0.0
	if _lost[i] > 3.0:
		_spawn(i)


## Every patrol car off the road; they come back from behind.
func clear_patrols() -> void:
	for i in cars.size():
		_on[i] = false
		cars[i].visible = false
		cars[i].frozen = true
		cars[i].model.pos = Vector2(-9000.0 - 50.0 * i, -9000.0)
		cars[i].sim.model.vel = Vector2.ZERO
		_sirens[i].stop()


## Out of sight behind its target, at its speed. False when there is no road there.
func _spawn(i: int) -> bool:
	var m := d.track.main
	var who := _racer(_target[i])
	var back := float(_c.patrol.spawn_behind_m) + 12.0 * i
	var last := _s(d.player)
	var s := _s(who) - back
	if _target[i] != 0:   # never into the player's view
		var g := _gap(d.player, who) - back
		if g > -20.0 and g < 160.0:
			s = last - back
	if m.closed:
		s = fposmod(s, m.length)
	elif s < 5.0:
		return false
	var c := cars[i]
	var side := 2.5 if i % 2 == 0 else -2.5
	var pose := d.track.pose_at_s(s, side)
	if d.track.raised != null and d.track.raised.lift(pose.pos, 4.0) > 0.0:
		return false   # nobody appears on a raised road
	c.place(pose)
	c.ai.set_route(m, c.model.pos)
	c.ai._start_hold = 0.0
	c.model.vel = Vector2(sin(c.model.heading), -cos(c.model.heading)) * clampf(who.model.speed() + 4.0, 14.0, c.model.top_speed * 0.8)
	d.give_grip(c)
	c.frozen = false
	c.visible = true
	c.set_lights(d.lamps_lit)
	_lost[i] = 0.0
	if not _on[i]:
		_on[i] = true
		_sirens[i].play(0.31 * i)
	return true


## Two cars touched; a and b are racers (0..) or police (after them).
func touched(a: int, b: int, closing_mps: float = 12.0) -> void:
	var n := d.progress.size()
	for q: Array in [[a, b], [b, a]]:
		if q[0] >= n and q[1] < n:
			_back[q[0] - n] = float(_c.patrol.back_off_s)
			if q[1] == 0:
				_hit = true
				_pending_damage_heat += maxf(closing_mps, 6.0) * float(_c.heat.get("damage_per_mps", 0.018))
				d.player.sim.police_bumps += 1
				player_contact.emit()


# --- strips and roadblocks ----------------------------------------------------------------------------------------------

func _tick_hazard(dt: float) -> void:
	_pause -= dt
	if hazard == null:
		if heat >= 2 and _pause <= 0.0 and fixed_heat < 0:
			_lay()
		return
	for i in d.progress.size():
		var what := hazard.touch(_racer(i).sim)
		if what != "":
			if i == 0:
				_hazard_hit_player = true
			cut.emit(i, what)
	for i in cars.size():
		if _on[i]:
			hazard.touch_quiet(cars[i].sim)
	# it goes once everyone still near has passed, or when nobody comes
	var waiting := false
	for i in d.progress.size():
		var g := _to_hazard(_racer(i))
		waiting = waiting or (d.finish_time[i] == INF and g > -12.0 and (g < 300.0 or d.race_time - hazard.born < float(_c.give_up_s)))
	if not waiting or (_to_hazard(d.player) < -40.0 and d.race_time - hazard.born > float(_c.give_up_s)):
		if not _hazard_hit_player and _to_hazard(d.player) < -12.0:
			hazard_dodged.emit(hazard.kind)
		d.mark_gone(hazard)
		hazard.stow()
		hazard = null
		_hazard_hit_player = false
		_dodges.clear()
		_pause = float(_c.pause_s)


## Metres to the hazard, + = still ahead.
func _to_hazard(c: CarController) -> float:
	var m := d.track.main
	var g := hazard.s - _s(c)
	return wrapf(g, -m.length * 0.5, m.length * 0.5) if m.closed else g


## Far enough ahead of the first racer that nobody sees it appear.
func _lay() -> void:
	var lead := 0
	for i in d.progress.size():
		if d.finish_time[i] == INF and d.progress[i].unwrapped > d.progress[lead].unwrapped and d.progress[i].unwrapped - d.progress[0].unwrapped < 260.0:
			lead = i
	var m := d.track.main
	var s := PoliceRules.next_spot(spots, _s(_racer(lead)), float(_c.ahead_m), 900.0, m.length, m.closed)
	if s < 0.0 or (not m.closed and d.finish_time[0] < INF):
		_pause = 2.0
		return
	if m.closed and d.last_lap() and fposmod(s, m.length) < _s(d.player):
		_pause = 5.0   # past the finish of the last lap
		return
	var kind := "block"
	if heat >= 3 and spots.size() > 1:
		kind = RoadHazard.SPIKES if _strip_next else "block_swat"
		_strip_next = not _strip_next
	elif heat == 2:
		kind = "block"
	lay(m, kind, s)


func lay(path: PathSamples, kind: String, s: float) -> void:
	var pool_key := kind
	if not _pool.has(pool_key):
		pool_key = RoadHazard.BLOCK if kind.begins_with("block") else RoadHazard.SPIKES
	hazard = _pool[pool_key]
	_hazard_hit_player = false
	hazard.born = d.race_time
	hazard.lay(d.track, path, s, PoliceRules.free_side(path, s))
	d.mark(hazard)
	hazard_laid.emit(kind)
	if d.road_traffic != null:
		d.road_traffic.clear_at(s, _s(d.player))


## Computer drivers take the gap; a strip only when they see it in time.
func _steer_racers() -> void:
	for i in d.progress.size():
		var c := _racer(i)
		if c.ai == null:
			continue
		c.ai.forced_lat = NAN
		if hazard != null:
			if hazard.kind == RoadHazard.SPIKES and not _dodges.has(i):
				var span: Array = _c.spikes.dodge
				_dodges[i] = _rng.randf() < lerpf(float(span[0]), float(span[1]), c.ai.consistency)
			if hazard.kind == RoadHazard.BLOCK or _dodges[i]:
				_avoid(c, 0.0)


func _avoid(c: CarController, late: float) -> void:
	if hazard == null:
		return
	var g := _to_hazard(c)
	var see := float((_c.block if hazard.kind == RoadHazard.BLOCK else _c.spikes).see_m)
	if g > -12.0 and g < see * (1.0 - 0.25 * late):
		c.ai.forced_lat = hazard.gap_lat()


func _tick_air(dt: float) -> void:
	_air = maxf(_air - dt, 0.0)
	var who := _racer(_target[0]) if not _on.is_empty() and _on[0] else d.player
	if _air > 0.0:
		chopper.arrive(who.global_position)
	elif chopper.here:
		chopper.leave()
	chopper.fly(who.global_position, who.model.vel, d.night_amount(), dt)
	# its light gives a dark car away
	if chopper.here and chopper.lit > 0.05 and chopper.target.distance_to(d.player.global_position) < float(_c.chopper.light_m):
		d.lit_up = true


## Metres to the nearest police car behind the player, -1 = none within 80 m.
func behind() -> float:
	var near := 80.0
	for i in cars.size():
		if _on[i]:
			var g := _gap(cars[i], d.player)
			if g > 2.0 and g < near:
				near = g
	return near if near < 80.0 else -1.0


func _tick_sight() -> void:
	if heat <= 0:
		return
	var sees := chopper.here and _air > 0.0
	if not sees:
		for i in cars.size():
			if _on[i] and absf(_gap(cars[i], d.player)) < float(_c.patrol.lost_m) * 0.85:
				sees = true
				break
	if sees != _player_seen:
		_player_seen = sees
		if sees:
			player_found.emit()
		else:
			player_lost.emit()


func stop() -> void:
	for p in _sirens:
		p.stop()
	chopper.hush(true)
