class_name TimeTrialRule
extends QuestRule
## GDM-18 one car against the clock: a time trial board, the weekly challenge, or a story time event. A circuit starts its
## clock at the line and gives `timed_laps` tries, a sprint starts it at GO. Time is counted in physics ticks. On a board a
## respawn or a missed checkpoint spoils the lap; wall hits do not. params: timed_laps, medals {bronze..line}, board, weekly,
## ghost ("best" | "medal" | "none"), strict.

const SPLIT_S := 1.6

var ticks := 0               # since GO
var best_ticks := 0
var laps_done := 0           # tries used, valid or not
var last_pb := {}            # what Boards.submit() said about the last lap
var gained := {"dd": 0, "xp": 0, "gold": 0, "medals": []}
var best_points := 0.0       # weekly drift: most points in one lap

var _rp := RaceProgress.new()
var _start := 0              # tick the lap began
var _armed := false
var _spoiled := false
var _seen_respawns := 0
var _splits: Array = []
var _rec := GhostLap.new()
var _inputs := PackedByteArray()
var _ghost := GhostLap.new()
var _ghost_splits: Array = []
var _car: Node3D
var _lap_points := 0.0
var _real_from := 0
var _kept_up := true


func on_setup() -> void:
	var t := d.track
	_rp.configure(t.main.length, t.closed, t.checkpoints_s, 99, RaceProgress.gate_for(Config.modes, t.track_id))
	var s0 := float(t.grid_slots[t.player_slot][0])
	_rp.reset(fposmod(s0, t.main.length) if t.closed else s0)
	_armed = not t.closed
	_rec.begin_lap()
	_load_ghost()


func strict() -> bool:
	return bool(params.get("strict", false))


func is_drift() -> bool:
	return params.has("weekly") and params.weekly.drift


func laps() -> int:
	return int(params.timed_laps) if d.track.closed else 1


func _load_ghost() -> void:
	var file := {}
	var board := str(params.get("board", ""))
	match str(params.get("ghost", "none")):
		"best":
			file = GhostCodec.load_file(GhostCodec.path_of(board))
			if not file.is_empty() and str(file.head.hash) != Ruleset.hash_of(str(q.track)):
				file = {}   # another season
		"medal":
			file = GhostCodec.load_file(GhostCodec.path_of(board, "res://data/ghosts/"))
	if file.is_empty():
		return
	_ghost.best = file.points
	_ghost.best_heading = file.headings
	_ghost.best_time = float(file.head.time)
	_ghost_splits = file.head.get("splits", [])
	_car = d.add_ghost_car(int(file.head.car), str(params.get("ghost", "none")) == "best")


func ghost_time() -> float:
	return _ghost.best_time if _ghost.has_ghost() else 0.0


func on_tick(dt: float) -> void:
	if ticks == 0:
		_real_from = Time.get_ticks_msec()
	ticks += 1
	var sim := d.player.sim
	var m := d.track.main
	_lap_points += points_gained()
	if strict():
		_inputs.append_array(GhostCodec.pack_input(d.input_steer, d.input_handbrake, d.input_boost, d.input_brake))
	var ev := _rp.update(m.s_of(sim.main_idx), sim.main_lat)
	if sim.respawns != _seen_respawns:
		_seen_respawns = sim.respawns
		if strict() and _armed:
			_spoil("RESPAWN")
		if not d.track.closed:
			_rp.respawn(m.s_of(sim.main_idx))
	if not _armed and _rp.armed:
		_armed = true
		_begin_lap()
	if _armed:
		_rec.tick(dt, d.player.model.pos, d.player.model.heading)
	if _car != null:
		_car.visible = _armed
		if _armed:
			d.pose_ghost_car(_car, _ghost.pose_at(lap_s()))
	match ev:
		"checkpoint":
			_splits.append(lap_s())
			_show_split()
		"lap", "finish":
			_end_lap(true)
		"lap_invalid":
			_end_lap(false)
		"missed":
			_missed()


func lap_s() -> float:
	return (ticks - _start) / 60.0 if _armed else 0.0


func _begin_lap() -> void:
	_start = ticks
	_spoiled = false
	_splits = []
	_lap_points = 0.0
	_rec.begin_lap()
	if d.track.smacks != null:
		d.track.smacks.reset()   # ENV-17: every lap of a time trial meets the same things


func _spoil(why: String) -> void:
	if not _spoiled:
		_spoiled = true
		d.hud.banner("%s  This lap does not count" % why, SPLIT_S)


func _missed() -> void:
	var s := _rp.last_checkpoint_s()
	d.player.place(d.track.pose_at_s(s))
	_rp.respawn(s)
	_spoil("CHECKPOINT MISSED")


