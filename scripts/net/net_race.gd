class_name NetRace
extends RefCounted
## NET-03, NET-04, NET-08 an online race as the race scene sees it. RaceDirector keeps its own cars, lap counting and HUD;
## this class sits beside it and does three things: sends the player's car (and, on the room owner's phone, the AI cars)
## 15 times a second, poses every other car from what arrived, and reports checkpoints and the finish. Hooks in
## RaceDirector call it where `net != null`; offline races never touch it.

var d: RaceDirector
var client: NetClient
var spec: Dictionary = {}
var rows: Array[Dictionary] = []          # the other seats, in grid order: {seat, name, car, grid, ai}
var my_grid := 0
var my_seat := 0
var contact := true
var ai_owner := false
var tier := "F"
var finished := false
var results: Dictionary = {}
var _respawns := 0
var _resp_until := 0.0
var _ai_done: Dictionary = {}
var _backgrounded_at := -1.0


func _init(p_client: NetClient) -> void:
	client = p_client
	spec = p_client.spec
	my_seat = int(spec.get("you", -1))
	var room: Dictionary = spec.get("room", {})
	contact = bool(room.get("contact", true))
	tier = str(room.get("tier", "F"))
	ai_owner = int(spec.get("owner", -1)) == my_seat
	var all: Array = spec.get("rows", [])
	all.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.grid) < int(b.grid))
	var rng := RandomNumberGenerator.new()
	rng.seed = int(room.get("seed", 1))
	var pool: Array[int] = []
	for c: CarStats in Config.roster:
		if c.tier == tier and not c.special:
			pool.append(c.id)
	for r: Dictionary in all:
		if int(r.seat) == my_seat:
			my_grid = int(r.grid)
			continue
		var row := r.duplicate()
		if bool(row.ai):   # the same car on every phone: drawn from the room's seed
			row["car"] = pool[rng.randi() % pool.size()] if not pool.is_empty() else 1
		rows.append(row)
	client.results_in.connect(_on_results)
	client.taunt_in.connect(_on_taunt_in)


func send_taunt(payload: Dictionary) -> void:
	if client != null:
		client.send_taunt(payload)


func _on_taunt_in(t: Dictionary) -> void:
	if d == null or not is_instance_valid(d):
		return
	var resolved := SocialText.resolve_taunt_packet(t)
	var seat_id := int(t.get("seat", -1))
	var sender_name := str(t.get("name", "Driver"))
	var dist_lbl := "You"
	if seat_id != my_seat:
		dist_lbl = _distance_label_for_seat(seat_id)
	d.show_online_taunt(sender_name, dist_lbl, str(resolved.glyph), str(resolved.text), str(resolved.sfx))


func _distance_label_for_seat(seat_id: int) -> String:
	if d == null or d.player == null:
		return "On track"
	for i in rows.size():
		if int(rows[i].seat) == seat_id and i < d.rivals.size():
			var c: CarController = d.rivals[i]
			var rel := c.model.pos - d.player.model.pos
			var dist := roundi(rel.length())
			var fwd := Vector2(sin(d.player.model.heading), -cos(d.player.model.heading))
			return "%dm ahead" % dist if rel.dot(fwd) >= 0.0 else "%dm behind" % dist
	return "On track"


func rival_count() -> int:
	return rows.size()


func rival_car_ids() -> Array[int]:
	var out: Array[int] = []
	for r in rows:
		out.append(int(r.car))
	return out


func rival_name(i: int) -> String:
	return str(rows[i].name)


## True where this phone steers rival i: an AI car, on the room owner's phone.
func drives(i: int) -> bool:
	return bool(rows[i].ai) and ai_owner


func countdown_s() -> float:
	var m := client.race_ms()
	return 99.0 if m == -INF else -m / 1000.0


func race_s() -> float:
	return maxf(client.race_ms() / 1000.0, 0.0)


# --- every frame ------------------------------------------------------------------------------------------------------

