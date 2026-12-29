extends SceneTree
## Headless AI soak test (SYS-03): the AI drives 20 laps (closed tracks, one continuous run)
## or 20 A->B runs (sprint) on each placeholder track. "Stuck" = speed under 2 m/s for 5 s.
## A scripted player (arrows and handbrake only, scripted_player.gd) drives every race route too; the PLAYER line compares
## a tier F rival with it: SYS-03 wants the rival 2 to 8% slower on average.
## Exit code 1 on any stuck event, DNF or NaN. Run:
##   godot --headless --path . --script res://tests/soak/ai_soak.gd -- laps=20 seed=20261220
##   weather=rain drives it all on wet roads, season=winter on the winter's clean road (no patches).
## "pack" runs races instead (SYS-03): 6 cars on closed routes, 4 on sprints, real grid slots, collisions on, and prints
## the traffic metrics per tier. Optional: tiers=F,S routes=city:downtown_loop
##   godot --headless --path . --script res://tests/soak/ai_soak.gd -- pack

const ScriptedPlayer := preload("res://tests/soak/scripted_player.gd")
const DT := 1.0 / 60.0
const STUCK_SPEED := 2.0
const STUCK_TIME := 5.0
const MAX_RUN_S := 260.0

var laps_target := 20
var base_seed := 20261220
var car_id := 1
var _tracks := {}   # id -> Track (terrain loaded once; walls need it)


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("laps="):
			laps_target = int(a.substr(5))
		elif a.begins_with("car="):
			car_id = int(a.substr(4))
		elif a.begins_with("seed="):
			base_seed = int(a.substr(5))
	var per_car := OS.get_cmdline_user_args().has("cars=all")
	var physics := JsonData.load_physics()
	var surfaces := JsonData.load_file("res://data/surfaces.json")
	var ai_cfg := JsonData.load_file("res://data/ai.json")
	var car: CarStats = CarDb.load_file("res://data/cars.json").roster[car_id - 1]
	var failures := 0
	if OS.get_cmdline_user_args().has("pack"):
		_pack(physics, surfaces, ai_cfg)
		return
	if per_car:
		_per_car(physics, surfaces, ai_cfg)
		return
	var specs: Array = []
	var only: Array = []   # routes=city,coastal:bay_circuit runs a part of the list (several parts can run side by side)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("routes="):
			only = Array(a.substr(7).split(","))
	for rr in MapPack.all_routes():
		specs.append([rr.map + ":" + rr.route, false])
	for m in ["city", "suburban"]:
		if MapPack.exists(m):
			specs.append([m + ":pursuit", true])
	var ratios: Array[float] = []
	if not only.is_empty():
		specs = specs.filter(func(e: Array) -> bool: return only.any(func(o: String) -> bool: return str(e[0]).begins_with(o)))
	if not _all_load(specs.map(func(e: Array) -> String: return e[0])):
		return
	for entry in specs:
		var t0 := Time.get_ticks_msec()
		var r := _soak(entry[0], entry[1], physics, surfaces, ai_cfg, car)
		print("%-26s laps=%d stuck=%d dnf=%d nan=%d | lap min/avg/max %.1f/%.1f/%.1f s | drifting %.0f%% of time, dirt %.1f%%, max|beta| %.0f deg | respawns %d, wall hits %d | routes %s | %d ms" % [
			entry[0], r.laps, r.stuck, r.dnf, r.nan, r.tmin, r.tavg, r.tmax,
			r.drift_pct, r.dirt_pct, r.max_beta, r.respawns, r.wall_hits, str(r.variants), Time.get_ticks_msec() - t0])
		failures += r.stuck + r.dnf + r.nan
		if entry[1]:
			continue
		var p := _soak(entry[0], false, physics, surfaces, ai_cfg, car, true)
		failures += p.stuck + p.dnf + p.nan
		var slower: float = 100.0 * (r.tavg / maxf(p.tavg, 0.1) - 1.0)
		ratios.append(slower)
		print("PLAYER %-26s %.1f s | tier %s rival %+.1f%% | drifting %.0f%%, dirt %.1f%%, respawns %d, wall hits %d, points %d" % [
			entry[0], p.tavg, car.tier, slower, p.drift_pct, p.dirt_pct, p.respawns, p.wall_hits, int(p.points)])
	print("SOAK RIVAL GAP: " + ",".join(ratios.map(func(x: float) -> String: return "%.1f" % x)))
	print("SOAK RESULT: %s (%d failures, %d laps/runs per track, seed %d, car %d %s)" % ["PASS" if failures == 0 else "FAIL", failures, laps_target, base_seed, car_id, car.display_name])
	quit(0 if failures == 0 else 1)


