extends Node
## GDM-22: what a story event scores, to set its drift, combo, zone and gymkhana numbers. Two scripted players drive each
## event alone in its loaner car: "race" brakes and takes the corners, "drift" holds the handbrake all the way.
##   godot --headless --path . res://tools/story_goals.tscn -- ids=1-1,1-8 [splash=0]

const ScriptedPlayer := preload("res://tests/soak/scripted_player.gd")
const DT := 1.0 / 60.0


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var ids: PackedStringArray = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("ids="):
			ids = a.substr(4).split(",")
	for id in ids:
		var e := Campaign.event(id)
		var track := Track.new()
		track.load_from(TrackGen.track_data(str(e.route)), false, true)
		for show_off: bool in [false, true]:
			var r := _drive(e, track, show_off)
			print("GOALS %-5s %-9s %-5s points %6d combo %d zones %6d gym %6d wall %2d time %.0f%s" % [id, e.type,
				"drift" if show_off else "race", r.points, r.combo, r.zones, r.gym, r.walls, r.time, "" if r.done else " NOT FINISHED"])
		track.free()
	get_tree().quit()


func _drive(e: Dictionary, track: Track, show_off: bool) -> Dictionary:
	var sim := VehicleSim.new()
	var car := Config.special_by_key(str(e.vehicle)) if e.has("vehicle") else Campaign.loaner(e)
	sim.configure(car, Config.physics, Config.surfaces)
	sim.attach(track)
	sim.auto_respawn = true
	var pose := track.grid_pose(track.player_slot)
	sim.place(pose.pos, pose.heading)
	var pilot := ScriptedPlayer.new()
	pilot.use_brake = not show_off
	pilot.show_off = show_off
	pilot.set_route(track.routes[0], pose.pos, track.road_width, Config.ai)

	var params: Dictionary = e.get("params", {})
	var length := track.main.length
	var zones: Array[Vector2] = []
	var spots: Array[Vector2] = []
	if e.type == "zones":
		for f in params.zone_fracs:
			zones.append(Vector2(float(f) * length, float(f) * length + float(params.zone_len_m)))
	if e.type == "gymkhana":
		for f in params.zone_fracs:
			spots.append(track.main.pos_at_s(float(f) * length))

	# A gymkhana runs until its time is up, everything else to the end of its laps.
	var goal_m := length * float(e.get("laps", 1))
	var limit := float(params.time_limit_s) if e.type == "gymkhana" else 900.0
	var out := {"points": 0, "combo": 0, "zones": 0.0, "gym": 0.0, "walls": 0, "time": 0.0, "done": e.type == "gymkhana"}
	var last := track.main.s_of(sim.main_idx)
	var gone := 0.0
	while out.time < limit:
		pilot.drive(sim, DT)
		out.time += DT
		var s := track.main.s_of(sim.main_idx)
		var step := s - last
		if track.closed:
			step = wrapf(step, -length * 0.5, length * 0.5)
		if absf(step) < 60.0:
			gone += step
		last = s
		for z in zones:
			if s >= z.x and s <= z.y and gone <= length:
				out.zones += sim.last_points
				break
		for c in spots:
			if sim.model.pos.distance_to(c) <= float(params.zone_radius_m):
				out.gym += sim.last_points
				break
		if e.type != "gymkhana" and (gone >= goal_m - 4.0 or not track.closed and s >= length - 4.0):
			out.done = true
			break
	out.points = int(sim.scorer.banked + sim.scorer.pending)
	out.combo = sim.scorer.max_combo
	out.walls = sim.wall_hits
	return out
