class_name RaceTraffic
extends RefCounted
## What a race puts on the road besides its racers: police, traffic, hazards, the train and the guests.
## Split from RaceDirector (CODE-01); `d` is the race it works for.

var d: RaceDirector


func _init(director: RaceDirector) -> void:
	d = director


## The highest heat of this race, 0 = no police: the story's own choice, or the roll kept for the route.
func _police_heat(event: Dictionary) -> int:
	for a in OS.get_cmdline_user_args():   # dev: police=3
		if a.begins_with("police="):
			return int(a.substr(7)) if d.mode_id in ["circuit", "sprint"] else 0
	if not d.mode_id in ["circuit", "sprint"] or d._duel or d.rivals.is_empty() and d.ctx.get("kind", "") != "lesson":
		return 0
	if not d.ctx.is_empty():
		return int(d.ctx.get("police", 0))
	if event.is_empty() or d.bot_enabled:
		return 0
	var had := GameState.profile.police.has(str(event.track))
	var yes := PoliceRules.for_route(GameState.profile, str(event.track), d._night_race, RandomNumberGenerator.new())
	if not had:
		GameState.save()
	return PoliceRules.unlocked_heat(GameState.profile, Config.tiers) if yes else 0


func _call_police(most: int) -> void:
	if d.ctx.get("kind", "") != "lesson":   # a lesson lays strips and blocks itself, whatever the player has unlocked
		most = mini(most, PoliceRules.unlocked_heat(GameState.profile, Config.tiers))
	if most <= 0:
		return
	var best: CarStats = Config.car(d.rivals[0].car_id if not d.rivals.is_empty() else d.player.car_id)
	for r in d.rivals:   # as quick as the best rival
		if Config.car(r.car_id).total_rating() > best.total_rating():
			best = Config.car(r.car_id)
	d.police = PoliceChase.new()
	d.add_child(d.police)
	await d.police.setup(d, d._tier, best, most, d._seed)
	for c in d.police.cars:
		d._give_grip(c)
	d._rec_cars.append_array(d.police.cars)
	if d._rec != null:
		d._rec.setup(d._rec_cars.size(), d._rec.hz, float(Config.feedback.get("replay", {}).get("minutes", 10.0)), d._rec.snap_m)
	d.hud.set_police(d.police.cars)
	d.police.heat_changed.connect(func(h: int) -> void:
		d.hud.set_heat(h)
		d.hud.alert(["", "Heat 1: Precinct patrol on your tail", "Heat 2: Interceptor SUVs deployed", "Heat 3: High-speed unit, chopper, spikes & SWAT"][h], "blue", 2.8)
		Haptics.pulse("boost"))
	d.police.heat_progress.connect(func(h: int, prog: float, capped: bool) -> void:
		d.hud.set_heat(h, prog, capped))
	d.police.cut.connect(func(i: int, what: String) -> void:
		if i == 0 and what == "flat":
			AudioManager.sfx("spike_hit")
			d.hud.alert("Flat tyres: slow for %d s" % int(PoliceRules.config().spikes.flat_s), "red", 2.0)
			d._impact_fx("hit", false)
		elif i > 0 and what != "wall" and d._car(i).driver_name != "":
			d.hud.alert("%s hit the %s" % [d._car(i).driver_name, "spikes" if what == "flat" else "roadblock"], "gold", 2.0))
	if d.bot_enabled:
		d.police.heat_changed.connect(func(h: int) -> void: print("POLICE %.1f heat %d" % [d.race_time, h]))
		d.police.cut.connect(func(i: int, what: String) -> void: print("POLICE %.1f racer %d %s %s" % [d.race_time, i, d.police.hazard.kind, what]))
	if d._field.count > 0:
		_size_field()


func _traffic_wanted() -> bool:
	for a in OS.get_cmdline_user_args():   # dev: traffic=0
		if a == "traffic=0":
			return false
	return not d._scripted


func _bring_traffic() -> void:
	var on: bool = (d.mode_id == "sprint" or d.chase and not d.track.closed) and RoadTraffic.config().sprint.maps.has(d.track.map_id) and _traffic_wanted() \
			and not bool(d.ctx.get("ranked", false)) and not d.ctx.get("king", false) and not d._duel
	if not on:
		return
	d.road_traffic = RoadTraffic.new()
	d.add_child(d.road_traffic)
	await d.road_traffic.setup_road(d.track, d.traffic_ids(3), d._seed)
	d.extra_cars = d.road_traffic.cars