func _soak(track_id: String, flee: bool, physics: Dictionary, surfaces: Dictionary, ai_cfg: Dictionary, car: CarStats,
		player: bool = false) -> Dictionary:
	var track := _track(track_id)
	var sim := VehicleSim.new()
	sim.configure(car, physics, surfaces)
	_wet(sim)
	sim.attach(track)
	var ai := AIDriver.new()
	ai.configure(ai_cfg, car.tier, base_seed, sim.model.top_speed)
	ai.flee = flee
	if flee:
		ai.routes = track.routes
	else:
		ai.race_on(track.road_width)
	if flee:
		return _soak_flee(track, sim, ai, track_id)
	var pilot: ScriptedPlayer = ScriptedPlayer.new() if player else null
	var res := {"laps": 0, "stuck": 0, "dnf": 0, "nan": 0, "tmin": INF, "tavg": 0.0, "tmax": 0.0,
		"drift_pct": 0.0, "dirt_pct": 0.0, "max_beta": 0.0, "variants": {}, "respawns": 0, "wall_hits": 0, "points": 0.0}
	var times: Array[float] = []
	var st := {"ticks": 0, "drift": 0, "dirt": 0, "slow": 0.0, "stuck_flag": false}
	var gap := 1000.0 if flee else 0.0
	var n := track.main.count

	if track.closed:
		var pose := track.grid_pose(track.player_slot)
		sim.place(pose.pos, pose.heading)
		ai.set_route(track.routes[0], pose.pos)
		if pilot:
			pilot.set_route(track.routes[0], pose.pos, track.road_width, ai_cfg)
		var t := 0.0
		var t_line := 0.0
		var crossings := 0
		var prev := sim.main_idx
		var used_alley := false
		while crossings < laps_target + 1 and t < MAX_RUN_S * (laps_target + 1):
			if pilot:
				pilot.drive(sim, DT)
			else:
				sim.drive_ai(ai, gap, DT)
			res.points += sim.last_points
			t += DT
			if not _tick_checks(sim, st, res, t, track_id, crossings):
				break
			if sim.main_idx > n * 0.5 and ai.route != track.routes[0]:   # variant is fixed for the whole lap
				used_alley = true
			if prev > n * 0.9 and sim.main_idx < n * 0.1:
				crossings += 1
				if crossings > 1:
					times.append(t - t_line)
					var key := "alley" if used_alley else "main"
					res.variants[key] = int(res.variants.get(key, 0)) + 1
					used_alley = false
				t_line = t
			prev = sim.main_idx
		res.laps = times.size()
		if crossings < laps_target + 1:
			res.dnf += 1
			print("  DNF on %s after %d laps (t=%.0f s)" % [track_id, times.size(), t])
	else:
		for run in laps_target:
			var pose := track.grid_pose(track.player_slot)
			sim.place(pose.pos, pose.heading)
			ai.set_route(track.routes[0], pose.pos)
			if pilot:
				pilot.set_route(track.routes[0], pose.pos, track.road_width, ai_cfg)
			var t := 0.0
			st.slow = 0.0
			st.stuck_flag = false
			while t < MAX_RUN_S and sim.main_idx < n - 3:
				if pilot:
					pilot.drive(sim, DT)
				else:
					sim.drive_ai(ai, gap, DT)
				res.points += sim.last_points
				t += DT
				if not _tick_checks(sim, st, res, t, track_id, run):
					break
			if sim.main_idx >= n - 3:
				times.append(t)
				res.laps += 1
			else:
				res.dnf += 1
				print("  DNF on %s run %d" % [track_id, run])
		res.variants["A-B"] = res.laps
	for x in times:
		res.tmin = minf(res.tmin, x)
		res.tmax = maxf(res.tmax, x)
		res.tavg += x / times.size()
	res.respawns = sim.respawns
	res.wall_hits = sim.wall_hits
	res.drift_pct = 100.0 * st.drift / maxi(st.ticks, 1)
	res.dirt_pct = 100.0 * st.dirt / maxi(st.ticks, 1)
	return res


