extends SceneTree
## GDM-12 how fast every car really is: the same driver, alone, on the same routes, with the game's own physics. Prints
## one line per car and part set: average pace in m/s per route. PR in data/cars.json is set from these numbers
## (tools/rate_cars.py). Two drivers: the best rival (skill of tier S for every car, no catch-up, no mistakes) and the
## scripted player (arrows and handbrake only, fires boost whenever it can).
##   godot --headless --path . --script res://tests/sim/car_pace.gd -- driver=ai|player [parts=1]

const ScriptedPlayer := preload("res://tests/soak/scripted_player.gd")
const DT := 1.0 / 60.0
const ROUTES: Array[String] = ["closed_circuit:closed_circuit_lap", "city:downtown_loop", "city:bridge_run", "coastal:coastal_run",
	"mountain_pass:ridge_loop", "suburban:hilltop_loop"]
const LAPS := 2

var _args := {}


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		_args[a.get_slice("=", 0)] = a.get_slice("=", 1)
	var physics := JsonData.load_physics()
	var surfaces := JsonData.load_file("res://data/surfaces.json")
	var ai_cfg := JsonData.load_file("res://data/ai.json")
	var parts := JsonData.load_file("res://data/parts.json")
	var roster: Array[CarStats] = CarDb.load_file("res://data/cars.json").roster
	var sets: Array = [["stock", {}]]
	var cars: Array = roster
	if _args.has("ids"):   # ids=67,68: only these (merge their lines into an earlier full run)
		cars = roster.filter(func(c: CarStats) -> bool: return str(c.id) in str(_args.ids).split(","))
	if _args.has("parts"):   # what each part is worth: a few cars of different kinds, one slot at a time and full sets
		cars = roster.filter(func(c: CarStats) -> bool: return c.id in [1, 2, 4, 6, 8, 11, 14, 19, 22, 27, 30, 36, 40, 46, 50, 57, 60, 65, 68])
		for tier: String in ["budget", "sport", "pro", "wizard"]:
			var full := {}
			for slot: String in parts.slots:
				full[slot] = tier
				if tier in ["sport", "pro"]:
					sets.append([slot + "_" + tier, {slot: tier}])
			sets.append(["full_" + tier, full])
	if _args.has("ids"):   # re-measure a few cars and paste their lines over the old ones
		var ids := Array(str(_args.ids).split(",")).map(func(v: String) -> int: return int(v))
		cars = roster.filter(func(c: CarStats) -> bool: return c.id in ids)
	var tracks: Array[Track] = []
	for r in ROUTES:
		var t := Track.new()
		t.load_from(TrackGen.track_data(r), false, true)
		tracks.append(t)
	for c: CarStats in cars:
		for s: Array in sets:
			var car := Parts.apply(c, s[1], parts)
			var line := "PACE %d %s %s %s" % [c.id, c.display_name, c.tier, s[0]]
			for t in tracks:
				line += " %.4f" % _pace(car, t, physics, surfaces, ai_cfg)
			print(line)
	quit(0)


## Average speed along the road over LAPS laps (or as many runs of a sprint), standing start included; 0 = did not finish.
func _pace(car: CarStats, track: Track, physics: Dictionary, surfaces: Dictionary, ai_cfg: Dictionary) -> float:
	var sim := VehicleSim.new()
	sim.configure(car, physics, surfaces)
	sim.attach(track)
	sim.auto_respawn = true
	var ai := AIDriver.new()
	ai.configure(ai_cfg, "S", 99, sim.model.top_speed)
	ai.rubber_enabled = false
	ai.mistake_per_s = 0.0
	ai.race_on(track.road_width)
	var pilot := ScriptedPlayer.new() if _args.get("driver", "ai") == "player" else null
	var time := 0.0
	var gone := 0.0
	for run in (1 if track.closed else LAPS):
		var pose := track.grid_pose(track.player_slot)
		sim.place(pose.pos, pose.heading)
		ai.set_route(track.routes[0], pose.pos)
		if pilot:
			pilot.set_route(track.routes[0], pose.pos, track.road_width, ai_cfg)
		var goal := track.main.length * (LAPS if track.closed else 1) - (0.0 if track.closed else 8.0)
		var s := track.main.s_of(sim.main_idx)
		var done := 0.0
		var t := 0.0
		while done < goal:
			if pilot:
				pilot.drive(sim, DT)
			else:
				sim.drive_ai(ai, 0.0, DT)
			t += DT
			var now := track.main.s_of(sim.main_idx)
			var step := now - s
			if track.closed:
				step = wrapf(step, -track.main.length * 0.5, track.main.length * 0.5)
			done += step
			s = now
			if t > 400.0:
				return 0.0
		time += t
		gone += done
	return gone / time
