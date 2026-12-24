extends SceneTree
## ENV-00 probe: how much of the time in a sharp corner (radius under 25 m) does a steer-only driver (the AI, with the
## auto-brake) spend drifting? A drift is "needed" when plain steering cannot hold the corner. Runs the AI for laps on every
## route and reports, per route and in total, the share of corner time spent drifting and the lap time.
## Overrides to try numbers without editing data/physics.json:
## driver=ai uses the AI's own speed instead of the player auto-brake.
##   godot --headless --path . --script res://tests/soak/corner_probe.gd -- allow=0.35 grip=7.0 laps=2
## allow = autobrake.drift_allowance, grip = drift.grip_high. Prints one PROBE line per route and a PROBE TOTAL line.

const DT := 1.0 / 60.0

var laps := 2
var player_brain := true   # steer-only player: the AI steering line, speed from the player auto-brake (driver=ai uses the AI speed)
var _tracks := {}


func _init() -> void:
	var physics := JsonData.load_physics()
	var surfaces := JsonData.load_file("res://data/surfaces.json")
	var ai_cfg := JsonData.load_file("res://data/ai.json")
	for a in OS.get_cmdline_user_args():
		if a.begins_with("laps="):
			laps = int(a.substr(5))
		elif a.begins_with("allow="):
			physics.autobrake["drift_allowance"] = float(a.substr(6))
		elif a == "driver=ai":
			player_brain = false
		elif a.begins_with("grip="):
			physics.drift["grip_high"] = float(a.substr(5))
	var car: CarStats = CarDb.load_file("res://data/cars.json").roster[0]
	var tot_corner := 0
	var tot_drift := 0
	var worst_lap := 0.0
	for r in MapPack.all_routes():
		var id := "%s:%s" % [r.map, r.route]
		var res := _run(id, physics, surfaces, ai_cfg, car)
		tot_corner += res.corner_ticks
		tot_drift += res.corner_drift
		print("PROBE %-34s corners %d | drifting in corners %3.0f%% | lap %.1f s | stuck %d walls %d" % [id, res.corners, 100.0 * res.corner_drift / maxi(res.corner_ticks, 1), res.lap_s, res.stuck, res.walls])
		if res.stuck > 0:
			worst_lap = INF
	print("PROBE TOTAL drifting in sharp corners %.0f%% (allow %.2f, grip %.1f)" % [100.0 * tot_drift / maxi(tot_corner, 1), float(physics.autobrake.drift_allowance), float(physics.drift.grip_high)])
	quit(0)


func _track(id: String) -> Track:
	if not _tracks.has(id):
		var t := Track.new()
		t.load_from(TrackGen.track_data(id), false, true)
		_tracks[id] = t
	return _tracks[id]


func _run(id: String, physics: Dictionary, surfaces: Dictionary, ai_cfg: Dictionary, car: CarStats) -> Dictionary:
	var track := _track(id)
	var sim := VehicleSim.new()
	sim.configure(car, physics, surfaces)
	sim.attach(track)
	var ai := AIDriver.new()
	ai.configure(ai_cfg, "F", 20261220, sim.model.top_speed)
	var corners := CornerFinder.find(track.main, 25.0)
	var in_corner := {}
	for c in corners:
		for j in range(-4, int(c.count) + 4):
			in_corner[CornerFinder.sample(track.main, c, j)] = true
	var out := {"corners": corners.size(), "corner_ticks": 0, "corner_drift": 0, "lap_s": 0.0, "stuck": 0, "walls": 0}
	var n := track.main.count
	var runs := laps if not track.closed else 1
	var total_t := 0.0
	for run in runs:
		var pose := track.grid_pose(track.player_slot)
		sim.place(pose.pos, pose.heading)
		ai.set_route(track.routes[0], pose.pos)
		var t := 0.0
		var crossings := 0
		var prev := sim.main_idx
		var slow := 0.0
		while t < 260.0 * (laps + 1):
			if player_brain:
				ai.drive(sim.model, float(sim.surface.get("mu", 1.0)), 9.81, 0.0, DT)   # the steering line only
				sim.drive_player(ai.steer, false, false, DT)           # speed comes from the auto-brake and drift_allowance
			else:
				sim.drive_ai(ai, 0.0, DT)
			t += DT
			if in_corner.has(sim.main_idx):
				out.corner_ticks += 1
				if sim.model.drifting:
					out.corner_drift += 1
			slow = slow + DT if sim.model.speed() < 2.0 else 0.0
			if slow > 5.0:
				out.stuck += 1
				break
			if track.closed:
				if prev > n * 0.9 and sim.main_idx < n * 0.1:
					crossings += 1
					if crossings >= laps + 1:
						break
			elif sim.main_idx >= n - 3:
				break
			prev = sim.main_idx
		total_t += t
	out.lap_s = total_t / (laps + 1 if track.closed else runs)
	out.walls = sim.wall_hits
	return out