func _bring_hazards() -> void:
	var set_data := MapSet.of(d.track.map_id)
	if set_data.get("traffic", {}).get("forklift_crossings", []).is_empty() and set_data.get("crane_loads", []).is_empty() or not _traffic_wanted() \
			or bool(d.ctx.get("ranked", false)) or d.ctx.get("king", false) or d._duel \
			or str(d._quest.get("mode", "")) == "time_trial" or str(d._quest.get("id", "")) == "tutorial" or d.ctx.get("kind", "") == "lesson":
		return
	d.hazards = SetHazards.new()
	d.add_child(d.hazards)
	d.hazards.setup(d.track)
	for c in d._all_cars():
		d._hazard_sims.append(c.sim)
	d.hazards.tick(0.0, [])


func _bring_train() -> void:
	d.jump = JumpRecord.make(d.track, float(GameState.profile.jumps.get(d._tier, 0.0)))
	if not SetTrain.on(d.track.map_id):
		return
	d.train = SetTrain.new()
	d.add_child(d.train)
	d.train.setup(d.track, d.track.track_id.get_slice(":", 1))


func _tick_train() -> void:
	var left := INF if d.track.closed else d.track.main.length - d.track.main.s_of(d.player.sim.main_idx)
	var sims: Array = []
	for c in d._all_cars():
		sims.append(c.sim)
	d.train.tick(d.race_time, left, d.player.model.speed(), sims)


## Moves the traffic, after telling it what else is on the road, and hits whoever runs into it.
func _tick_traffic(dt: float) -> void:
	var flow := d.road_traffic.flow
	flow.clear_others()
	flow.player_pos = d.player.model.pos
	flow.player_vel = d.player.model.vel
	for i in d.rivals.size() + 1:
		var c := d._car(i)
		flow.add_other(c.model.pos, c.model.vel, 0.9, 2.1)
	if d._pursuit:
		flow.add_siren(d.player.model.pos)   # the player is the police here
	if d.police != null:
		for i in d.police.cars.size():
			if d.police.active(i):
				flow.add_other(d.police.cars[i].model.pos, d.police.cars[i].model.vel, 0.9, 2.1)
				flow.add_siren(d.police.cars[i].model.pos)
	var block: RoadHazard = d.police.hazard if d.police != null else (d.tools.hazard if d.tools != null else null)
	if d.hazards != null:
		for l: Dictionary in d.hazards.loads:   # traffic stops behind a hanging load
			if l.over:
				flow.add_other(l.pos, Vector2.ZERO, 1.25, 3.0)
	if block != null and block.visible and block.kind == RoadHazard.BLOCK:
		flow.add_other(block.path.pos_at_s(block.s), Vector2.ZERO, d.track.road_width * 0.5, 0.8)
	var back := INF
	var at := 0.0
	if not d._pursuit:
		for i in d.progress.size():
			if d.finish_time[i] == INF:
				back = minf(back, d.progress[i].unwrapped)
		at = d.progress[0].unwrapped
		back = maxf(back, at - 250.0)
	elif d.chase:
		at = d.track.main.s_of(d.player.sim.main_idx)
		back = at
	d.road_traffic.tick(dt, back, at)
	for i in d.rivals.size() + 1:
		var rsim := d._car(i).sim
		if d.road_traffic.touch_cargo(rsim) and i == 0:
			d._impact_fx("hit", false)
		if d.road_traffic.touch(rsim) and i == 0:
			var psim := d.player.sim
			if psim.smack_last == "forklift" and psim.smack_event == "heavy":
				continue   # _smack_feedback handles forklift clang + CRASH hit-stop
			var idx := d.road_traffic.last_hit_index
			var hit_at := d.player.position
			var hit_paint := Color(0.7, 0.7, 0.7)
			var horn := "horn_car"
			if idx >= 0 and idx < d.road_traffic.cars.size():
				var tc := d.road_traffic.flow.cars[idx]
				hit_at = (d.player.position + d.road_traffic.cars[idx].position) * 0.5
				hit_paint = d.road_traffic.cars[idx].paint_color()
				horn = "horn_truck" if tc.kind in RoadTraffic.HEAVY_KINDS else "horn_car"
			d._impact_fx("bump", false, psim.last_closing, hit_at, psim.model.vel, hit_paint, horn)
			psim.consume_wall_event()
	if d.police != null:
		for i in d.police.cars.size():
			if d.police.active(i):
				d.road_traffic.touch_cargo(d.police.cars[i].sim)


