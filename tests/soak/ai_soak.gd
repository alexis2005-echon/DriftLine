extends SceneTree
## Headless AI soak test (SYS-03): the AI drives 20 laps (closed tracks, one continuous run)
## or 20 A->B runs (sprint) on each placeholder track. "Stuck" = speed under 2 m/s for 5 s.
## Exit code 1 on any stuck event, DNF or NaN. Run:
##   godot --headless --path . --script res://tests/soak/ai_soak.gd -- laps=20 seed=20261220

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
	if per_car:
		_per_car(physics, surfaces, ai_cfg)
		return
	var specs: Array = []
	for rr in MapPack.all_routes():
		specs.append([rr.map + ":" + rr.route, false])
	for m in ["city", "suburban"]:
		if MapPack.exists(m):
			specs.append([m + ":pursuit", true])
	for entry in specs:
		var t0 := Time.get_ticks_msec()
		var r := _soak(entry[0], entry[1], physics, surfaces, ai_cfg, car)
		print("%-26s laps=%d stuck=%d dnf=%d nan=%d | lap min/avg/max %.1f/%.1f/%.1f s | drifting %.0f%% of time, dirt %.1f%%, max|beta| %.0f deg | respawns %d, wall hits %d | routes %s | %d ms" % [
			entry[0], r.laps, r.stuck, r.dnf, r.nan, r.tmin, r.tavg, r.tmax,
			r.drift_pct, r.dirt_pct, r.max_beta, r.respawns, r.wall_hits, str(r.variants), Time.get_ticks_msec() - t0])
		failures += r.stuck + r.dnf + r.nan
	print("SOAK RESULT: %s (%d failures, %d laps/runs per track, seed %d, car %d %s)" % ["PASS" if failures == 0 else "FAIL", failures, laps_target, base_seed, car_id, car.display_name])
	quit(0 if failures == 0 else 1)


func _soak(track_id: String, flee: bool, physics: Dictionary, surfaces: Dictionary, ai_cfg: Dictionary, car: CarStats) -> Dictionary:
	var track := _track(track_id)
	var sim := VehicleSim.new()
	sim.configure(car, physics, surfaces)
	sim.attach(track)
	var ai := AIDriver.new()
	ai.configure(ai_cfg, "F", base_seed, sim.model.top_speed)
	ai.flee = flee
	if flee:
		ai.routes = track.routes
	if flee:
		return _soak_flee(track, sim, ai, track_id)
	var res := {"laps": 0, "stuck": 0, "dnf": 0, "nan": 0, "tmin": INF, "tavg": 0.0, "tmax": 0.0,
		"drift_pct": 0.0, "dirt_pct": 0.0, "max_beta": 0.0, "variants": {}, "respawns": 0, "wall_hits": 0}
	var times: Array[float] = []
	var st := {"ticks": 0, "drift": 0, "dirt": 0, "slow": 0.0, "stuck_flag": false}
	var gap := 1000.0 if flee else 0.0
	var n := track.main.count

	if track.closed:
		var pose := track.grid_pose(track.player_slot)
		sim.place(pose.pos, pose.heading)
		ai.set_route(track.routes[0], pose.pos)
		var t := 0.0
		var t_line := 0.0
		var crossings := 0
		var prev := sim.main_idx
		var used_alley := false
		while crossings < laps_target + 1 and t < MAX_RUN_S * (laps_target + 1):
			sim.drive_ai(ai, gap, DT)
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
			var t := 0.0
			st.slow = 0.0
			st.stuck_flag = false
			while t < MAX_RUN_S and sim.main_idx < n - 3:
				sim.drive_ai(ai, gap, DT)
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


## Returns false on NaN (abort run).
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
	var by_tier := {}
	var problems: Array[String] = []
	var runs := 0
	for car in roster:
		for rc: Array in CHECK_ROUTES:
			if rc[0].begins_with("dirt_rally") and not Access.can_enter(car, "dirt", JsonData.load_file("res://data/access.json")).ok:
				continue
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