func _show_split() -> void:
	var i := _splits.size() - 1
	if _spoiled or is_drift():
		return
	if i < _ghost_splits.size():
		var delta := float(_splits[i]) - float(_ghost_splits[i])
		d.hud.banner("%s%.2f  %s" % ["+" if delta >= 0.0 else "-", absf(delta), "behind the ghost" if delta >= 0.0 else "ahead of the ghost"], SPLIT_S,
			UiTheme.WHITE)
	else:
		d.hud.banner("CHECKPOINT %d/%d" % [_rp.next_cp, _rp.cps.size()], 0.6)


func _end_lap(valid: bool) -> void:
	var t := ticks - _start
	valid = valid and not _spoiled
	laps_done += 1
	if valid:
		var pb := best_ticks == 0 or t < best_ticks
		if pb:
			best_ticks = t
		best_points = maxf(best_points, _lap_points)
		_check_pace()
		if params.has("board") and _kept_up and not d.bot_enabled:
			_book(t)
		d.hud.banner("%s  %s" % ["NEW BEST" if pb and laps_done > 1 else "LAP TIME", time_text(t / 60.0)], 1.8)
	elif d.track.closed:
		d.hud.banner("LAP NOT COUNTED", 1.5)
	if laps_done >= laps():
		_finish()
	else:
		_begin_lap()


## SYS-08: ranked time is ticks, so a phone that cannot keep up would drive in slow motion. Such a run does not count.
func _check_pace() -> void:
	if not params.has("board") or d.bot_enabled:
		return
	_kept_up = Ruleset.kept_up(ticks, (Time.get_ticks_msec() - _real_from - d.paused_ms) / 1000.0, Ruleset.config())


func _book(t: int) -> void:
	var clean := _seen_respawns == 0
	var car := d.player.car_id
	if params.has("weekly"):
		return   # the best of the run is booked at the end
	last_pb = GameState.submit_trial(str(params.board), t / 60.0, car, _splits)
	gained.dd += int(last_pb.dd)
	gained.xp += int(last_pb.xp)
	gained.medals.append_array(last_pb.first_medals)
	if last_pb.pb:
		var pts := _rec.lap_points()
		GhostCodec.save(GhostCodec.path_of(str(params.board)), GhostCodec.encode({"hash": Ruleset.hash_of(str(q.track)), "board": params.board, "car": car,
			"steer_strength": d.player.model.steer_strength, "steer_rate": d.player.model.steer_rate, "time": t / 60.0, "ticks": t, "splits": _splits}, pts[0], pts[1], _inputs if clean else PackedByteArray()))


func _finish() -> void:
	if params.has("weekly") and _kept_up and not d.bot_enabled:
		var value := best_points if is_drift() else best_ticks / 60.0
		if value > 0.0:
			last_pb = GameState.submit_weekly(params.weekly, value)
			gained.gold += int(last_pb.gold)
	medal = Objectives.MEDALS[_medal()]
	finished = true
	success = best_ticks > 0 and (medal != "" or strict())
	lines.append("Best lap %s" % time_text(best_ticks / 60.0) if best_ticks > 0 else "No lap counted")
	if not _kept_up:
		lines.append("The phone could not keep up, so this run does not count.")


func _medal() -> int:
	if is_drift():
		return int(last_pb.get("medal", 0))
	return Boards.medal_index(best_ticks / 60.0, params.get("medals", {}))


func fail(why: String) -> void:
	super.fail(why)
	if best_ticks > 0:
		_finish()


static func time_text(s: float) -> String:
	var m := int(s / 60.0)
	return "%d:%05.2f" % [m, s - m * 60.0]


## The next medal to beat: {name, time}, {} above the line time. The line time is hidden until gold.
func target() -> Dictionary:
	var have := _medal()
	var times: Dictionary = params.get("medals", {})
	if have >= 4 or times.is_empty():
		return {}
	return {"name": Objectives.MEDALS[have + 1], "time": float(times[Objectives.MEDALS[have + 1]])}


func update_hud(hud: RaceHud) -> void:
	var m := d.track.main
	var goal := target()
	var small := "Drift %s" % UiWidgets._num(int(_lap_points)) if is_drift() else ("%s %s" % [str(goal.name).capitalize(), time_text(goal.time)] if not goal.is_empty() else "")
	hud.update_trial(mini(laps_done + 1, laps()), laps() if d.track.closed else 0, lap_s(), small, clampf((d.track.main.s_of(d.player.sim.main_idx) if _armed else 0.0) / m.length, 0.0, 1.0),
		m.length - m.s_of(d.player.sim.main_idx))


func report() -> Dictionary:
	return {"time_s": best_ticks / 60.0, "best_lap_s": best_ticks / 60.0, "medal": medal, "points": int(best_points)}