func _track(id: String) -> Track:
	if not _tracks.has(id):
		var t := Track.new()
		t.load_from(TrackGen.track_data(id), false, true)
		_tracks[id] = t
	return _tracks[id]


## A soak on half a track passes for the wrong reason (no walls): quits with 1 when one of these did not load completely.
func _all_load(ids: Array) -> bool:
	for id in ids:
		if not _track(str(id)).loaded:
			printerr("SOAK RESULT: FAIL (%s did not load completely)" % id)
			quit(1)
			return false
	return true


## Returns false on NaN (abort run).
## weather=rain | storm (GDM-25): every car on the wet grip.
func _wet(sim: VehicleSim) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("weather="):
			sim.weather_cfg = Weather.load_config()
			sim.weather = a.substr(8)
		elif a.begins_with("season="):
			sim.weather_cfg = Weather.load_config()
			sim.season_road = Season.of(a.substr(7), "").road


func _tick_checks(sim: VehicleSim, st: Dictionary, res: Dictionary, t: float, track_id: String, lap: int) -> bool:
	var m := sim.model
	if is_nan(m.pos.x) or is_nan(m.vel.x):
		res.nan += 1
		return false
	st.ticks += 1
	if sim.surface_name == "dirt":
		st.dirt += 1
	if m.drifting:
		st.drift += 1
	res.max_beta = maxf(res.max_beta, absf(m.slip_deg()))
	if m.speed() < STUCK_SPEED and t > 3.0:
		st.slow += DT
		if st.slow >= STUCK_TIME and not st.stuck_flag:
			st.stuck_flag = true
			res.stuck += 1
			print("  STUCK on %s lap/run %d at t=%.1f pos=%s main_idx=%d" % [track_id, lap, t, str(m.pos), sim.main_idx])
	else:
		st.slow = 0.0
		st.stuck_flag = false
	return true


## Police Pursuit: the suspect follows a seeded random walk over the whole road network for 150 s, several runs.
func _soak_flee(track: Track, sim: VehicleSim, ai: AIDriver, track_id: String) -> Dictionary:
	var res := {"laps": 0, "stuck": 0, "dnf": 0, "nan": 0, "tmin": 150.0, "tavg": 150.0, "tmax": 150.0,
		"drift_pct": 0.0, "dirt_pct": 0.0, "max_beta": 0.0, "variants": {}, "respawns": 0, "wall_hits": 0}
	var st := {"ticks": 0, "drift": 0, "dirt": 0, "slow": 0.0, "stuck_flag": false}
	var km := 0.0
	for run in mini(laps_target, 5):
		var pose := track.grid_pose(1)
		sim.place(pose.pos, pose.heading)
		ai.set_route(track.routes[0], pose.pos)
		var t := 0.0
		st.slow = 0.0
		st.stuck_flag = false
		var last := sim.model.pos
		while t < 150.0:
			sim.drive_ai(ai, 1000.0, DT)
			t += DT
			km += sim.model.pos.distance_to(last) / 1000.0
			last = sim.model.pos
			if not _tick_checks(sim, st, res, t, track_id, run):
				break
		res.laps += 1
	res.variants["km driven"] = snappedf(km, 0.1)
	res.respawns = sim.respawns
	res.wall_hits = sim.wall_hits
	res.drift_pct = 100.0 * st.drift / maxi(st.ticks, 1)
	res.dirt_pct = 100.0 * st.dirt / maxi(st.ticks, 1)
	return res