## Poses the cars that other phones drive and copies their progress into the race's counters.
func pose(dt: float) -> void:
	var now := client.race_ms()
	for i in rows.size():
		if drives(i):
			continue
		var c := d.rivals[i]
		var blend: NetBlend = client.cars.get(int(rows[i].seat))
		if blend == null or blend.last.is_empty():
			continue
		var shown := blend.step(now, dt)
		var st := blend.last
		var flags := int(st.flags)
		if bool(shown.gone) or bool(shown.fade):
			flags |= RaceRecording.AWAY
		c.show_pose(blend.pos, blend.heading, blend.vel, float(st.steer), flags, 1.0, blend.snapped)
		if c.police:
			c.set_siren((flags & NetCodec.F_SIREN) != 0 and not (bool(shown.gone) or bool(shown.fade)), true)
		var immob_flag := (flags & NetCodec.F_IMMOBILIZED) != 0
		var spike_flag := (flags & NetCodec.F_SPIKED) != 0
		c.sim.immobilize_t = 0.2 if (immob_flag or spike_flag) else 0.0
		c.sim.immobilize_kind = "spikes" if spike_flag else ("crash" if immob_flag else "")
		c.set_hazard_smoke(immob_flag or spike_flag)
		var rp := d.progress[i + 1]
		rp.unwrapped = float(st.s) - 200.0
		rp.laps_done = int(st.lap)
		if int(st.flags) & NetCodec.F_FINISHED != 0 and not rp.finished:
			rp.finished = true
			d.finish_time[i + 1] = d.race_time


func _state_of(c: CarController, seat: int, rp: RaceProgress, extra_flags := 0) -> Dictionary:
	var m := c.model
	var flags := extra_flags
	if m.drifting:
		flags |= RaceRecording.DRIFT
	if c.sim.braking:
		flags |= RaceRecording.BRAKE
	if c.sim.nitrous.active_left > 0.0:
		flags |= RaceRecording.BOOST
	if c.gutter_side > 0.0:
		flags |= RaceRecording.GUTTER_R
	elif c.gutter_side < 0.0:
		flags |= RaceRecording.GUTTER_L
	if c.police and c.siren_on:
		flags |= NetCodec.F_SIREN
	if c.sim.immobilize_t > 0.0:
		flags |= NetCodec.F_SPIKED if c.sim.immobilize_kind == "spikes" else NetCodec.F_IMMOBILIZED
	if rp.finished or (c == d.player and finished):
		flags |= NetCodec.F_FINISHED | RaceRecording.BRAKE
	if c.sim.respawns != _respawns and c == d.player:
		_respawns = c.sim.respawns
		_resp_until = d.race_time + 0.6
	if c == d.player and d.race_time < _resp_until:
		flags |= NetCodec.F_RESPAWN
	return {"seat": seat, "x": m.pos.x, "y": m.pos.y, "h": m.heading, "vx": m.vel.x, "vy": m.vel.y, "steer": c.sim.steer, "flags": flags,
		"s": maxf(rp.unwrapped + 200.0, 0.0), "lap": rp.laps_done, "hp": 255}


## Sends this phone's car, and the AI cars it owns. At most send_hz a second.
func send() -> void:
	if client.send_state(_state_of(d.player, my_seat, d.progress[0])):
		for i in rows.size():
			if drives(i):
				var rp := d.progress[i + 1]
				client.send_ai_state(_state_of(d.rivals[i], int(rows[i].seat), rp))
				if rp.finished and not _ai_done.has(i):
					_ai_done[i] = true
					client.send_finish(d.finish_time[i + 1] * 1000.0, 0.0, int(rows[i].seat))


## What RaceDirector._player_event saw.
func on_event(ev: String) -> void:
	var rp := d.progress[0]
	match ev:
		"checkpoint":
			client.send_cp(rp.next_cp - 1, rp.laps_done)
		"lap":
			client.send_cp(rp.cps.size(), rp.laps_done - 1)
		"finish":
			finished = true
			client.send_finish(d.race_time * 1000.0)
		"missed":
			_resp_until = d.race_time + 0.6


func _on_results(r: Dictionary) -> void:
	results = r
	if d != null and is_instance_valid(d):
		d.net_results(r)


func leave() -> void:
	client.leave()


## The phone went to the background; coming back after background_leave_ms counts as leaving the race (NET-04 7).
func backgrounded(on: bool) -> bool:
	if on:
		_backgrounded_at = Time.get_ticks_msec()
		return false
	var away := Time.get_ticks_msec() - _backgrounded_at if _backgrounded_at >= 0.0 else 0.0
	_backgrounded_at = -1.0
	return away > float(client.cfg.get("background_leave_ms", 10000))
