class_name RaceScreens
extends RefCounted
## What the race writes to its HUD each tick, the results screen and its picture.
## Split from RaceDirector (CODE-01); `d` is the race it works for.

var d: RaceDirector


func _init(director: RaceDirector) -> void:
	d = director


func _update_hud() -> void:
	if d._tandem != null:
		d._tandem.update_hud(d.hud)
		return
	if d._touge != null:
		d._touge.update_hud(d.hud)
		return
	if d._pursuit:
		var b := maxi(d.tools.target() if d.tools != null else 0, 0)
		var sus := d.rivals[b]
		if d.chase:
			var names: Array = []
			var total := d.track.main.length * (d._laps if d.track.closed else 1)
			var to_go := total
			for i in d.rivals.size():
				names.append([sus_name(i), d.suspect_down(i)])
				if not d.suspect_out(i):
					to_go = minf(to_go, total - d._chase_progress[i].unwrapped)
			d.hud.update_chase(d._down_count(), names, maxf(to_go, 0.0))
		else:
			var hp := 0.0 if sus.sim.health == null else sus.sim.health.health
			d.hud.update_pursuit(d.time_left, hp, float(PoliceRules.config().pursuit.health.hunt), d.away / float(PoliceRules.config().pursuit.escape_s), d.player.model.pos.distance_to(sus.model.pos))
	else:
		var lap := d.progress[0].laps_done + 1 if d.progress[0].armed else 1
		var total := d.track.main.length * (d._laps if d.track.closed else 1)
		var gone := maxf(d.progress[0].unwrapped, 0.0)
		d.hud.update_race(d._place_of_player(), d.progress.size(), lap, d._laps if d.track.closed else 0, d.race_time, d.best_lap, d.penalty, gone / total, total - gone)
		d.hud.set_target(_next_rival())


func sus_name(i: int) -> String:
	return d.rivals[i].driver_name if d.rivals[i].driver_name != "" else "Racer %d" % (i + 1)


## The closest rival ahead on the road; null for the leader.
func _next_rival() -> CarController:
	var best: CarController = null
	var lead := INF
	for i in range(1, d.progress.size()):
		var ahead := d.progress[i].unwrapped - d.progress[0].unwrapped
		if ahead > 0.0 and ahead < lead:
			lead = ahead
			best = d.rivals[i - 1]
	return best


## UI-22: a race on one road (Circuit, Sprint, Tier King), unless the setting is off. Pursuit has no fixed road.
func _has_curve_arrow() -> bool:
	return bool(Prefs.get_s("curve_arrow")) and (not (d._pursuit or d._free or d._scripted) or str(d._quest.get("mode", "")) in ["time_trial", "highway_run"])


func _show_results(title: String, lines: Array[String], data: Dictionary = {}) -> void:
	if d._daily_note != "":
		lines.append(d._daily_note)
		if data.has("lines") and not is_same(data.lines, lines):
			data.lines.append(d._daily_note)
	d.controls.enabled = false
	d.lights_on = true
	d.player.set_dark(false)
	d.hud.set_headlights(false, true)
	d.hud.set_sight(RaceHud.SIGHT_NONE, Vector2.ZERO)
	d.hud.show_hint("")
	d.hud.set_slipstream(0.0)
	d._slip.reset()
	d.juice.sling = 0.0
	d.juice.dark = 0.0
	d.hud.set_edges(0.0, 0.0)
	d.hud.set_speed_lines(false)
	if d.police != null:
		d.police.stop()
	if d.tools != null:
		d.tools.stop()
	d._fx.stop_extra_audio()
	d.hud.end_police()
	var kept := d._keep_car(true)
	if d.jump != null and d.jump.best > 0.0 and JumpRecord.on_route(d.track.map_id, d.track.track_id.get_slice(":", 1)):
		kept.append("LONGEST JUMP  %s" % JumpRecord.text(d.jump.best))
	lines.append_array(kept)
	if data.has("lines"):
		var info: Array[String] = []
		info.assign(data.lines)
		info.append_array(kept)
		data["lines"] = info
	print("RESULT: %s | %s" % [title, " | ".join(lines)])
	Telemetry.event("race_finish", {"mode": d.mode_id, "track": d.track.track_id, "result": title, "time": snappedf(d.race_time, 0.1), "respawns": d.player.sim.respawns, "wall_hits": d.player.sim.wall_hits, "quest": str(d._quest.get("id", ""))})
	var news := GameState.take_unlock_news()   # looks and parts this race opened
	lines.append_array(news)
	if not data.is_empty():
		data["news"] = news
	d._record(true)   # the last frame, at the finish time
	var r := ResultsScreen.new()
	d._results = r
	r.can_replay = d._rec != null and d._rec.count > 1
	d.add_child(r)
	r.replay.connect(d.open_replay)
	r.photo.connect(d.open_photo)
	if data.is_empty():
		r.show_results(title, lines, d._levelup)
	else:
		r.show_race(data, d._levelup)
		_take_picture()
	AudioManager.engine_stop()
	AudioManager.results_music()
	var lost := title.to_lower().contains("escaped") or title.to_lower().contains("not yet") or title.to_lower().contains("no medal") or title.begins_with("0 of ")
	var place := int(data.get("place", 0))
	if place > 3:
		lost = true
	AudioManager.sfx("results_lose" if lost else "results_win")
	Haptics.pulse("reward")
	r.retry.connect(func() -> void: d.request_retry.emit())
	r.menu.connect(func() -> void: d.request_menu.emit())
	if d._step != null and d._step.cap > 30:   # the last finished race at 60 has the say
		GameState.profile.settings["slow_at_60"] = d._slow_60
		GameState.save()


static func _ord(n: int) -> String:
	match n:
		1: return "1st"
		2: return "2nd"
		3: return "3rd"
	return "%dth" % n


## UI-25: Results covers the whole screen, so the 3D view behind it stops (it also saves battery); one picture of the best
## moment is taken from the recording. No renderer, no picture.
func _take_picture() -> void:
	if DisplayServer.get_name() == "headless":
		return
	d.hud.visible = false
	if d._ghost_mesh:
		d._ghost_mesh.visible = false
	d.get_viewport().disable_3d = true
	if d._rec == null or d._rec.count < 2:
		return
	d._picture = true
	d.cam.set_view("chase")   # no hidden body in the picture
	var p := ResultPhoto.new()
	p.rec = d._rec
	p.track = d.track
	p.cars = d._rec_cars
	p.at = d._best.time
	p.rain = d._rain
	p.night = d._night_amount()
	d.add_child(p)
	p.taken.connect(func(tex: Texture2D) -> void:
		d._picture = false
		if is_instance_valid(d._results):
			d._results.set_photo(tex))
