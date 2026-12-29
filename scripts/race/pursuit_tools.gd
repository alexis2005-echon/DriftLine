class_name PursuitTools
extends Node3D
## GDM-32: what the player may call in Police Pursuit: spike strips, a roadblock and the chopper. They stand on the road the
## nearest free suspect is on, well ahead of it; a suspect may see them in time. Hits and slams take the suspect's health (data/police.json -> pursuit).

signal said(text: String, tone: String)
signal tool_called(kind: String)
signal tool_hit(i: int, kind: String)
signal tool_dodged(kind: String)
signal suspect_slammed(i: int, hp_frac: float)

const SPIKES := 0
const BLOCK := 1
const CHOPPER := 2
const KEYS := ["spikes", "block", "chopper"]
const NAMES := ["Spike strip", "Roadblock", "Chopper"]

var d: RaceDirector
var left := [0, 0, 0]
var wait := 0.0
var hazard: RoadHazard             # the one on the road, null = none
var _pool: Array[RoadHazard] = []  # spikes, roadblock: built at load and kept hidden
var chopper := Chopper.new()
var used := 0                      # calls made
var _air := 0.0
var _who := 0                      # the suspect the hazard is meant for
var _spots: Array = []             # per suspect: [its way, the open places on it]
var _plan := ""                    # what that suspect does: "gap", "ram", "off" or "blind"
var _hazard_hit := false
var _slam: Array[float] = []
var _rng := RandomNumberGenerator.new()
var _c: Dictionary = {}
var _nodes := PackedVector2Array()


func setup(p_d: RaceDirector, seed_value: int) -> void:
	d = p_d
	_c = PoliceRules.config().pursuit
	_rng.seed = seed_value + 57
	for i in 3:
		left[i] = int(_c.tools["hunt" if d.hunt else "race"][KEYS[i]])
	var m := MapPack.mpp(d.track.map_def) if d.track.map_id != "" else 1.0
	for road: Array in d.track.map_def.get("roads_px", []):
		for p: Array in [road[0], road[-1]]:
			_nodes.append(Vector2(p[0], p[1]) * m)
	for r in d.rivals:
		_spots.append([null, PackedFloat32Array()])
		_slam.append(0.0)
	chopper.solid = d.track.solid_top
	add_child(chopper)
	for i in [SPIKES, BLOCK]:
		var h := RoadHazard.new()
		add_child(h)
		h.setup(d.track, d.track.main, KEYS[i], 0.0, 1)
		h.stow()
		_pool.append(h)


## Open road, off bridges and clear of junctions.
func spots_of(route: PathSamples) -> PackedFloat32Array:
	return PoliceRules.spots(route, func(p: Vector2) -> bool:
		if d.track.deck == null and d.track.on_deck(p):
			return true
		for n in _nodes:
			if n.distance_to(p) < float(_c.junction_m):
				return true
		return false, _c.spot)


## The suspect the player is after: the nearest one that still drives.
func target() -> int:
	var best := -1
	var near := INF
	for i in d.rivals.size():
		var g := d.rivals[i].model.pos.distance_to(d.player.model.pos)
		if not d.suspect_out(i) and g < near:
			near = g
			best = i
	return best


func seen() -> bool:
	return _air > 0.0


## 0..1: how much of the pause between two calls still runs.
func pause_left() -> float:
	return clampf(wait / float(_c.cooldown_s), 0.0, 1.0)


func busy() -> int:
	if hazard != null:
		return SPIKES if hazard.kind == RoadHazard.SPIKES else BLOCK
	return CHOPPER if _air > 0.0 else -1


