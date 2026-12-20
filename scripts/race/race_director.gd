class_name RaceDirector
extends Node3D
## Runs one event: Circuit (GDM-07), Sprint (GDM-08) or Police Pursuit (GDM-09).
## Builds track, cars, camera and HUD from data/*.json, ticks every car in a fixed order,
## tracks laps/checkpoints/bust meters and shows the results screen.

signal request_retry
signal request_menu

enum State { COUNTDOWN, RACING, FINISHED }

var mode_id := "circuit"
var cfg: Dictionary = {}
var track: Track
var swipe: SwipeInput
var cam: CameraRig
var player: CarController
var rivals: Array[CarController] = []
var progress: Array[RaceProgress] = []   # [0] = player, then rivals (circuit / sprint)
var finish_time: Array[float] = []
var busts: Array[BustMeter] = []         # pursuit: one per suspect
var hud: RaceHud
var overlay: DebugOverlay

var state := State.COUNTDOWN
var countdown := 0.0
var race_time := 0.0
var lap_start := 0.0
var best_lap := INF
var lap_times: Array[float] = []
var penalty := 0.0
var time_left := 0.0
var wrong_way := 0.0

var _pursuit := false
var _laps := 1
var _lap_armed := false
var _hud_acc := 0.0
var _last_count := -1
var _slot_s: Array[float] = []
var _free := false          # test drive: free driving, no rivals, no results
var _tier := "F"
var bot_enabled := false   # test hook: AI drives the player car (headless end-to-end runs)


func setup(p_mode: String, p_car_id: int = -1) -> void:
	mode_id = p_mode
	_pursuit = mode_id == "pursuit"
	_free = mode_id == "testdrive"
	var car_id := p_car_id if p_car_id > 0 else GameState.profile.active_car
	_tier = Config.car(car_id).tier
	cfg = Config.modes.get(mode_id, {})
	_laps = int(cfg.get("laps", 1))

	_setup_world()
	track = Track.new()
	add_child(track)
	track.load_from(Config.track_data(str(cfg.get("track", ""))))

	swipe = SwipeInput.new()
	add_child(swipe)
	swipe.cfg = Config.physics.get("steering", {})

	player = CarController.new()
	player.police = _pursuit
	player.stats_override = GameState.effective_car(car_id)
	player.kits = GameState.equipped_kits(car_id)
	add_child(player)
	player.setup(track, car_id, true)

	var n := 0 if _free else int(cfg.get("suspects", cfg.get("ai_count", 1)))
	var rival_ids := _rival_car_ids(n, car_id)
	for i in n:
		var c := CarController.new()
		c.car_id = rival_ids[i]
		c.body_color = Color(0.85, 0.1, 0.1) if _pursuit else null
		add_child(c)
		c.setup(track, rival_ids[i], false)
		var ai := AIDriver.new()
		ai.configure(Config.ai, _tier, int(Config.ai.get("seed", 1)) + i * 7919, c.model.top_speed)
		if _pursuit:
			ai.flee = true
			ai.routes = track.routes
		c.ai = ai
		rivals.append(c)

	cam = CameraRig.new()
	add_child(cam)
	cam.target = player
	cam.apply_config(Config.physics.get("camera", {}))

	hud = RaceHud.new()
	add_child(hud)
	hud.set_pursuit(_pursuit)

	overlay = DebugOverlay.new()
	add_child(overlay)
	overlay.car = player
	overlay.swipe = swipe
	overlay.reset_pressed.connect(func() -> void: request_retry.emit())
	overlay.menu_pressed.connect(func() -> void: request_menu.emit())
	overlay.tuning_changed.connect(apply_config)

	if bot_enabled:
		var bot := AIDriver.new()
		bot.configure(Config.ai, "S", 99, player.model.top_speed)
		bot.rubber_enabled = false
		bot.mistake_per_s = 0.0
		player.ai = bot
	_place_all()
	if bot_enabled:
		player.ai.set_route(track.routes[0], player.model.pos)
	_begin_countdown()
	print("DRIFTLINE %s: track %s %.0f m, %d cars" % [mode_id, track.track_id, track.main.length, rivals.size() + 1])


func _setup_world() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.62, 0.78, 0.92)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.80, 0.90)
	env.ambient_light_energy = 0.4
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.92, 0.78)
	sun.light_energy = 0.8
	sun.shadow_enabled = false  # perf first; one soft shadow light is a later polish step
	sun.rotation_degrees = Vector3(-55.0, 35.0, 0.0)
	add_child(sun)


func _car(i: int) -> CarController:
	return player if i == 0 else rivals[i - 1]


