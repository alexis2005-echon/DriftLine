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
var _guide: TouchGuide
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
var ghost := GhostLap.new()
var traffic: Traffic
var _ghost_mesh: MeshInstance3D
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
var _sims: Array[VehicleSim] = []
var _bumped: Array[int] = []
var _field := AiField.new()   # what the rivals see of each other and of the player (SYS-03)
var _slip := Slipstream.new()  # GDM-19: the player's tow behind rivals or suspects
var _slip_hits := 0            # wall hits + bumps + respawns at the last look; a new one drops the tow
var _rec: RaceRecording        # GDM-21: footage of this race (null in Test Drive and scripted quests)
var _rec_cars: Array[CarController] = []
var _replay: ReplayPlayer
var _results: ResultsScreen
var _perf_printed := false
var _perf_n := 0
var _perf_proc := 0.0
var _perf_phys := 0.0
var _perf_done := false
var _pause_menu: PauseMenu
var _slow_t := 0.0
var _stuck_logged := false
var _skid: SkidMarks
var _rival_skid: SkidMarks   # the rivals' own buffer, so theirs never replace the player's marks
var _prev_drift := false
var _prev_boost := false
var _respawning := false
var _fade: ColorRect
var _levelup := false
var _free := false          # test drive: free driving, no rivals, no results
var _tier := "F"
var _quest: Dictionary = {}     # GDM-10 side quest being played (empty = normal event)
var _rule: QuestRule            # special mode rule script (null for Tier King Duel / normal events)
var _duel := false
var _scripted := false
var _night := false
var _night_race := false      # ENV-10: night at race start (decides the night style bonus)
var clock: WorldClock         # ENV-10 game time of this race
var _time_cfg: Dictionary = {}
var _day: Dictionary = {}     # the map's day / dusk / night presets
var _sample: Dictionary = {}  # the blended preset last applied
var _refresh := 0.0
var _clock_moved := false     # the saved hour needs writing when the race is left
var lamps_lit := false
var lights_on := true          # GDM-15: the player's own headlights
var _can_blind := false        # Circuit and Sprint only
var _env_map := ""
var _env_cfg: Dictionary = {}
var _world_env: WorldEnvironment
var _sun: DirectionalLight3D
var _haze: HeatHaze
var juice := Juice.new()      # ENV-07 hit-stop, boost zoom, combo slow-motion, camera roll
var quest_result: Dictionary = {}
var hold := false          # main.gd: wait for begin() after setup() (the loading screen is still up)
var kept_track: Track      # main.gd: the track of the race before, used again when it is the same one (a restart)
var _running := false
var bot_enabled := false   # test hook: AI drives the player car (headless end-to-end runs)