## What the rivals see: the racers, then the traffic, then the police.
func _size_field() -> void:
	var n := d.rivals.size() + 1
	d._field.setup(n + (d.road_traffic.cars.size() if d.road_traffic != null else 0) + (d.police.cars.size() if d.police != null else 0), d.track.main.length, d.track.closed)
	if d.police != null:
		for i in d.police.cars.size():
			d.police.cars[i].ai.field = d._field
			d.police.cars[i].ai.me = d._field.count - d.police.cars.size() + i


func _tick_guests(dt: float) -> void:
	d.lit_up = false
	var k := d.rivals.size() + 1
	if d.road_traffic != null:
		_tick_traffic(dt)
		for c in d.road_traffic.flow.cars:   # one coming the other way has a speed below 0
			if not c.live:
				d._field.s[k] = NAN
			elif c.state == TrafficFlow.LOOSE:
				var idx := d.track.main.nearest_index(c.pos, -1)
				d._field.set_car(k, d.track.main, c.pos, idx, c.vel.dot(d.track.main.tangents[idx]))
			else:
				d._field.s[k] = c.s
				d._field.lat[k] = c.lat * c.dir
				d._field.speed[k] = c.speed * c.dir
			k += 1
	if d.police != null:
		for i in d.police.cars.size():
			var c := d.police.cars[i]
			if d.police.active(i):
				d._field.set_car(k + i, d.track.main, c.model.pos, c.sim.main_idx, c.model.speed())
			else:
				d._field.s[k + i] = NAN
		d.police.tick(dt)
		_warn(d.police.hazard, d.track.main.s_of(d.player.sim.main_idx), d.track.main)


## GDM-31: the message about what stands ahead, with the side to take, and its place on the map.
func _warn(h: RoadHazard, s: float, path: PathSamples) -> void:
	d.hud.set_hazard(h)
	if h == null:
		return
	if h.broken and d._rec != null:
		for m in d._rec.marks:
			if m.get("node") == h and m.broken == INF:
				m.broken = d.race_time
	var g := h.s - s
	if path.closed:
		g = wrapf(g, -path.length * 0.5, path.length * 0.5)
	var c: Dictionary = PoliceRules.config().block if h.kind == RoadHazard.BLOCK else PoliceRules.config().spikes
	if g > 3.0 and g <= float(c.warn_m):
		d.hud.alert("%s %d m, keep %s" % ["Roadblock" if h.kind == RoadHazard.BLOCK else "Spikes", maxi(roundi(g / 10.0) * 10, 10), "right" if h.side > 0 else "left"], "red", 0.3)


func _on_knocked(id: int, vel: Vector2) -> void:
	if d._rec != null:
		d._rec.add_knock(d.race_time, id, vel)


func _on_smacks_restored() -> void:
	if d._rec != null:
		d._rec.add_knock(d.race_time, -1, Vector2.ZERO)


func _on_vehicle_knocked(idx: int, is_forklift: bool, vel: Vector2, side: float, origin: Vector2, base_heading: float) -> void:
	if d._rec == null or d.road_traffic == null or idx < 0 or idx >= d.road_traffic.cars.size():
		return
	var rec_i := d._rec_cars.find(d.road_traffic.cars[idx])
	if rec_i >= 0:
		d._rec.add_vehicle_knock(d.race_time, 0 if is_forklift else 2, rec_i, vel, side, origin, base_heading)


func _on_forklift_tipped(idx: int, vel: Vector2, side: float, origin: Vector2, base_heading: float) -> void:
	if d._rec != null:
		d._rec.add_vehicle_knock(d.race_time, 1, idx, vel, side, origin, base_heading)


## Remembers a roadblock or strip for the replay.
func mark(h: RoadHazard) -> void:
	if d.bot_enabled:
		print("POLICE %.1f %s at %d, free side %d" % [d.race_time, h.kind, int(h.s), h.side])
	if d._rec != null:
		d._rec.marks.append({"kind": h.kind, "s": h.s, "side": h.side, "path": h.path, "from": d.race_time, "to": INF, "broken": INF, "node": h})


func mark_gone(h: RoadHazard) -> void:
	if d._rec != null:
		for m in d._rec.marks:
			if m.get("node") == h:
				m.to = d.race_time
				m.erase("node")