func call_tool(i: int) -> bool:
	var who := target()
	if i < 0 or who < 0 or left[i] <= 0:
		return false
	if wait > 0.0:
		said.emit("Next call in %d s" % ceili(wait), "blue")
		return false
	if i == CHOPPER:
		_air = float(_c.chopper_s)
		chopper.arrive(d.rivals[who].global_position)
		said.emit("Chopper on its way: no escape for %d s" % int(_air), "blue")
		tool_called.emit("chopper")
	else:
		if hazard != null:
			said.emit("Wait: one is still on the road", "blue")
			return false
		var route := d.rivals[who].ai.route
		if _spots[who][0] != route:   # it has turned into another road
			_spots[who] = [route, spots_of(route)]
		var span: Array = _c.spikes_ahead if i == SPIKES else _c.block_ahead
		var s := PoliceRules.next_spot(_spots[who][1], _s(who), float(span[0]), float(span[1]), route.length, route.closed)
		if s < 0.0:
			said.emit("No open road ahead: not used", "gold")
			return false
		_lay(who, i, s)
		said.emit("%s %d m ahead of the suspect" % [NAMES[i], roundi((s - _s(who)) / 10.0) * 10], "blue")
		tool_called.emit(KEYS[i])
	left[i] -= 1
	used += 1
	wait = float(_c.cooldown_s)
	return true


func _s(i: int) -> float:
	return d.rivals[i].ai.idx * d.rivals[i].ai.route.ds


func _lay(who: int, i: int, s: float) -> void:
	_who = who
	_hazard_hit = false
	hazard = _pool[i]
	hazard.born = d.race_time
	hazard.lay(d.track, d.rivals[who].ai.route, s, 1 if _rng.randf() < 0.5 else -1)
	d.mark(hazard)
	if i == SPIKES:
		_plan = "gap" if _rng.randf() < float(_c.suspect_dodges) else "blind"
	else:
		var roll := _rng.randf()
		_plan = "off" if roll < float(_c.turn_off) else ("gap" if roll < float(_c.turn_off) + float(_c.suspect_gap) else "ram")
		if _plan == "off":   # it turns into a side street before the roadblock, if there is one
			if d.hunt and d.suspect_routes[who].divert(_s(who), s, d.player.model.pos):
				d.follow_suspect_route(who)
			else:
				_plan = "gap"


func tick(dt: float) -> void:
	wait = maxf(wait - dt, 0.0)
	for i in _slam.size():
		_slam[i] -= dt
	_tick_hazard()
	_tick_suspects()
	_tick_air(dt)


func _tick_hazard() -> void:
	if hazard == null:
		return
	for i in d.rivals.size():
		if d.suspect_out(i):
			continue
		var what := hazard.touch(d.rivals[i].sim)
		if what == "flat" or (what != "" and not hazard.hit.has(d.rivals[i].sim)):
			hazard.hit[d.rivals[i].sim] = true
			_hazard_hit = true
			_score(i, float(_c.spikes if what == "flat" else _c.block), "Spikes hit!" if what == "flat" else "Roadblock hit!", float(_c.floor))
			tool_hit.emit(i, hazard.kind)
	var mine := hazard.touch(d.player.sim)
	if mine != "":
		d.hit_own_tool(mine)
	var at := hazard.path.pos_at_s(hazard.s)
	var age := d.race_time - hazard.born
	var passed := _plan == "off" or d.rivals[_who].model.pos.distance_to(at) > 60.0
	if d.suspect_out(_who) or (age > 6.0 and d.player.model.pos.distance_to(at) > 45.0 and (passed or age > float(PoliceRules.config().give_up_s) + 5.0)):
		if not _hazard_hit and not d.suspect_out(_who):
			tool_dodged.emit(hazard.kind)
		d.mark_gone(hazard)
		hazard.stow()
		hazard = null
		_hazard_hit = false


## Hits count against the suspect's health and never break the drift combo. Tools stop at floor_hp: the last hit is a slam.
func _score(i: int, points: float, text: String, floor_hp: float = 0.0) -> void:
	var sim := d.rivals[i].sim
	if sim.health == null:
		return
	var before := sim.health.health
	sim.wound(points, floor_hp)
	said.emit("%s %d" % [text, roundi(sim.health.health - before)], "gold")