## Spread over frames while a LoadPacer is active (await it then); otherwise the race is ready when it returns.
func setup(p_mode: String, p_car_id: int = -1, p_quest: Dictionary = {}, p_event: Dictionary = {}) -> void:
	mode_id = p_mode
	_pursuit = mode_id == "pursuit"
	_free = mode_id == "testdrive"
	var car_id := p_car_id if p_car_id > 0 else GameState.profile.active_car
	if not p_quest.is_empty():
		_quest = p_quest
		_duel = str(p_quest.mode) == "tier_king_duel"
		_scripted = not _duel
		_night = bool(p_quest.get("night", false))
		if str(p_quest.vehicle) == "starter":
			car_id = int(Config.economy.get("starter_car_id", 1))
		elif str(p_quest.vehicle) != "active":
			car_id = Config.special_by_key(str(p_quest.vehicle)).id
		mode_id = "circuit" if _duel else "quest"
	_tier = str(_quest.tier) if _duel else Config.car(car_id).tier
	cfg = Config.modes.get(mode_id, {})
	if not p_event.is_empty():   # Event Select: chosen route and event tier
		cfg = cfg.duplicate()
		cfg["track"] = p_event.track
		_tier = str(p_event.tier)
	if not _quest.is_empty():
		cfg = {"track": _quest.track, "laps": int(_quest.params.get("laps", 1)), "ai_count": 1 if _duel else 0}
	_laps = int(cfg.get("laps", 1))
	_can_blind = mode_id == "circuit" or mode_id == "sprint"
	if bot_enabled:   # dev: bot=1 track=city:downtown_loop picks the route of a bot run (PERF: line per map)
		for a in OS.get_cmdline_user_args():
			if a.begins_with("track="):
				cfg = cfg.duplicate()
				cfg["track"] = a.substr(6)

	if _quest.is_empty() and not p_event.is_empty():
		_night = _night or EventVariants.night(_tier, Config.modes.get("tier_variants", {}))   # top tier races at night
	_time_cfg = WorldClock.load_config()
	clock = WorldClock.for_race(_time_cfg, GameState.profile.clock_hour, _night)
	_env_cfg = EnvPreset.load_config()
	_day = EnvPreset.day_frames(_env_cfg, EnvPreset.map_of_track(str(cfg.get("track", ""))))
	_night = bool(EnvPreset.blend(_day, _time_cfg, clock.hour).night)
	_night_race = _night
	_setup_world(_night)
	await _load_track()
	if mode_id == "circuit" and track.map_id != "":
		_laps = track.laps
	if mode_id == "circuit" and _quest.is_empty() and not p_event.is_empty():   # tier variant (Event Select only)
		var tv: Dictionary = Config.modes.get("tier_variants", {})
		_laps = EventVariants.laps(_laps, _tier, tv)

	swipe = SwipeInput.new()
	add_child(swipe)
	swipe.cfg = Config.physics.get("steering", {})
	swipe.ring = Config.feedback.get("steering_ring", {})

	player = CarController.new()
	player.police = _pursuit
	var paint_cfg := JsonData.load_file("res://data/paint.json")
	if not Config.car(car_id).special:
		player.body_color = Paint.color_for(GameState.profile, car_id, paint_cfg)
		var st: Variant = Paint.stripe_for(GameState.profile, car_id, paint_cfg)
		player.stripe_color = st if st is Color else Color(0, 0, 0, 0)
		player.badge_text = Paint.badge_for(GameState.profile, car_id, paint_cfg, Config.car(car_id).display_name)
	player.stats_override = GameState.effective_car(car_id)
	player.kits = GameState.equipped_kits(car_id if not Config.car(car_id).special else (GameState.profile.active_car if Config.car(car_id).key == "lumen" else -1))
	add_child(player)
	LoadPacer.at(0.88, "Rolling out the cars")
	if LoadPacer.due():
		await LoadPacer.frame()
	player.setup(track, car_id, true)

	var n := 0 if (_free or _scripted) else int(cfg.get("suspects", cfg.get("ai_count", 1)))
	var rival_ids := _rival_car_ids(n, car_id)
	var gaps := AIDriver.gap_targets(Config.ai, n, int(Config.ai.get("seed", 1)))
	for i in n:
		if LoadPacer.due():
			await LoadPacer.frame()
		var c := CarController.new()
		c.car_id = rival_ids[i]
		c.body_color = Color(0.85, 0.1, 0.1) if _pursuit else null
		add_child(c)
		c.setup(track, rival_ids[i], false)
		var ai := AIDriver.new()
		ai.configure(Config.ai, _tier, int(Config.ai.get("seed", 1)) + i * 7919, c.model.top_speed)
		if _duel:   # the boss: faster than a tier rival and never makes a mistake
			ai.speed_scale += float(_quest.params.get("boss_speed_bonus", 0.1))
			ai.mistake_per_s = 0.0
			c.body_color = Color(0.9, 0.75, 0.15)
		if _pursuit:
			ai.flee = true
			ai.routes = track.routes
		else:
			ai.race_on(track.road_width)
			ai.set_personality(int(Config.ai.get("seed", 1)), i)
			ai.gap_target = gaps[i]
		c.ai = ai
		rivals.append(c)

	if _pursuit and cfg.has("traffic"):
		if LoadPacer.due():
			await LoadPacer.frame()
		traffic = Traffic.new()
		add_child(traffic)
		await traffic.setup(track, str(cfg.track), cfg.traffic, _rival_car_ids(int(cfg.traffic.count), car_id), track.routes[0])

	if not _free and not _scripted:
		_rec_cars = [player]
		_rec_cars.append_array(rivals)
		if traffic != null:
			_rec_cars.append_array(traffic.cars)
		var rc: Dictionary = Config.feedback.get("replay", {})
		_rec = RaceRecording.new()
		_rec.setup(_rec_cars.size(), float(rc.get("hz", 20.0)), float(rc.get("minutes", 10.0)), float(rc.get("snap_m", 8.0)))

	if LoadPacer.due():
		await LoadPacer.frame()
	LoadPacer.at(0.97, "Ready")
	cam = CameraRig.new()
	add_child(cam)
	cam.target = player
	cam.apply_config(Config.physics.get("camera", {}))
	juice.configure(Config.feedback.get("juice", {}))
	cam.juice = juice
	CarController.set_beam_fade(true)
	_slip.configure(Config.physics.get("slipstream", {}))

	hud = RaceHud.new()
	add_child(hud)
	hud.set_pursuit(_pursuit)
	hud.bind(player, track, rivals, _pursuit)
	var guide_layer := CanvasLayer.new()
	guide_layer.layer = 5
	add_child(guide_layer)
	_guide = TouchGuide.new()
	_guide.swipe = swipe
	guide_layer.add_child(_guide)
	_apply_steer_control()
	hud.pause_pressed.connect(toggle_pause)
	hud.apply_handedness(bool(Prefs.get_s("left_handed")))
	Prefs.changed.connect(_on_pref_changed)

	overlay = DebugOverlay.new()
	add_child(overlay)
	overlay.car = player
	overlay.swipe = swipe
	overlay.visible = OS.get_cmdline_user_args().has("dev=1") or bool(Prefs.get_s("dev_overlay"))   # developer overlay is off by default
	overlay.reset_pressed.connect(func() -> void: request_retry.emit())
	overlay.menu_pressed.connect(func() -> void: request_menu.emit())
	overlay.tuning_changed.connect(apply_config)

	if bot_enabled:
		var bot := AIDriver.new()
		bot.configure(Config.ai, "S", 99, player.model.top_speed)
		bot.rubber_enabled = false
		bot.mistake_per_s = 0.0
		player.ai = bot
	for c in rivals:
		c.sim.auto_respawn = true
	_place_all()
	if bot_enabled:
		player.ai.set_route(track.routes[0], player.model.pos)
	if _scripted:
		_rule = QuestRules.create(str(_quest.mode))
		_rule.setup(self, _quest)
		if _rule is TutorialRule:
			hud.skip_pressed.connect(_ask_skip)
	_setup_feedback()
	_apply_time()
	if not hold:
		begin()
	print("DRIFTLINE %s: track %s %.0f m, %d cars" % [mode_id, track.track_id, track.main.length, rivals.size() + 1])


## The countdown (or the free drive) starts.
func begin() -> void:
	_running = true
	_begin_countdown()


## Builds the track, or takes over the one of the race before when nothing it was built from has changed.
func _load_track() -> void:
	var spec := str(cfg.get("track", ""))
	var key := "%s|%s|%s" % [spec, Prefs.get_s("quality"), UiTheme.colorblind]
	if kept_track != null and str(kept_track.get_meta("key", "")) == key:
		track = kept_track
		add_child(track)
		track.night = track.map_night or _night
	else:
		if kept_track != null:
			kept_track.queue_free()
		track = Track.new()
		add_child(track)
		track.force_night = _night
		await track.load_from(Config.track_data(spec))
		track.set_meta("key", key)
	kept_track = null