func _place_all() -> void:
	var main := track.main
	_slot_s.clear()
	_slot_s.append(float(track.grid_slots[clampi(track.player_slot, 0, track.grid_slots.size() - 1)][0]))
	player.place(track.grid_pose(track.player_slot))
	var k := 0
	for s in track.grid_slots.size():
		if s == track.player_slot or k >= rivals.size():
			continue
		var pose := track.grid_pose(s)
		rivals[k].place(pose)
		rivals[k].ai.set_route(track.routes[0], pose.pos)
		_slot_s.append(float(track.grid_slots[s][0]))
		k += 1
	progress.clear()
	finish_time.clear()
	busts.clear()
	if _pursuit:
		for i in rivals.size():
			var b := BustMeter.new()
			b.configure(cfg)
			busts.append(b)
		time_left = float(cfg.get("time_limit_s", 150.0))
	else:
		for i in _slot_s.size():
			var rp := RaceProgress.new()
			rp.configure(main.length, track.closed, track.checkpoints_s, _laps, float(Config.modes.get("gate_half_m", 14.0)))
			rp.reset(fposmod(_slot_s[i], main.length) if track.closed else _slot_s[i])
			progress.append(rp)
			finish_time.append(INF)


func _begin_countdown() -> void:
	if _free:
		state = State.RACING
		return
	state = State.COUNTDOWN
	countdown = float(Config.modes.get("countdown_s", 3.0))
	_last_count = -1
	player.frozen = true
	for c in rivals:
		c.frozen = true


func apply_config() -> void:
	swipe.cfg = Config.physics.get("steering", {})
	player.apply_config()
	for c in rivals:
		c.apply_config()
	cam.apply_config(Config.physics.get("camera", {}))


func _physics_process(dt: float) -> void:
	match state:
		State.COUNTDOWN:
			swipe.consume_boost()
			countdown -= dt
			var n := ceili(countdown)
			if n != _last_count and n > 0:
				_last_count = n
				hud.show_big(str(n))
			if countdown <= 0.0:
				state = State.RACING
				player.frozen = false
				for c in rivals:
					c.frozen = false
				hud.banner("GO!", 0.8)
		State.RACING:
			_tick_racing(dt)


func _tick_racing(dt: float) -> void:
	race_time += dt
	if bot_enabled:
		player.tick_ai(0.0, dt)
	else:
		player.tick_player(swipe.poll(dt), swipe.consume_boost(), dt)
	if _free:
		return
	if _pursuit:
		_tick_pursuit(dt)
	else:
		_tick_race(dt)
	_hud_acc += dt
	if _hud_acc >= 0.1 and state == State.RACING:
		_hud_acc = 0.0
		_update_hud()


# --- Circuit / Sprint ---------------------------------------------------------

func _tick_race(dt: float) -> void:
	for i in rivals.size():
		rivals[i].tick_ai(progress[i + 1].unwrapped - progress[0].unwrapped, dt)
	var main := track.main
	for i in progress.size():
		var car := _car(i)
		var ev := progress[i].update(main.s_of(car.sim.main_idx), car.sim.main_lat)
		if i == 0:
			if not _lap_armed and progress[0].armed:
				_lap_armed = true
				lap_start = race_time
			_player_event(ev)
		elif progress[i].finished and finish_time[i] == INF:
			finish_time[i] = race_time
	# Wrong-way warning after 2 s against the racing line.
	var m := player.model
	if m.speed() > 3.0 and m.vel.dot(main.tangents[player.sim.main_idx]) < -2.0:
		wrong_way += dt
		if wrong_way >= float(Config.modes.get("wrong_way_s", 2.0)):
			hud.banner("WRONG WAY", 0.3)
	else:
		wrong_way = 0.0


func _player_event(ev: String) -> void:
	if state != State.RACING:
		return
	var rp := progress[0]
	match ev:
		"checkpoint":
			hud.banner("CHECKPOINT %d/%d" % [rp.next_cp, rp.cps.size()], 0.6)
		"lap", "finish":
			var lt := race_time - lap_start
			lap_times.append(lt)
			best_lap = minf(best_lap, lt)
			lap_start = race_time
			if ev == "finish":
				finish_time[0] = race_time + penalty
				_finish_race()
			elif rp.laps_done == _laps - 1:
				hud.banner("FINAL LAP", 1.5)
			else:
				hud.banner("LAP %d  %s" % [rp.laps_done, RaceHud.fmt_time(lt)], 1.5)
		"lap_invalid":
			lap_start = race_time
			hud.banner("LAP NOT COUNTED", 1.5)
		"missed":
			# GDM-08: respawn at the last checkpoint, -3 s.
			var s := rp.last_checkpoint_s()
			player.place(track.pose_at_s(s))
			rp.respawn(s)
			penalty += float(cfg.get("missed_cp_penalty_s", 3.0))
			hud.banner("CHECKPOINT MISSED +%d s" % int(cfg.get("missed_cp_penalty_s", 3.0)), 1.5)


func _place_of_player() -> int:
	var rank := 1
	var pf := finish_time[0] < INF
	for i in range(1, progress.size()):
		var jf := finish_time[i] < INF
		if jf and (not pf or finish_time[i] < finish_time[0]):
			rank += 1
		elif not jf and not pf and progress[i].unwrapped > progress[0].unwrapped:
			rank += 1
	return rank