## The player ran into suspect i; closing: how much faster, in m/s.
func slammed(i: int, closing: float) -> void:
	if closing < float(_c.slam_mps) or _slam[i] > 0.0 or d.suspect_out(i):
		return
	_slam[i] = float(_c.slam_cooldown_s)
	_score(i, float(_c.slam), "Slam!")
	var h := d.rivals[i].sim.health
	var max_hp := maxf(d.rivals[i].health_max, 1.0)
	var frac := (h.health / max_hp) if h != null else 1.0
	suspect_slammed.emit(i, frac)


## Suspects: round slow traffic, through the gap or into the roadblock. One that is taken down or home stops at the side.
func _tick_suspects() -> void:
	for i in d.rivals.size():
		var c := d.rivals[i]
		c.ai.forced_lat = NAN
		c.ai.speed_limit = INF
		if d.suspect_out(i):
			c.ai.forced_lat = 5.0
			c.ai.speed_limit = 0.0
			c.ai.boost_trigger_m = 0.0
			continue
		_mind_traffic(c)
		if hazard == null or i != _who:
			continue
		var at := hazard.path.pos_at_s(hazard.s)
		var k := c.ai.route.nearest_index(at, -1)
		if c.ai.route.points[k].distance_to(at) > 9.0:
			continue
		var g := k * c.ai.route.ds - _s(i)
		if g < -12.0 or g > 100.0:
			continue
		match _plan:
			"gap", "off":
				c.ai.forced_lat = hazard.gap_lat()
				if hazard.kind == RoadHazard.BLOCK:
					c.ai.speed_limit = maxf(20.0, g * 0.5)
			"ram":
				c.ai.forced_lat = hazard.side * 1.1
			"blind":
				c.ai.forced_lat = 0.0


func _mind_traffic(c: CarController) -> void:
	if d.road_traffic == null:
		return
	var r := c.ai.route.right_of(c.ai.idx)
	var t := c.ai.route.tangents[c.ai.idx]
	for o in d.road_traffic.flow.cars:
		if not o.live:
			continue
		var rel := o.pos - c.model.pos
		var along := rel.dot(t)
		if along < 0.0 or along > 34.0 or absf(rel.dot(r)) > 5.0:
			continue
		var lane := (o.pos - c.ai.route.points[c.ai.idx]).dot(r)
		c.ai.forced_lat = 3.8 if lane < 0.5 else -3.8
		if absf(rel.dot(r)) < 2.3:
			c.ai.speed_limit = maxf(o.speed * o.fwd.dot(t) + along * 0.55, 8.0)
		return


func _tick_air(dt: float) -> void:
	_air = maxf(_air - dt, 0.0)
	var who := target()
	var car := d.rivals[who if who >= 0 else 0]
	if _air <= 0.0 and chopper.here:
		chopper.leave()
		said.emit("The chopper has to leave", "blue")
	chopper.fly(car.global_position, car.model.vel, d.night_amount(), dt)


## A computer player calls what fits, and keeps off its own.
func bot() -> int:
	var who := target()
	var me := d.player.ai
	me.forced_lat = hazard.gap_lat() if hazard != null and me.route == hazard.path and absf(hazard.s - me.idx * me.route.ds - 30.0) < 45.0 else NAN
	if who >= 0:
		var behind := (d.rivals[who].ai.idx - me.idx) * me.route.ds
		me.speed_limit = maxf(d.rivals[who].model.speed() + (behind - 4.0) * 0.8, 3.0)
	if who < 0 or wait > 0.0 or hazard != null:
		return -1
	var g := d.rivals[who].model.pos.distance_to(d.player.model.pos)
	if g > 60.0 and left[CHOPPER] > 0:
		return CHOPPER
	if d.race_time < 12.0:
		return -1
	return BLOCK if left[BLOCK] > 0 and left[SPIKES] < 2 else (SPIKES if left[SPIKES] > 0 else -1)


func stop() -> void:
	chopper.hush(true)