## Takes the built track out of this race, for the next one. The race stops here.
func release_track() -> Track:
	if track == null or track.get_parent() != self or not _running:
		return null
	_running = false
	set_physics_process(false)
	remove_child(track)
	return track


## ENV-01: sky, fog, tonemap, glow and sun come from the map's preset in data/environments.json (day, dusk or
## night), then the quality preset trims it. Called again on live setting changes.
func _setup_world(night: bool = false) -> void:
	_env_map = EnvPreset.map_of_track(str(cfg.get("track", "")))
	_world_env = WorldEnvironment.new()
	_world_env.environment = Environment.new()
	add_child(_world_env)
	_sun = DirectionalLight3D.new()
	add_child(_sun)
	_haze = HeatHaze.new()
	add_child(_haze)
	_apply_world()


func _apply_world() -> void:
	_sample = EnvPreset.blend(_day, _time_cfg, clock.hour)
	var p := EnvPreset.for_quality(_sample, Config.physics.get("perf", {}))
	WorldEnv.apply(p, _world_env.environment, _sun)
	_haze.apply(bool(p.get("haze", false)), bool(Config.physics.get("perf", {}).get("haze", false)))


## ENV-10: sky, fog, light, water, windows, lamps, road sheen, flares and headlights for the clock's hour. Twice a second.
func _apply_time() -> void:
	_sample = EnvPreset.blend(_day, _time_cfg, clock.hour)
	var p := EnvPreset.for_quality(_sample, Config.physics.get("perf", {}))
	WorldEnv.update(p, _world_env.environment, _sun)
	_haze.apply(bool(p.get("haze", false)), bool(Config.physics.get("perf", {}).get("haze", false)))
	track.apply_time(_sample)
	lamps_lit = WorldClock.lamps_lit(_time_cfg, _sample)
	_apply_car_lights()
	hud.set_time(WorldClock.text(clock.hour))


func _apply_car_lights() -> void:
	for c: CarController in [player] + rivals + (traffic.cars if traffic != null else []):
		c.set_lights(lamps_lit)


## The clock runs only while racing. The sun moves every frame; everything else twice a second.
func _tick_clock(dt: float) -> void:
	clock.advance(dt)
	if clock.persists and not bot_enabled:
		GameState.profile.clock_hour = clock.hour
		_clock_moved = true
	var sun := EnvPreset.sun_angles(_day, _time_cfg, clock.hour)
	_sun.rotation_degrees = Vector3(sun.x, sun.y, 0.0)
	_refresh += dt
	if _refresh >= float(_time_cfg.refresh_s):
		_refresh = 0.0
		_apply_time()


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
	if not _pursuit:
		_field.setup(rivals.size() + 1, main.length, track.closed)
		_field.lose_s = float(Config.ai.get("night", {}).get("lose_s", 1.5))
		for i in rivals.size():
			rivals[i].ai.field = _field
			rivals[i].ai.me = i + 1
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
	_slip.configure(Config.physics.get("slipstream", {}))
	if _skid:
		_skid.set_cap(SkidMarks.cap_for(Config.physics.get("perf", {})))
		_rival_skid.set_cap(SkidMarks.cap_for(Config.physics.get("perf", {})))


func _physics_process(dt: float) -> void:
	if not _running:
		return
	# ENV-07: timers run on real time (dt / time_scale); slow-motion scales the engine clock, hit-stop skips the tick
	juice.reduced_motion = UiTheme.reduced_motion
	juice.tick(dt / maxf(Engine.time_scale, 0.05))
	Engine.time_scale = juice.time_scale() if state == State.RACING else 1.0
	if state == State.RACING and juice.hitstop_active():
		return
	_tick_car_view()
	match state:
		State.COUNTDOWN:
			swipe.consume_boost()
			swipe.consume_lights()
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
				_record(true)
				Telemetry.event("race_start", {"mode": mode_id, "track": track.track_id, "car": player.car_id, "tier": _tier, "quest": str(_quest.get("id", ""))})
		State.RACING:
			_tick_racing(dt)


func _tick_racing(dt: float) -> void:
	if bot_enabled and race_time > 4.0:   # perf probe for runs with a renderer: averages over the race
		_perf_n += 1
		_perf_proc += Performance.get_monitor(Performance.TIME_PROCESS)
		_perf_phys += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)
		if race_time > 58.0 and not _perf_done:
			_perf_done = true
			print("PERF60: avg process %.2f ms, avg physics %.2f ms over %d frames, fps %d" % [_perf_proc / _perf_n * 1000.0, _perf_phys / _perf_n * 1000.0, _perf_n, Engine.get_frames_per_second()])
	if bot_enabled and race_time > 6.0 and not _perf_printed:
		_perf_printed = true
		var perf: Dictionary = Config.physics.get("perf", {})
		print("PERF: %d draw calls, %d primitives, %d objects; caps smoke %d skid %d flame %d spark %d, quality %s, fps %d" % [Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME), int(perf.get("smoke_max", 0)), int(perf.get("skid_max", 0)), int(perf.get("flame_max", 0)), int(perf.get("spark_max", 0)), str(Prefs.get_s("quality")), Engine.get_frames_per_second()])
		# ENV-08 gate: under 150 draw calls and 400k triangles on screen per map. The headless renderer reports 0, so this
		# only bites on a run with a renderer (--rendering-driver) and prints PERF_FAIL for the soak log to catch.
		var calls := int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		var prims := int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
		if calls >= 150 or prims >= 400000:
			push_error("PERF_FAIL %s: %d draw calls, %d primitives (limits 150 / 400000)" % [track.track_id, calls, prims])
			print("PERF_FAIL %s" % track.track_id)
	race_time += dt
	if not _free and str(_quest.get("id", "")) != "tutorial":
		_tick_clock(dt)
	if not bot_enabled:   # SYS-06: log a stuck event once per episode (under 2 m/s for 5 s)
		if player.model.speed() < 2.0:
			_slow_t += dt
			if _slow_t >= 5.0 and not _stuck_logged:
				_stuck_logged = true
				Telemetry.event("stuck", {"mode": mode_id, "track": track.track_id, "pos": [snappedf(player.model.pos.x, 0.1), snappedf(player.model.pos.y, 0.1)]})
		else:
			_slow_t = 0.0
			_stuck_logged = false
	_tick_slipstream(dt)
	_tick_headlights()
	if bot_enabled:
		player.tick_ai(0.0, dt)
	else:
		player.tick_player(swipe.poll(dt), swipe.handbrake, swipe.consume_boost(), dt)
	_feedback(dt)
	if _free:
		return
	if _scripted:
		_rule.tick(dt)
		_hud_acc += dt
		if _hud_acc >= 0.1:
			_hud_acc = 0.0
			hud.set_text(_rule.hud_text())
		if _rule.finished and state == State.RACING:
			_finish_quest(_rule.success, _rule.medal, _rule.lines, _rule.bonus_dd)
		return
	if _pursuit:
		_tick_pursuit(dt)
	else:
		_tick_race(dt)
	_car_collisions()
	if state == State.RACING:
		_record()
	_hud_acc += dt
	if _hud_acc >= 0.1 and state == State.RACING:
		_hud_acc = 0.0
		_update_hud()


