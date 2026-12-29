extends Node
## GDM-18: the reference time of every time trial board, and its medal ghost. The driver is the scripted player (arrows,
## handbrake and brake, like a person), in the middle car of the tier with spec parts: best of 3 laps on a circuit, one run on a
## sprint. "stock" is the same for the tier's weakest car without parts, for the story's time events. Run it again after a
## change of physics, cars, parts or roads; it takes about half an hour split in 6. board=<map:route> redoes one route,
## missing=1 only drives the boards there is no time for yet and leaves the others alone. Parts can run side by side.
##   godot --headless --path . res://tools/gen_medal_times.tscn -- [part=0..5 of=6]
## Parts write time_trial_boards.<part>.json; run it once more with merge=1 of=6.

const ScriptedPlayer := preload("res://tests/soak/scripted_player.gd")
const DT := 1.0 / 60.0
const OUT := "res://data/time_trial_boards%s.json"


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var part := -1
	var of := 2
	var only := ""   # board=suburban:hilltop_loop redoes one route into the finished file
	var merge := false
	var missing := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("of="):
			of = int(a.substr(3))
		if a.begins_with("part="):
			part = int(a.substr(5))
		if a.begins_with("board="):
			only = a.substr(6)
		merge = merge or a == "merge=1"
		missing = missing or a == "missing=1"
	var config := Config
	var out := {}
	if merge:
		for i in of:
			out.merge(JsonData.load_file(OUT % ".%d" % i).boards)
			DirAccess.remove_absolute(ProjectSettings.globalize_path(OUT % ".%d" % i))
	else:
		var routes := {}
		for b: Dictionary in Boards.all(config.tiers.order):
			(routes.get_or_add(b.route, []) as Array).append(b.tier)
		var n := 0
		for route: String in routes:
			n += 1
			if only != "" and route != only:
				continue
			if part >= 0 and n % of != part:
				continue
			var track := Track.new()
			track.load_from(TrackGen.track_data(route), false, true)
			var before := INF   # the tier below: a higher tier has to be faster
			for tier: String in routes[route]:
				if missing and Boards.refs().has(Boards.id_of(route, tier)):
					before = float(Boards.refs()[Boards.id_of(route, tier)].ref)
					continue
				var car := TimeTrialScreen.reference_car(tier)
				var others: Array = config.roster.filter(func(c: CarStats) -> bool: return c.tier == tier)
				others.sort_custom(func(a: CarStats, b: CarStats) -> bool: return absi(a.performance_rating - car.performance_rating) < absi(b.performance_rating - car.performance_rating))
				var weak := PrRules.weakest(tier, config.roster, 0)
				var ref := {"time": 0.0}
				for c: CarStats in [car] + others.slice(0, 3):   # the script misses a checkpoint now and then: a car next to it drives instead
					var got := _quickest(Ruleset.spec_car(c, config.parts), track, config, 3)
					if got.time > 0.0 and (ref.time == 0.0 or got.time < ref.time):
						ref = got
						car = c
					if ref.time > 0.0 and ref.time < before:
						break
				before = ref.time
				var stock := _quickest(weak, track, config, 2)
				if stock.time > 0.0 and (ref.time == 0.0 or stock.time < ref.time):   # the script fumbled the better car: never a reference slower than stock
					ref = stock
					car = weak
				var id := Boards.id_of(route, tier)
				out[id] = {"ref": snappedf(ref.time, 0.01), "stock": snappedf(stock.time, 0.01)}
				GhostCodec.save(GhostCodec.path_of(id, "res://data/ghosts/"), GhostCodec.encode({"hash": "", "board": id, "car": car.id, "time": ref.time,
					"splits": ref.splits}, ref.points, ref.headings, PackedByteArray()))
				print("BOARD %s %s %.2f stock %.2f" % [id, car.display_name, ref.time, stock.time])
	if only != "" or missing:
		out = JsonData.load_file(OUT % "").boards.merged(out, true)
	var keys := out.keys()
	keys.sort()
	var lines: Array[String] = []
	for k: String in keys:
		lines.append("    %s: %s" % [JSON.stringify(k), JSON.stringify(out[k])])
	var f := FileAccess.open(OUT % ("" if part < 0 else ".%d" % part), FileAccess.WRITE)
	f.store_string("{\n  \"_comment\": \"GDM-18 seconds per board, from tools/gen_medal_times.gd. ref: the middle car with spec parts. stock: the weakest car as sold.\",\n  \"boards\": {\n%s\n  }\n}\n" % ",\n".join(lines))
	f.close()
	get_tree().quit()


## The quickest of three ways to drive it: on the handbrake alone, with the brake button too, and on grip alone.
func _quickest(car: CarStats, track: Track, config: Node, laps: int) -> Dictionary:
	var best := {}
	for way: Array in [[false, false], [true, false], [true, true]]:
		var got := _best(car, track, config, laps, way[0], way[1])
		if best.is_empty() or (got.time > 0.0 and (best.time == 0.0 or got.time < best.time)):
			best = got
	return best


## The best valid lap: {time, points, headings, splits}.
func _best(car: CarStats, track: Track, config: Node, laps: int, use_brake: bool, grip_only: bool) -> Dictionary:
	var sim := VehicleSim.new()
	sim.configure(car, config.physics, config.surfaces)
	sim.attach(track)
	sim.auto_respawn = true
	var pose := track.grid_pose(track.player_slot)
	sim.place(pose.pos, pose.heading)
	var pilot := ScriptedPlayer.new()
	pilot.use_brake = use_brake
	pilot.grip_only = grip_only
	pilot.set_route(track.routes[0], pose.pos, track.road_width, config.ai)
	var rp := RaceProgress.new()
	rp.configure(track.main.length, track.closed, track.checkpoints_s, 99, RaceProgress.gate_for(config.modes, track.track_id))
	var s0 := float(track.grid_slots[track.player_slot][0])
	rp.reset(fposmod(s0, track.main.length) if track.closed else s0)
	var best := {"time": 0.0, "points": PackedVector2Array(), "headings": PackedFloat32Array(), "splits": []}
	var rec := GhostLap.new()
	rec.begin_lap()
	var armed := not track.closed
	var from := 0
	var splits: Array = []
	var done := 0
	for i in 60 * 400:
		pilot.drive(sim, DT)
		var ev := rp.update(track.main.s_of(sim.main_idx), sim.main_lat)
		if not armed and rp.armed:
			armed = true
			from = i + 1
			rec.begin_lap()
		if armed:
			rec.tick(DT, sim.model.pos, sim.model.heading)
		if ev == "checkpoint":
			splits.append(snappedf((i + 1 - from) * DT, 0.001))
		if ev in ["lap", "finish", "lap_invalid"]:
			var t := (i + 1 - from) * DT
			if ev != "lap_invalid" and (best.time == 0.0 or t < best.time):
				var pts := rec.lap_points()
				best = {"time": t, "points": pts[0], "headings": pts[1], "splits": splits}
			done += 1
			from = i + 1
			splits = []
			rec.begin_lap()
			if done >= laps or not track.closed:
				break
		elif ev == "missed":
			rp.respawn(track.main.s_of(sim.main_idx))
	return best
