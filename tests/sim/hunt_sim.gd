extends SceneTree
## Big Rework page 2: automatic hunts without pictures. The suspect drives its chosen way with the game's own physics
## while a police point follows its trail; a hunt fails when the suspect stands for 5 s or leaves its way for good.
##   godot --headless --path . --script res://tests/sim/hunt_sim.gd -- hunts=100 maps=city,suburban seconds=150

const DT := 1.0 / 60.0


func _init() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		args[a.get_slice("=", 0)] = a.get_slice("=", 1)
	var physics := JsonData.load_physics()
	var surfaces := JsonData.load_file("res://data/surfaces.json")
	var ai_cfg := JsonData.load_file("res://data/ai.json")
	var rules: Dictionary = PoliceRules.config().pursuit
	var car: CarStats = CarDb.load_file("res://data/cars.json").roster[10]
	var hunts := int(args.get("hunts", 100))
	var seconds := float(args.get("seconds", 150.0))
	var bad := 0
	for map: String in str(args.get("maps", "city,suburban")).split(","):
		var track := Track.new()
		track.load_from(TrackGen.track_data(map + ":pursuit"), false, true)
		var stuck := 0
		var respawns := 0
		var used := 0.0
		var metres := 0.0
		for n in hunts:
			var way := SuspectRoute.new()
			way.setup(track.map_def, 1000 + n)
			var at := way.start_spots(float(rules.start_m), float(rules.start_spread_m))
			var sim := VehicleSim.new()
			sim.configure(car, physics, surfaces)
			sim.attach(track)
			sim.auto_respawn = true
			sim.place(at.suspect.pos, at.suspect.heading)
			var ai := AIDriver.new()
			ai.configure(ai_cfg, "B", n, sim.model.top_speed)
			ai.flee = true
			ai.set_route(way.begin(int(at.suspect.road), int(at.suspect.dir), at.police.pos), at.suspect.pos)
			var police: Vector2 = at.police.pos
			var slow := 0.0
			var last: Vector2 = sim.model.pos
			var failed := false
			var t := 0.0
			while t < seconds:
				sim.drive_ai(ai, 60.0, DT)
				t += DT
				police = police.move_toward(sim.model.pos - Vector2(sin(sim.model.heading), -cos(sim.model.heading)) * 25.0, 24.0 * DT)
				metres += last.distance_to(sim.model.pos)
				last = sim.model.pos
				slow = slow + DT if sim.model.speed() < 2.0 else 0.0
				if slow > 5.5:
					failed = true
					break
				if way.advance(ai.idx * ai.route.ds, police):
					ai.set_route(way.path, sim.model.pos)
					ai.idx = way.path.nearest_index(sim.model.pos, mini(int((SuspectRoute.KEEP_BACK_M + 8.0) / way.path.ds), way.path.count - 1), 40)
			stuck += int(failed)
			respawns += sim.respawns
			used += way.used.size()
		bad += stuck
		print("HUNT %s: %d hunts, %d stuck, %d put back on the road, %.0f m and %.1f of %d roads each" % [map, hunts, stuck, respawns, metres / hunts, used / hunts, track.map_def.roads_px.size()])
		track.free()
	quit(1 if bad > 0 else 0)