## GDM-15: the headlight button (touch or L), only while the lamps are lit. Lights are on at the start and again after
## every day.
func _tick_headlights() -> void:
	var pressed := swipe.consume_lights()
	var usable := _can_blind and lamps_lit
	if not usable:
		lights_on = true
	elif pressed:
		lights_on = not lights_on
	if player.is_dark() == lights_on:
		player.set_dark(not lights_on)
	hud.set_headlights(usable, lights_on)
	swipe.lights_rect = hud.lights_rect()


## GDM-15: "Sees you" / "Lost you" over the nearest rival ahead.
func _tick_sight() -> void:
	var best := -1
	if _can_blind and lamps_lit:
		var near := float(Config.ai.get("night", {}).get("tag_range_m", 20.0))
		for i in rivals.size():
			var g := _field.gap(0, i + 1)
			if g > 0.0 and g <= near:
				near = g
				best = i
	if best >= 0:
		var at := rivals[best].global_position + Vector3(0.0, float(Config.feedback.get("headlights", {}).get("tag_height_m", 2.8)), 0.0)
		if not cam.is_position_behind(at):
			var state := RaceHud.SIGHT_SEES if _field.sees(best + 1, 0, rivals[best].ai.craft.side_len_m) else RaceHud.SIGHT_LOST
			hud.set_sight(state, cam.unproject_position(at))
			return
	hud.set_sight(RaceHud.SIGHT_NONE, Vector2.ZERO)


## Name tags and headlamps follow the race camera. The replay places its own.
func _tick_car_view() -> void:
	if _replay != null:
		return
	for c: CarController in [player] + rivals + (traffic.cars if traffic != null else []):
		c.update_tag(cam, player.model.pos, player.model.heading)   # the player has no tag
		c.face_lamps(cam.global_position)


## GDM-19, before the player's own step. Rivals are the only lead cars (suspects in Pursuit): traffic is not one, and
## Test Drive and scripted quests have no rivals.
func _tick_slipstream(dt: float) -> void:
	var sim := player.sim
	var hits := sim.wall_hits + sim.car_bumps + sim.respawns
	var towed := false
	if hits != _slip_hits:
		_slip_hits = hits
		_slip.reset()
	else:
		for c in rivals:
			if _slip.in_tow(player.model.pos, player.model.vel, c.model.pos, c.model.vel):
				towed = true
				break
		_slip.tick(towed, dt)
	player.model.slip_strength = _slip.strength
	hud.set_slipstream(_slip.strength)


# --- Circuit / Sprint ---------------------------------------------------------

