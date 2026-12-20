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


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("laps="):
			laps_target = int(a.substr(5))
		elif a.begins_with("car="):
			car_id = int(a.substr(4))
		elif a.begins_with("seed="):
			base_seed = int(a.substr(5))
	var physics := JsonData.load_physics()
	var surfaces := JsonData.load_file("res://data/surfaces.json")
	var ai_cfg := JsonData.load_file("res://data/ai.json")
	var car: CarStats = CarDb.load_file("res://data/cars.json").roster[car_id - 1]
	var failures := 0
	var specs: Array = []
	for rr in MapPack.all_routes():
		specs.append([rr.map + ":" + rr.route, false])
	for m in ["city", "suburban"]:
		if MapPack.exists(m):
			specs.append([m + ":pursuit", true])
	for entry in specs:
		var t0 := Time.get_ticks_msec()
		var r := _soak(entry[0], entry[1], physics, surfaces, ai_cfg, car)
		print("%-26s laps=%d stuck=%d dnf=%d nan=%d | lap min/avg/max %.1f/%.1f/%.1f s | drifting %.0f%% of time, dirt %.1f%%, max|beta| %.0f deg | routes %s | %d ms" % [
			entry[0], r.laps, r.stuck, r.dnf, r.nan, r.tmin, r.tavg, r.tmax,
			r.drift_pct, r.dirt_pct, r.max_beta, str(r.variants), Time.get_ticks_msec() - t0])
		failures += r.stuck + r.dnf + r.nan
	print("SOAK RESULT: %s (%d failures, %d laps/runs per track, seed %d, car %d %s)" % ["PASS" if failures == 0 else "FAIL", failures, laps_target, base_seed, car_id, car.display_name])
	quit(0 if failures == 0 else 1)


func _soak(track_id: String, flee: bool, physics: Dictionary, surfaces: Dictionary, ai_cfg: Dictionary, car: CarStats) -> Dictionary:
	var track := Track.new()
	track.load_from(TrackGen.track_data(track_id), false, false)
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
		"drift_pct": 0.0, "dirt_pct": 0.0, "max_beta": 0.0, "variants": {}}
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
	res.drift_pct = 100.0 * st.drift / maxi(st.ticks, 1)
	res.dirt_pct = 100.0 * st.dirt / maxi(st.ticks, 1)
	return res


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
		"drift_pct": 0.0, "dirt_pct": 0.0, "max_beta": 0.0, "variants": {}}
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
	res.drift_pct = 100.0 * st.drift / maxi(st.ticks, 1)
	res.dirt_pct = 100.0 * st.dirt / maxi(st.ticks, 1)
	return res
