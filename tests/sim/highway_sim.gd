extends SceneTree
## GDM-29: bots drive Highway Runs on the real physics and print score percentiles per tier. The medal scores in
## data/modes.json come from here: bronze = most careful runs, silver = the brave bot's middle run, gold = its best tenth.
##   godot --headless --path . --script res://tests/sim/highway_sim.gd -- runs=20 [tiers=F,C]

const DT := 1.0 / 60.0


func _init() -> void:
	var runs := 20
	var tiers := ["F", "D", "C", "B", "A", "S"]
	for a in OS.get_cmdline_user_args():
		if a.begins_with("runs="):
			runs = int(a.substr(5))
		elif a.begins_with("tiers="):
			tiers = Array(a.substr(6).split(","))
	var cfg: Dictionary = JsonData.load_file("res://data/modes.json").highway
	var roster: Array = CarDb.load_file("res://data/cars.json").roster
	var track := Track.new()
	root.add_child(track)
	track.load_from(TrackGen.track_data(str(cfg.track)), false, false)
	for tier: String in tiers:
		var pool := roster.filter(func(c: CarStats) -> bool: return c.tier == tier)
		pool.sort_custom(func(a: CarStats, b: CarStats) -> bool: return a.performance_rating < b.performance_rating)
		for brave: bool in [false, true]:
			var scores: Array = []
			var t := 0.0
			var hits := 0
			var misses := 0
			var dist := 0.0
			for i in runs:
				var r := _run(track, cfg, tier, pool[pool.size() / 2], brave, 100 + i)
				scores.append(roundi(r[0].points))
				t += r[1] / runs
				hits += r[0].hits
				misses += r[0].misses
				dist += r[0].distance / runs
			scores.sort()
			print("%s %-7s score 10%%/50%%/90%%: %5d %5d %5d | %.0f s, %.0f m, %.1f m/s | near misses %.1f, touched %.1f per run" % [tier, "brave" if brave else "careful",
				scores[runs / 10], scores[runs / 2], scores[runs * 9 / 10], t, dist, dist / t, float(misses) / runs, float(hits) / runs])
	quit()


func _run(track: Track, cfg: Dictionary, tier: String, car: CarStats, brave: bool, seed_value: int) -> Array:
	var sim := VehicleSim.new()
	sim.configure(car, JsonData.load_physics(), JsonData.load_file("res://data/surfaces.json"))
	sim.attach(track)
	sim.auto_respawn = true
	var ai := AIDriver.new()
	ai.configure(JsonData.load_file("res://data/ai.json"), tier, seed_value, sim.model.top_speed)
	ai.race_on(track.road_width)
	ai.rubber_enabled = false
	ai.lane_rate = 7.0
	var pose := track.grid_pose(track.player_slot)
	sim.place(pose.pos, pose.heading)
	ai.set_route(track.routes[0], pose.pos)
	var m := track.main
	var raw := m.s_of(sim.main_idx)
	var s := raw
	var rows := LaneRows.new()
	rows.setup(cfg, tier, s, seed_value)
	var score := HighwayScore.new()
	score.setup(cfg, tier)
	var t := 0.0
	var want := 0.0
	while not score.done() and t < 600.0:
		if roundi(t * 60.0) % 6 == 0:
			want = _aim(rows, s, sim.main_lat, sim.model.speed() - float(cfg.traffic_speed), brave)
		ai.lane_bias = want - m.line_offsets[m.wrap_i(sim.main_idx + 6)]
		sim.drive_ai(ai, 0.0, DT)
		t += DT
		var now := m.s_of(sim.main_idx) + (sim.model.pos - m.points[sim.main_idx]).dot(m.tangents[sim.main_idx])
		var step := wrapf(now - raw, -m.length * 0.5, m.length * 0.5)
		raw = now
		s += step
		for e: Dictionary in rows.tick(DT, s, sim.main_lat, sim.model.vel.dot(m.tangents[sim.main_idx])):
			if e.kind == "near":
				score.near_miss()
			else:
				score.touch()
				sim.model.vel *= 1.0 - float(cfg.touch_slow)
		score.advance(step, DT)
	return [score, t]


## Where to be across the road: clear of the cars ahead; the brave bot passes as close as it dares.
func _aim(rows: LaneRows, s: float, lat: float, closing: float, brave: bool) -> float:
	var best := lat
	var least := INF
	for k in 23:
		var x := -5.5 + 0.5 * k
		var cost := absf(x - lat) * 0.6 + absf(x) * 0.05
		for c: Dictionary in rows.cars:
			var ahead: float = c.s - s
			if not c.live or ahead < -5.0 or ahead > maxf(closing, 6.0) * 4.0:
				continue
			var side := absf(x - float(c.lat))
			var near := 1.0 - clampf(ahead / 90.0, 0.0, 0.8)
			if side < 2.6:
				cost += 30.0 * near * (2.7 - side)
			elif brave and side <= 3.3 and ahead < closing * 3.0:
				cost -= 3.0
		if cost < least:
			least = cost
			best = x
	return best