func _tick_race(dt: float) -> void:
	_field.lamps = lamps_lit
	_field.set_lights(0, lights_on, dt)
	for i in rivals.size() + 1:
		var sim := _car(i).sim
		_field.set_car(i, track.main, sim.model.pos, sim.main_idx, sim.model.speed())
	for i in rivals.size():
		rivals[i].tick_ai(progress[i + 1].unwrapped - progress[0].unwrapped, dt)
	_tick_sight()
	var main := track.main
	for i in progress.size():
		var car := _car(i)
		var ev := progress[i].update(main.s_of(car.sim.main_idx), car.sim.main_lat)
		if i == 0:
			if not _lap_armed and progress[0].armed:
				_lap_armed = true
				ghost.begin_lap()
				lap_start = race_time
			_player_event(ev)
		elif progress[i].finished and finish_time[i] == INF:
			finish_time[i] = race_time
	if _lap_armed and track.closed:
		ghost.tick(dt, player.model.pos, player.model.heading)
		_update_ghost()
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
	if ev in ["checkpoint", "lap", "finish"] and track.flares != null:
		track.flares.burst(track.main.s_of(player.sim.main_idx))   # ENV-09: the gate's flares flare up as the player passes
	match ev:
		"checkpoint":
			AudioManager.sfx("roulette_tick", 1.4)
			hud.banner("CHECKPOINT %d/%d" % [rp.next_cp, rp.cps.size()], 0.6, UiTheme.checkpoint_color())
		"lap", "finish":
			var lt := race_time - lap_start
			ghost.finish_lap(lt)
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
			ghost.begin_lap()
			lap_start = race_time
			hud.banner("LAP NOT COUNTED", 1.5)
		"missed":
			_slip.reset()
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
	if _duel:   # Tier King Duel: beating the boss clears the quest (no race payout)
		_finish_quest(place == 1, "", ["You finished %s." % _ord(place)], 0)
		return
	var banked := player.sim.scorer.banked
	var lv0: int = 1 if bot_enabled else GameState.profile.level
	var xp0: int = 0 if bot_enabled else GameState.profile.xp
	var clean := ResultsCalc.is_clean(player.sim.wall_hits, player.sim.car_bumps)   # UI-06 clean-race bonus
	var res := _award({"mode": mode_id, "track": track.track_id, "tier": _tier, "place": place, "points": banked, "night": _night_race, "clean": clean})
	var lines: Array[String] = []
	lines.append("TIME  %s" % RaceHud.fmt_time(finish_time[0]))
	if penalty > 0.0:
		lines.append("(includes +%d s penalty)" % int(penalty))
	if best_lap < INF and _laps > 1:
		lines.append("BEST LAP  %s" % RaceHud.fmt_time(best_lap))
	lines.append("DRIFT SCORE  %d" % int(banked))
	if player.sim.respawns > 0:
		lines.append("RESPAWNS  %d" % player.sim.respawns)
	lines.append("")
	lines.append_array(_award_lines(res))
	var info: Array[String] = ["TIME  %s" % RaceHud.fmt_time(finish_time[0])]
	if penalty > 0.0:
		info.append("includes +%d s penalty" % int(penalty))
	if best_lap < INF and _laps > 1:
		info.append("BEST LAP  %s" % RaceHud.fmt_time(best_lap))
	if player.sim.respawns > 0:
		info.append("respawns %d" % player.sim.respawns)
	var unlocks: Array[String] = []
	for up: Dictionary in res.levels:
		for tier: String in Config.tiers.get("order", []):
			if Config.tier_unlock_level(tier) == up.level:
				unlocks.append(tier)
	var data := {"title": "%s of %d" % [_ord(place), progress.size()], "place": place, "total": progress.size(), "header": "%s  ·  %s  ·  TIER %s" % [track.display_name.to_upper(), mode_id.to_upper(), _tier],
		"time_text": RaceHud.fmt_time(finish_time[0]), "best_text": RaceHud.fmt_time(best_lap) if best_lap < INF else "-", "stars": ResultsCalc.stars(place, _tier, Config.economy),
		"score": int(banked), "dd": int(res.dd), "place_dd": int(res.place_dd), "drift_dd": int(res.drift_dd), "first_win_dd": int(res.first_win_dd),
		"clean": clean, "clean_dd": int(res.clean_dd), "xp": int(res.xp), "style_mult": float(res.get("style_mult", 1.0)),
		"level_before": lv0, "xp_before": xp0, "xp_after": int(res.xp) if bot_enabled else GameState.profile.xp,
		"levels": res.levels, "unlocks": unlocks, "lines": info}
	_show_results("%s of %d" % [_ord(place), progress.size()], lines, data)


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
	_levelup = _levelup or res.levels.size() > 0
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
	if _duel:
		var boss: CarStats = null
		for c in Config.roster:
			if c.tier == _tier and c.id != player_id and (boss == null or c.performance_rating > boss.performance_rating):
				boss = c
		return [boss.id] as Array[int]
	var pool: Array = []
	for c in Config.roster:
		if c.tier == _tier and c.id != player_id:
			pool.append(c)
	if pool.is_empty():
		pool.append(Config.car(player_id))
	var pr: int = player.stats_override.total_rating() if player != null and player.stats_override != null else Config.car(player_id).performance_rating
	return Matchmaking.pick(pool, pr, n)   # rivals close to the player's PR inside the event tier


# --- Police Pursuit -----------------------------------------------------------

func _tick_pursuit(dt: float) -> void:
	if traffic != null and traffic.tick(dt, player):
		player.sim.scorer.on_wall_hit()
		_impact_fx("hit", false)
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


func _show_results(title: String, lines: Array[String], data: Dictionary = {}) -> void:
	swipe.enabled = false
	lights_on = true
	player.set_dark(false)
	hud.set_headlights(false, true)
	hud.set_sight(RaceHud.SIGHT_NONE, Vector2.ZERO)
	hud.show_hint("")
	hud.set_slipstream(0.0)
	print("RESULT: %s | %s" % [title, " | ".join(lines)])
	Telemetry.event("race_finish", {"mode": mode_id, "track": track.track_id, "result": title, "time": snappedf(race_time, 0.1), "respawns": player.sim.respawns, "wall_hits": player.sim.wall_hits, "quest": str(_quest.get("id", ""))})
	_record(true)   # the last frame, at the finish time
	var r := ResultsScreen.new()
	_results = r
	r.can_replay = _rec != null and _rec.count > 1
	add_child(r)
	r.replay.connect(open_replay)
	if data.is_empty():
		r.show_results(title, lines, _levelup)
	else:
		r.show_race(data, _levelup)
	AudioManager.engine_stop()
	AudioManager.music_for("results")
	AudioManager.sfx("finish" if _levelup else "coin")
	Haptics.pulse("reward")
	r.retry.connect(func() -> void: request_retry.emit())
	r.menu.connect(func() -> void: request_menu.emit())


static func _ord(n: int) -> String:
	match n:
		1: return "1st"
		2: return "2nd"
		3: return "3rd"
	return "%dth" % n


# --- GDM-21 replay ----------------------------------------------------------------------