const TARGETS := {"circuit": [45.0, 75.0], "sprint": [60.0, 100.0]}
const CHECK_ROUTES := [["closed_circuit:closed_circuit_lap", "circuit"], ["city:bridge_run", "sprint"], ["coastal:coastal_run", "sprint"], ["dirt_rally:dirt_rally_loop", "circuit"]]


## One lap / run for EVERY roster car (each driven by the AI at its own tier skill) on several routes:
## reports stuck or DNF cars and lap times outside the target window by name, then average time per tier.
func _per_car(physics: Dictionary, surfaces: Dictionary, ai_cfg: Dictionary) -> void:
	laps_target = 1
	var roster: Array[CarStats] = CarDb.load_file("res://data/cars.json").roster
	if not _all_load(CHECK_ROUTES.map(func(rc: Array) -> String: return rc[0])):
		return
	var by_tier := {}
	var problems: Array[String] = []
	var runs := 0
	for car in roster:
		for rc: Array in CHECK_ROUTES:
			var r := _soak(rc[0], false, physics, surfaces, ai_cfg, car)
			runs += 1
			var t: float = r.tavg
			var win: Array = TARGETS[rc[1]]
			var key := "%s %s" % [car.tier, rc[1]]
			by_tier.get_or_add(key, []).append(t)
			if r.stuck + r.dnf + r.nan > 0:
				problems.append("%s (%s %s): STUCK/DNF on %s" % [car.display_name, car.tier, car.category, rc[0]])
			elif t < win[0] * 0.95 or t > win[1] * 1.05:   # +-5% of the target window
				problems.append("%s (%s %s): %s %.1f s outside %d-%d s" % [car.display_name, car.tier, car.category, rc[0], t, win[0], win[1]])
	print("PER-CAR SOAK: %d cars, %d runs" % [roster.size(), runs])
	print("tier/mode      | avg lap s | min / max | target")
	var keys := by_tier.keys()
	keys.sort()
	for k in keys:
		var a: Array = by_tier[k]
		var mn := 999.0
		var mx := 0.0
		var sum := 0.0
		for x in a:
			mn = minf(mn, x)
			mx = maxf(mx, x)
			sum += x
		var w: Array = TARGETS[str(k).split(" ")[1]]
		print("%-14s | %8.1f  | %5.1f / %5.1f | %d-%d s" % [k, sum / a.size(), mn, mx, w[0], w[1]])
	for pr in problems:
		print("  PROBLEM: " + pr)
	print("PER-CAR RESULT: %s (%d problems)" % ["PASS" if problems.is_empty() else "ATTENTION", problems.size()])
	quit(0)


# --- pack mode --------------------------------------------------------------------------------------------

const PACK_ROUTES := ["closed_circuit:closed_circuit_lap", "mountain_pass:ridge_loop", "city:downtown_loop",
	"dirt_rally:dirt_rally_loop", "city:bridge_run", "coastal:coastal_run"]
const PACK_LAPS := 3
const CLOSE_M := 3.0       # "another car within 3 m" (centres)
const PASS_M := 2.0        # a swap of order counts once the passer leads by this much


func _pack(physics: Dictionary, surfaces: Dictionary, ai_cfg: Dictionary) -> void:
	var tiers: Array = ["F", "D", "C", "B", "A", "S"]
	var routes: Array = PACK_ROUTES
	for a in OS.get_cmdline_user_args():
		if a.begins_with("tiers="):
			tiers = Array(a.substr(6).split(","))
		elif a.begins_with("routes="):
			routes = Array(a.substr(7).split(","))
	if not _all_load(routes):
		return
	var db := CarDb.load_file("res://data/cars.json")
	var total := _pack_sum()
	var by_tier := {}
	for tier: String in tiers:
		var sum := _pack_sum()
		for r: String in routes:
			_pack_race(r, tier, physics, surfaces, ai_cfg, db.roster, sum)
		by_tier[tier] = sum
		for k: String in total:
			total[k] += sum[k]
		print("PACK %s: %s" % [tier, _pack_line(sum)])
	print("PACK ALL: %s" % _pack_line(total))
	var fails: int = total.stuck + total.dnf
	print("PACK RESULT: %s (%d races, seed %d)" % ["PASS" if fails == 0 else "FAIL", total.races, base_seed])
	quit(0 if fails == 0 else 1)