func _finish_race() -> void:
	state = State.FINISHED
	player.sim.scorer.break_chain()   # bank pending drift points
	var place := _place_of_player()
	var banked := player.sim.scorer.banked
	var res := _award({"mode": mode_id, "track": track.track_id, "tier": _tier, "place": place, "points": banked, "night": track.night})
	var lines: Array[String] = []
	lines.append("TIME  %s" % RaceHud.fmt_time(finish_time[0]))
	if penalty > 0.0:
		lines.append("(includes +%d s penalty)" % int(penalty))
	if best_lap < INF and _laps > 1:
		lines.append("BEST LAP  %s" % RaceHud.fmt_time(best_lap))
	lines.append("DRIFT SCORE  %d" % int(banked))
	lines.append("")
	lines.append_array(_award_lines(res))
	_show_results("%s of %d" % [_ord(place), progress.size()], lines)


## Pays the result into the profile (autosaves) unless a headless bot is driving.
func _award(ev: Dictionary) -> Dictionary:
	if bot_enabled:
		return Economy.race_award(Profile.new_game(1), ev, Config.economy)   # bot runs never touch the save
	return GameState.award_race(ev)


func _award_lines(res: Dictionary) -> Array[String]:
	var lines: Array[String] = []
	lines.append("DRIFT DOLLARS  +%d" % res.dd)
	if res.drift_dd > 0 or res.first_win_dd > 0:
		lines.append("   place %d + drift %d + first win %d" % [res.place_dd, res.drift_dd, res.first_win_dd])
	lines.append("XP  +%d%s" % [res.xp, ("   (style x%.2f)" % res.style_mult) if res.get("style_mult", 1.0) > 1.001 else ""])
	for up: Dictionary in res.levels:
		var t := "LEVEL UP!  Lv %d  +%d DD  +1 parts package" % [up.level, up.dd]
		if up.gold > 0:
			t += "  +%d Gold  +%d roulette ticket" % [up.gold, up.tickets]
		lines.append(t)
		for tier: String in Config.tiers.get("order", []):
			if Config.tier_unlock_level(tier) == up.level:
				lines.append("TIER %s CARS UNLOCKED" % tier)
	return lines


## Rivals / suspects drive other roster cars of the event tier (never the player's own car).
func _rival_car_ids(n: int, player_id: int) -> Array[int]:
	var pool: Array[int] = []
	for c in Config.roster:
		if c.tier == _tier and c.id != player_id:
			pool.append(c.id)
	if pool.is_empty():
		pool.append(player_id)
	var out: Array[int] = []
	for i in n:
		out.append(pool[(i + player_id) % pool.size()])
	return out


# --- Police Pursuit -----------------------------------------------------------

func _tick_pursuit(dt: float) -> void:
	time_left -= dt
	var cone := float(cfg.get("cone_deg", 40.0))
	var all_busted := true
	var any_escaped := false
	for i in rivals.size():
		var sus := rivals[i]
		var dist := player.model.pos.distance_to(sus.model.pos)
		sus.tick_ai(dist, dt)
		var inl := BustMeter.in_line_behind(player.model.pos, sus.model.pos, sus.model.heading, cone)
		busts[i].update(player.model.pos.distance_to(sus.model.pos), inl, dt)
		all_busted = all_busted and busts[i].is_busted()
		any_escaped = any_escaped or busts[i].is_escaped()
	if all_busted:
		_finish_pursuit(true)
	elif any_escaped or time_left <= 0.0:
		_finish_pursuit(false)


func _finish_pursuit(busted: bool) -> void:
	state = State.FINISHED
	var res := _award({"mode": "pursuit", "track": track.track_id, "tier": _tier, "busted": busted, "points": 0.0})
	var lines: Array[String] = []
	lines.append("TIME LEFT  %s" % RaceHud.fmt_time(maxf(time_left, 0.0)))
	lines.append("")
	lines.append_array(_award_lines(res))
	_show_results("BUSTED!" if busted else "SUSPECT ESCAPED", lines)


# --- HUD / results ------------------------------------------------------------

func _update_hud() -> void:
	if _pursuit:
		var b := 0
		for i in busts.size():
			if busts[i].bust > busts[b].bust:
				b = i
		hud.update_pursuit(time_left, busts[b].bust, busts[b].escape, player.model.pos.distance_to(rivals[b].model.pos))
	else:
		var lap := progress[0].laps_done + 1 if progress[0].armed else 1
		hud.update_race(_place_of_player(), progress.size(), lap, _laps if track.closed else 0, race_time, best_lap, penalty)


func _show_results(title: String, lines: Array[String]) -> void:
	swipe.enabled = false
	print("RESULT: %s | %s" % [title, " | ".join(lines)])
	var r := ResultsScreen.new()
	add_child(r)
	r.show_results(title, lines)
	r.retry.connect(func() -> void: request_retry.emit())
	r.menu.connect(func() -> void: request_menu.emit())


static func _ord(n: int) -> String:
	match n:
		1: return "1st"
		2: return "2nd"
		3: return "3rd"
	return "%dth" % n