func _record(force: bool = false) -> void:
	if _rec == null:
		return
	for i in _rec_cars.size():
		_rec.note_counts(race_time, i, _rec_cars[i].sim.wall_hits, _rec_cars[i].sim.car_bumps)
	if not _rec.begin(race_time, force):
		return
	for i in _rec_cars.size():
		var c := _rec_cars[i]
		var flags := (RaceRecording.DRIFT if c.model.drifting else 0) | (RaceRecording.BRAKE if c.sim.braking else 0) | (RaceRecording.BOOST if c.sim.boost.is_active() else 0)
		_rec.set_car(i, c.model.pos, c.model.heading, c.sim.steer, flags)


## Hides Results, the HUD and the steering ring and plays the recording on the loaded track with the same cars.
func open_replay() -> void:
	if _replay != null or _rec == null or _rec.count < 2:
		return
	_results.visible = false
	hud.visible = false
	_guide.visible = false
	overlay.visible = false
	if _ghost_mesh:
		_ghost_mesh.visible = false
	_replay = ReplayPlayer.new()
	_replay.rec = _rec
	_replay.track = track
	_replay.cars = _rec_cars
	_replay.cam_rig = cam
	_replay.skid = _skid
	_replay.rival_skid = _rival_skid
	_replay.rivals = rivals
	_replay.pursuit = _pursuit
	_replay.close_requested.connect(close_replay)
	add_child(_replay)


## Back to the same Results screen.
func close_replay() -> void:
	if _replay == null:
		return
	_replay.stop()
	_replay.queue_free()
	_replay = null
	_results.visible = true
	hud.visible = true
	_apply_steer_control()


# --- GDM-10 side quests ---------------------------------------------------------------