func _pack_sum() -> Dictionary:
	return {"races": 0, "ticks": 0, "lat_sq": 0.0, "close": 0, "bumps": 0, "car_laps": 0.0, "passes": 0, "races_passed": 0,
		"gap": 0.0, "lap_sum": 0.0, "lap_n": 0, "walls": 0, "stuck": 0, "dnf": 0, "respawns": 0}


func _pack_line(s: Dictionary) -> String:
	return "lateral RMS %.2f m | within 3 m %.1f%% | bumps/car/lap %.3f | overtakes/race %.1f (in %d of %d races) | finish gap %.1f s | lap avg %.2f s | wall hits %d | respawns %d | stuck %d | dnf %d" % [
		sqrt(s.lat_sq / maxi(s.ticks, 1)), 100.0 * s.close / maxi(s.ticks, 1), s.bumps / maxf(s.car_laps, 1.0),
		float(s.passes) / maxi(s.races, 1), s.races_passed, s.races, s.gap / maxi(s.races, 1), s.lap_sum / maxi(s.lap_n, 1),
		s.walls, s.respawns, s.stuck, s.dnf]


## One race, car 0 in the player slot (the same driver with catch-up off) and the rivals in the other grid slots.
func _pack_race(track_id: String, tier: String, physics: Dictionary, surfaces: Dictionary, ai_cfg: Dictionary,
		roster: Array, sum: Dictionary) -> void:
	var track := _track(track_id)
	var rival_n := 5 if track.closed else 3
	var pool: Array = roster.filter(func(c: CarStats) -> bool: return c.tier == tier)
	var proxy: CarStats = pool[pool.size() / 2]
	var others: Array = pool.filter(func(c: CarStats) -> bool: return c != proxy)
	if others.is_empty():
		others = [proxy]
	var ids: Array = Matchmaking.pick(others, proxy.performance_rating, rival_n)
	var n := rival_n + 1
	var laps := PACK_LAPS if track.closed else 1
	var sims: Array[VehicleSim] = []
	var ais: Array[AIDriver] = []
	var prog: Array[RaceProgress] = []
	var slot := track.player_slot
	for i in n:
		var sim := VehicleSim.new()
		sim.configure(proxy if i == 0 else roster[int(ids[(i - 1) % ids.size()]) - 1], physics, surfaces)
		_wet(sim)
		sim.attach(track)
		sim.auto_respawn = true
		if i > 0:
			slot = (slot + 1) % track.grid_slots.size()
		var pose := track.grid_pose(slot)
		sim.place(pose.pos, pose.heading)
		var ai := AIDriver.new()
		ai.configure(ai_cfg, tier, base_seed + i * 7919, sim.model.top_speed)
		if i == 0:
			ai.rubber_enabled = false
		ai.race_on(track.road_width)
		ai.set_personality(base_seed, i)
		if i > 0:
			ai.gap_target = AIDriver.gap_targets(ai_cfg, rival_n, base_seed)[i - 1]
		ai.set_route(track.routes[0], pose.pos)
		var rp := RaceProgress.new()
		rp.configure(track.main.length, track.closed, track.checkpoints_s, laps, 14.0)
		var s0 := float(track.grid_slots[slot][0])
		rp.reset(fposmod(s0, track.main.length) if track.closed else s0)
		sims.append(sim)
		ais.append(ai)
		prog.append(rp)
	var field := AiField.new()
	field.setup(n, track.main.length, track.closed)
	for i in n:
		ais[i].field = field
		ais[i].me = i
	var cc: Dictionary = physics.walls.collision
	var bumped: Array[int] = []
	var live: Array[VehicleSim] = []
	var order := {}          # pair -> which of the two leads
	var slow := PackedFloat32Array()
	slow.resize(n)
	var lap_t := PackedFloat32Array()
	lap_t.resize(n)
	lap_t.fill(0.0 if not track.closed else -1.0)
	var finish: Array[float] = []
	var passes := 0
	var t := 0.0
	while finish.size() < n and t < MAX_RUN_S * laps:
		t += DT
		live.clear()
		for i in n:
			field.set_car(i, track.main, sims[i].model.pos, sims[i].main_idx, sims[i].model.speed())
		for i in n:
			sims[i].drive_ai(ais[i], prog[i].unwrapped - prog[0].unwrapped, DT)   # finished cars drive on, as in the race
			if not prog[i].finished:
				live.append(sims[i])   # but they no longer collide or count
		for i in n:
			var rp := prog[i]
			if rp.finished:
				continue
			var was_armed := rp.armed
			var ev := rp.update(track.main.s_of(sims[i].main_idx), sims[i].main_lat)
			if track.closed and not was_armed and rp.armed:
				lap_t[i] = t
			if ev == "lap" or ev == "finish":
				sum.lap_sum += t - lap_t[i]
				sum.lap_n += 1
				lap_t[i] = t
			elif ev == "lap_invalid":
				lap_t[i] = t
			if rp.finished:
				finish.append(t)
				sum.bumps += sims[i].car_bumps
				sum.walls += sims[i].wall_hits
				sum.respawns += sims[i].respawns
		CarCollision.resolve_all(live, cc, bumped)
		for i in n:
			if prog[i].finished:
				continue
			var m := sims[i].model
			var idx := sims[i].main_idx
			var tan: Vector2 = track.main.tangents[idx]
			var lat := (m.pos - track.main.points[idx]).dot(Vector2(-tan.y, tan.x))
			sum.ticks += 1
			sum.lat_sq += lat * lat
			for j in n:
				if j != i and not prog[j].finished and m.pos.distance_squared_to(sims[j].model.pos) < CLOSE_M * CLOSE_M:
					sum.close += 1
					break
			if m.speed() < STUCK_SPEED and t > 3.0:
				slow[i] += DT
				if slow[i] >= STUCK_TIME and slow[i] - DT < STUCK_TIME:
					sum.stuck += 1
					print("  STUCK %s %s car %d t=%.1f main_idx=%d" % [track_id, tier, i, t, idx])
			else:
				slow[i] = 0.0
			for j in range(i + 1, n):
				if prog[j].finished:
					continue
				var d := prog[i].unwrapped - prog[j].unwrapped
				if absf(d) > PASS_M:
					var key := i * 16 + j
					var lead := signi(int(signf(d)))
					if order.has(key) and order[key] != lead:
						passes += 1
					order[key] = lead
	sum.races += 1
	sum.passes += passes
	sum.races_passed += 1 if passes > 0 else 0
	for i in n:
		if not prog[i].finished:
			sum.bumps += sims[i].car_bumps
			sum.walls += sims[i].wall_hits
			sum.respawns += sims[i].respawns
		sum.car_laps += maxf(prog[i].unwrapped / track.main.length, 0.0)
	if finish.size() < n:
		sum.dnf += n - finish.size()
		print("  DNF %s %s: %d cars" % [track_id, tier, n - finish.size()])
		for i in n:
			if not prog[i].finished:
				var m := sims[i].model
				print("    car %d laps %d next_cp %d armed %s at %s speed %.1f road_lat %.1f in wall %s main_idx %d" % [i, prog[i].laps_done, prog[i].next_cp, prog[i].armed, str(m.pos), m.speed(), sims[i].road_lat, track.wall_at(m.pos + m.vel / 60.0, sims[i].road_lat), sims[i].main_idx])
	if finish.size() > 1:
		sum.gap += finish[finish.size() - 1] - finish[0]