## Flat glowing disc on the ground (zones, drop points, pickups). Placeholder art.
func add_marker(pos: Vector2, color: Color, radius: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius
	cyl.height = 0.12
	cyl.radial_segments = 16
	cyl.rings = 1
	mi.mesh = cyl
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(color.r, color.g, color.b, 0.45)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = 1.2
	mi.material_override = m
	mi.position = Vector3(pos.x, track.height_at(pos) + 0.12, pos.y)
	# Beacon: a tall thin glowing pillar so the objective is visible from far away (quest marker, was a flat disc only).
	var beacon := MeshInstance3D.new()
	var pil := CylinderMesh.new()
	var h := clampf(radius * 1.5, 6.0, 24.0)
	pil.top_radius = 0.25
	pil.bottom_radius = 0.6
	pil.height = h
	pil.radial_segments = 8
	pil.rings = 1
	beacon.mesh = pil
	var bm := StandardMaterial3D.new()
	bm.albedo_color = Color(color.r, color.g, color.b, 0.35)
	bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	beacon.material_override = bm
	beacon.position = Vector3(0, h * 0.5, 0)
	mi.add_child(beacon)
	add_child(mi)
	return mi


## Drift zone gate across the road at s on the main road (entry or exit). Visual only: the trigger is the s interval.
func add_gate(s: float, kit: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = PropKits.mesh(kit)
	mi.material_override = MeshBuilder.prop_material(1.0)
	var pos := track.main.pos_at_s(s)
	mi.position = Vector3(pos.x, track.height_at(pos), pos.y)
	mi.rotation.y = -track.main.heading_at_s(s)
	mi.scale.x = track.road_width / 14.0   # modelled for the 14 m road
	add_child(mi)
	return mi


## Small orange traffic cone (low-poly).
func add_cone(pos: Vector2) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = PropKits.mesh("cone")
	mi.material_override = MeshBuilder.prop_material(0.0)
	mi.scale = Vector3.ONE * (1.1 / mi.mesh.get_aabb().size.y)   # 1.1 m tall, as before
	mi.position = Vector3(pos.x, track.height_at(pos), pos.y)
	add_child(mi)
	return mi


## Pays the quest through GameState (autosave). Bots never touch the save.
func _finish_quest(success: bool, medal: String, extra: Array[String], bonus_dd: int) -> void:
	if str(_quest.id) == "tutorial":
		_finish_tutorial()
		return
	state = State.FINISHED
	var out := {"first": false, "dd": 0, "gold": 0, "items": [], "medal_dd": 0, "medal_gold": 0}
	if success:
		if bot_enabled:
			out = Quests.complete(Profile.new_game(1), _quest, true, medal, Config.quests, Config.kits, RandomNumberGenerator.new())
		else:
			out = GameState.complete_quest(_quest, true, medal, bonus_dd)
	var lines: Array[String] = []
	lines.append_array(extra)
	lines.append("")
	if success:
		lines.append("QUEST COMPLETE%s" % ("  (%s)" % medal.to_upper() if medal != "" else ""))
		lines.append("%s clear: +%d DD  +%d Gold" % ["First" if out.first else "Replay (25%)", out.dd + bonus_dd, out.gold])
		if out.medal_dd > 0 or out.medal_gold > 0:
			lines.append("MEDAL BONUS: +%d DD  +%d Gold" % [out.medal_dd, out.medal_gold])
		for it in out.items:
			lines.append("REWARD: %s" % it)
	else:
		lines.append("QUEST FAILED. Try again!")
	_show_results(str(_quest.title).to_upper(), lines)


# --- pause (HUD button, Android back) ---------------------------------------------------

## Android back during a race: closes settings over the pause menu first, otherwise pauses or resumes.
func go_back() -> void:
	if _replay != null:
		close_replay()
		return
	if _pause_menu and _pause_menu.close_settings():
		return
	toggle_pause()


func toggle_pause() -> void:
	if state == State.FINISHED:
		return
	if _pause_menu:
		_resume()
	else:
		get_tree().paused = true
		AudioManager.set_race_paused(true)
		_pause_menu = PauseMenu.new()
		_pause_menu.track = track
		_pause_menu.player = player
		_pause_menu.rivals = rivals
		_pause_menu.info = {"route": track.display_name, "lap": (progress[0].laps_done + 1) if not progress.is_empty() else 1, "laps": _laps if track.closed else 0, "place": _place_of_player() if not progress.is_empty() else 0, "time": race_time}
		add_child(_pause_menu)
		_pause_menu.resume.connect(_resume)
		_pause_menu.retry.connect(_ask_restart)
		_pause_menu.quit.connect(_ask_quit)
		_pause_menu.dev_tools.connect(func() -> void:
			overlay.visible = not overlay.visible
			_resume())


# --- UI-20 prompts: leaving, restarting and skipping lose something, so they ask first ---

func _ask_restart() -> void:
	ConfirmPrompt.ask(self, "Restart?", "You start again from the beginning. The progress of this run is lost.", "Restart", "Keep driving",
		func() -> void: request_retry.emit())


func _ask_quit() -> void:
	var title := "Leave the race?"
	var text := "This race will not count and you earn nothing for it."
	if _free:
		title = "Leave the test drive?"
		text = "You go back to where you came from."
	elif _rule is TutorialRule:
		title = "Leave the tutorial?"
		text = "You can start it again from the Events room."
	elif not _quest.is_empty():
		title = "Give up the quest?"
		text = "It stays on the board, but you earn nothing for this attempt."
	elif _pursuit:
		title = "Call off the chase?"
		text = "The suspect gets away and you earn nothing."
	ConfirmPrompt.ask(self, title, text, "Leave", "Keep driving", func() -> void: request_menu.emit())


func _ask_skip() -> void:
	if state == State.FINISHED:
		return
	var rw: Dictionary = Config.tutorial.reward
	var text := "You can still play every event."
	if not GameState.profile.tutorial_done:
		text = "You miss the reward for finishing it: %d Drift Dollars and a parts package. You can still play every event." % int(rw.dd)
	var was := AudioManager.is_race_paused()
	AudioManager.set_race_paused(true)
	ConfirmPrompt.ask(self, "Skip the tutorial?", text, "Skip it", "Keep learning", (_rule as TutorialRule).skip).closed.connect(
		func(_accepted: bool) -> void: AudioManager.set_race_paused(was))


## Floating or fixed steering (GDM-03). A change drops any held finger. The fixed ring shows even with the guide off.
func _apply_steer_control() -> void:
	var fixed := str(Prefs.get_s("steer_control")) == "fixed"
	if swipe.fixed != fixed:
		swipe.reset()
		swipe.fixed = fixed
	_guide.visible = fixed or bool(Prefs.get_s("touch_guide"))
	_guide.queue_redraw()
	if fixed:
		var view := swipe.get_viewport().get_visible_rect().size
		var r := swipe.ring_radius()
		hud.set_steer_control(true, view.y - swipe.ring_centre().y + r, r)
	else:
		hud.set_steer_control(false)


func _resume() -> void:
	_apply_steer_control()   # a mode changed in the pause menu applies now
	AudioManager.set_race_paused(false)
	get_tree().paused = false
	if _pause_menu:
		_pause_menu.queue_free()
		_pause_menu = null


## Live settings (SYS-02): quality caps, shadows, draw distance, HUD side.
func _on_pref_changed(key: String) -> void:
	match key:
		"left_handed":
			hud.apply_handedness(bool(Prefs.get_s("left_handed")))
		"dev_overlay":
			overlay.visible = bool(Prefs.get_s("dev_overlay"))
		"steer_control", "touch_guide":
			if not get_tree().paused:
				_apply_steer_control()
		_:
			apply_config()
			_apply_world()


func _exit_tree() -> void:
	if _clock_moved:
		GameState.save()
	Engine.time_scale = 1.0
	AudioManager.engine_stop(self)   # freed after the next race has started: leave that one's sound alone
	if Prefs.changed.is_connected(_on_pref_changed):
		Prefs.changed.disconnect(_on_pref_changed)


func _finish_tutorial() -> void:
	state = State.FINISHED
	var skipped := (_rule as TutorialRule).skipped
	var r: Dictionary
	if bot_enabled:
		r = Ftue.complete_tutorial(Profile.new_game(1), Config.tutorial, skipped)   # bot runs never touch the save
	else:
		r = GameState.complete_tutorial(skipped)
	var lines: Array[String] = []
	if skipped:
		lines.append("You skipped the tutorial.")
		lines.append("Every event is open to you.")
	else:
		lines.append("You can steer, drift on the handbrake and fire nitro.")
		lines.append("")
		if r.granted:
			lines.append("REWARD: +%d Drift Dollars" % r.dd)
			lines.append("REWARD: %d Parts Package" % r.packages)
		lines.append("")
		lines.append("Next: open the SHOP and install your first upgrade.")
	_show_results("TUTORIAL SKIPPED" if skipped else "TUTORIAL COMPLETE", lines)


# --- SYS-05 audio / haptics / VFX hooks -----------------------------------------------------

func _setup_feedback() -> void:
	AudioManager.race_music()
	AudioManager.engine_start(player.car_id, self)
	_skid = SkidMarks.new()
	add_child(_skid)
	_skid.set_cap(SkidMarks.cap_for(Config.physics.get("perf", {})))
	_rival_skid = SkidMarks.new()
	add_child(_rival_skid)
	_rival_skid.set_cap(SkidMarks.cap_for(Config.physics.get("perf", {})))


## Per tick: edge-triggered effects (drift start, boost, wall hit, car bump, respawn) + engine/skid sound + skid marks.
func _feedback(dt: float) -> void:
	var sim := player.sim
	var drifting := sim.model.drifting
	var boosting := sim.boost.is_active()
	var sliding := DriftScorer.fx_strength(sim.model.slip_deg(), drifting, Config.feedback.vfx.drift_fx) > 0.0
	if sliding and not _prev_drift:   # one pulse per drift, once the slide is visible
		Haptics.pulse("drift_start")
	if boosting and not _prev_boost:
		var b: Dictionary = Config.feedback.vfx.boost
		AudioManager.sfx("boost")
		Haptics.pulse("boost")
		cam.shake(float(b.shake_amp), float(b.shake_dur_s))
		juice.on_boost_start()
	_prev_drift = sliding or (_prev_drift and drifting)
	_prev_boost = boosting
	hud.set_speed_lines(boosting or _slip.strength > _slip.lines_above, 1.0 if boosting else _slip.lines_alpha)
	if juice.on_combo(sim.scorer.combo) and track.map_id == "closed_circuit":
		AudioManager.sfx("crowd_cheer")   # the crowd cheers a big combo on the circuit
		if track.life != null:
			track.life.cheer()
	_wall_feedback()
	_player_respawn()
	_skid.update(player, dt)
	for c in rivals:
		if not c.frozen:
			_rival_skid.update(c, dt)
	AudioManager.drive_update(player)


## Wall hit / car bump reactions for the player (GDM-05, ENV-07): shake, haptic, sound, sparks (orange on a wall, white
## on a bump), the red SLOWED tag on a wall or BUMP popup on a car, a 40 ms hit-stop and a paint flash. A graze shakes less
## than a hit.
func _wall_feedback() -> void:
	var sim := player.sim
	var graze := sim.wall_graze
	var ev := sim.consume_wall_event()
	if ev == "":
		return
	_impact_fx(ev, graze)


func _impact_fx(ev: String, graze: bool) -> void:
	var w: Dictionary = Config.physics.walls
	var sp: Dictionary = Config.feedback.get("sparks", {})
	if ev == "bump":
		cam.shake(float(w.collision.shake_amp), float(w.collision.shake_dur_s))
		hud.popup("BUMP", "BUMP")
	else:
		var amp := float(w.shake.get("graze_amp", w.shake.hit_amp)) if graze else float(w.shake.hit_amp)
		var dur := float(w.shake.get("graze_dur_s", w.shake.hit_dur_s)) if graze else float(w.shake.hit_dur_s)
		cam.shake(amp, dur)
		hud.tag_slowed()
		player.spark_burst(Color.html(str(sp.get("wall", "#FF7A1A"))))
	Haptics.pulse("collision")
	AudioManager.sfx("wall_hit")
	juice.on_impact()
	player.contact_flash()


## Car-to-car contact between the player and every AI car, and between the AI cars themselves (CarCollision).
func _car_collisions() -> void:
	if rivals.is_empty() or state != State.RACING or _respawning:
		return
	var cc: Dictionary = Config.physics.walls.collision
	if _sims.size() != rivals.size() + 1:
		_sims.clear()
		for i in rivals.size() + 1:
			_sims.append(_car(i).sim)
	CarCollision.resolve_all(_sims, cc, _bumped)
	for k in range(0, _bumped.size(), 2):
		var one := _car(_bumped[k])
		var two := _car(_bumped[k + 1])
		# white sparks and a paint flash on BOTH cars (also AI against AI); the rival's name tag flashes
		var white := Color.html(str(Config.feedback.get("sparks", {}).get("bump", "#FFFFFF")))
		for car in [one, two]:
			car.spark_burst(white)
			car.contact_flash()
		if _skid != null:   # a paint-scrape streak on the road where they touched
			_skid.scrape((one.sim.model.pos + two.sim.model.pos) * 0.5, one.position.y, one.sim.model.vel - two.sim.model.vel)


## The player is put back on the road after a short fade (SYS-03 rule 8). Rivals respawn at once inside VehicleSim.
func _player_respawn() -> void:
	for c in rivals:
		c.sim.racing = state == State.RACING
	player.sim.racing = state == State.RACING and not _respawning
	if _respawning or player.sim.respawn_reason == "":
		return
	if state != State.RACING or race_time < float(Config.physics.walls.respawn.min_race_time_s):
		player.sim.respawn_reason = ""
		return
	if bot_enabled:   # headless soak: no fade, just count it
		Telemetry.event("respawn", {"reason": player.sim.respawn_reason, "track": track.track_id})
		player.sim.respawn_to_road()
		return
	_respawning = true
	AudioManager.sfx("respawn")
	var fade_s := float(Config.physics.walls.respawn.fade_s)
	Telemetry.event("respawn", {"reason": player.sim.respawn_reason, "track": track.track_id, "mode": mode_id})
	if _fade == null:
		var layer := CanvasLayer.new()
		layer.layer = 30
		add_child(layer)
		_fade = ColorRect.new()
		_fade.color = Color(0, 0, 0, 0)
		_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
		layer.add_child(_fade)
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 1.0, fade_s)
	tw.tween_callback(func() -> void:
		player.sim.respawn_to_road()
		player._apply_transform())
	tw.tween_property(_fade, "color:a", 0.0, fade_s)
	tw.tween_callback(func() -> void: _respawning = false)


## Last lap only: a translucent car follows the player's best lap (GDM-07 rule 4).
func _update_ghost() -> void:
	var last_lap := _laps > 1 and progress[0].laps_done == _laps - 1 and bool(Prefs.get_s("ghost_car"))
	if not last_lap or not ghost.has_ghost():
		if _ghost_mesh:
			_ghost_mesh.visible = false
		return
	if _ghost_mesh == null:
		_ghost_mesh = MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(1.9, 1.1, 4.4)
		_ghost_mesh.mesh = bm
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.5, 0.9, 1.0, 0.35)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_ghost_mesh.material_override = m
		add_child(_ghost_mesh)
	var pose := ghost.pose_at(race_time - lap_start)
	_ghost_mesh.visible = true
	_ghost_mesh.position = Vector3(pose.pos.x, track.height_at(pose.pos) + 0.7, pose.pos.y)
	_ghost_mesh.rotation.y = -float(pose.heading)
