class_name RaceDirector
extends Node3D
## Runs one event: Circuit (GDM-07), Sprint (GDM-08) or Police Pursuit (GDM-09).
## Builds track, cars, camera and HUD from data/*.json, ticks every car in a fixed order,
## tracks laps/checkpoints/bust meters and shows the results screen.

signal request_retry
signal request_menu
signal lineup_ready(rows: Array)   # GDM-27: early in setup(), for the loading screen

enum State { COUNTDOWN, RACING, FINISHED }

var mode_id := "circuit"
var cfg: Dictionary = {}
var track: Track
var controls: RaceInput
var cam: CameraRig
var player: CarController
var rivals: Array[CarController] = []
var progress: Array[RaceProgress] = []   # [0] = player, then rivals (circuit / sprint)
var finish_time: Array[float] = []
var suspect_routes: Array[SuspectRoute] = []   # hunt: each suspect picks its way
var gone: Array[bool] = []                # race pursuit: a racer that reached the finish
var away := 0.0                           # hunt: seconds the suspect has been too far
var last_seen := Vector2.INF              # hunt: where it was when it was lost
var hunt := false                         # pursuit of one suspect over the whole map
var chase := false                        # race pursuit: street racers on a race route
var _chase_progress: Array[RaceProgress] = []
var hud: RaceHud
var health_on := false        # Big Rework page 3: damage and tyre wear count in this race
var _car_kept := false        # the player's damage and wear are in the save
var _out_t := 0.0             # seconds the wrecked player has been rolling
var overlay: DebugOverlay
var _step: StepDown            # automatic step-down; null headless
var _step_us := 0
var _lit_rivals: Array = []
var _offer_30 := false

var state := State.COUNTDOWN
var countdown := 0.0
var race_time := 0.0
var lap_start := 0.0
var ghost := GhostLap.new()
var _ghost_mesh: MeshInstance3D
var _ghost_air := AirMotion.new()       # ghosts store no height
var _ghost_car_air := AirMotion.new()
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
var _cast: Array[Dictionary] = []   # GDM-27: data/rivals.json drivers, one per rival; empty where nobody has a name
var _card_i := -1                   # whose card is up, and for how long
var _card_s := 0.0
var _seed := 1                      # deals the rivals, their types and their gaps
var _sims: Array[VehicleSim] = []
var _bumped: Array[int] = []
var _field := AiField.new()   # what the rivals see of each other and of the player (SYS-03)
var _slip := Slipstream.new()  # GDM-19: the player's tow behind rivals or suspects
var _slip_hits := 0            # wall hits + bumps + respawns at the last look; a new one drops the tow
var _rec: RaceRecording        # GDM-21: footage of this race (null in Test Drive and scripted quests)
var _rec_cars: Array[CarController] = []
var _rec_main := 0             # how many of them race: the player, then the rivals
var _replay: ReplayPlayer
var _results: ResultsScreen
var _best := BestMoment.new()   # UI-25
var _picture := false          # the results picture is being taken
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
var _quest_place := 0      # the player's place in a Tier King quest
var _free := false          # test drive: free driving, no rivals, no results
var _tier := "F"
var _quest: Dictionary = {}     # GDM-10 side quest being played (empty = normal event)
var _rule: QuestRule            # special mode rule script (null for Tier King Duel / normal events)
var _duel := false
var _touge: TougeRules        # GDM-30
var _tandem: TandemRules      # Big Rework page 11
var _daily_note := ""         # what the finish says about the daily challenge
var extra_cars: Array[CarController] = []   # GDM-29 traffic: lamps and lights like everyone else's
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
var weather := "clear"        # GDM-25
var streaks: LightStreaks     # ENV-14
var _wx: Dictionary = {}
var _rain: Rain
var _leaves: LeafPiles        # GDM-26
var season := ""              # ENV-16: "" = none
var _season: Dictionary = {}  # Season.of() on this map
var _patches: RoadSeason
var police: PoliceChase        # GDM-31; null = no police in this race
var road_traffic: RoadTraffic  # Big Rework page 4: sprints on four maps and every pursuit
var hazards: SetHazards        # what a map set moves with the race clock
var train: SetTrain            # the freight train of a map with a railway
var jump: JumpRecord           # the drops of The Steps
var _fog_top := NAN            # the height of the teahouse, where the morning fog is thin
var _hazard_sims: Array = []
var tools: PursuitTools        # GDM-32; Police Pursuit only
var lit_up := false            # the chopper's light is on the player
var _fall: SeasonFall
var _dark := 0.0              # GDM-15: the view closing in with the lights off, 0..1
var _lines_a := 0.0
var _cam_at := Vector3.ZERO
var lights_on := true          # GDM-15: the player's own headlights
var _can_blind := false        # Circuit and Sprint only
var _tip_wait := 0.0           # ONB-01: seconds to the next look for a tip
var _env_map := ""
var _env_cfg: Dictionary = {}
var _world_env: WorldEnvironment
var _sun: DirectionalLight3D
var _haze: HeatHaze
var juice := Juice.new()      # ENV-07 hit-stop, boost zoom, combo slow-motion, camera roll
var quest_result: Dictionary = {}
var hold := false          # main.gd: wait for begin() after setup() (the loading screen is still up)
var ctx: Dictionary = {}   # GDM-22, GDM-18: what the event belongs to and changes: {kind: "campaign" | "trial", event_id, ranked, loaner,
						   # night, hour, laps, rivals, suspects, cast, who, king, bonus, help}. Empty = a normal event.
var input_steer := 0.0     # what the player pressed this tick, for the time trial's recording
var input_handbrake := false
var input_brake := false
var input_boost := false
var paused_ms := 0         # wall clock spent in the pause menu
var _pause_from := 0
var _dirt_points := 0.0    # drift points earned on dirt
var _was_last := false     # last when the final lap (or the last part of a sprint) began
var _radio_final := false
var kept_track: Track      # main.gd: the track of the race before, used again when it is the same one (a restart)
var _running := false
var bot_enabled := false   # test hook: AI drives the player car (headless end-to-end runs)


func _all_cars() -> Array[CarController]:
	var out: Array[CarController] = [player]
	out.append_array(rivals)
	return out


## 0 = the player, then the rivals.
func racer(i: int) -> CarController:
	return _car(i)


func night_amount() -> float:
	return _night_amount()


func give_grip(c: CarController) -> void:
	_give_grip(c)


func last_lap() -> bool:
	if progress.is_empty():
		return false
	return progress[0].laps_done >= _laps - 1 and _laps > 1 if track.closed else progress[0].unwrapped > track.main.length * 0.7


func _night_amount() -> float:
	return clampf(float((_sample.get("w", Vector3.ZERO) as Vector3).z), 0.0, 1.0)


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
	ctx = p_event.get("ctx", {})
	_tier = str(_quest.tier) if _duel else Config.car(car_id).tier
	cfg = Config.modes.get(mode_id, {})
	if not p_event.is_empty():   # Event Select: chosen route and event tier
		cfg = cfg.duplicate()
		cfg["track"] = p_event.track
		_tier = str(p_event.tier)
	if not _quest.is_empty():
		cfg = {"track": _quest.track, "laps": int(_quest.params.get("laps", 1)), "ai_count": 1 if _duel else 0}
	if ctx.has("rivals"):
		cfg["ai_count"] = int(ctx.rivals)
	if ctx.has("suspects"):
		cfg["suspects"] = int(ctx.suspects)
	_laps = int(cfg.get("laps", 1))
	_can_blind = mode_id == "circuit" or mode_id == "sprint" or mode_id == "touge"
	if bot_enabled:   # dev: bot=1 track=city:downtown_loop picks the route of a bot run (PERF: line per map)
		for a in OS.get_cmdline_user_args():
			if a.begins_with("track="):
				cfg = cfg.duplicate()
				cfg["track"] = a.substr(6)

	hunt = _pursuit and str(cfg.get("track", "")).ends_with(":pursuit")
	chase = _pursuit and not hunt
	if chase:
		_laps = int(ctx.get("laps", 1))
	if not ctx.is_empty():
		_night = bool(ctx.get("night", false))
	elif _quest.is_empty() and not p_event.is_empty():
		_night = _night or EventVariants.night(_tier, Config.modes.get("tier_variants", {}))   # top tier races at night
	_time_cfg = WorldClock.load_config()
	clock = WorldClock.for_race(_time_cfg, GameState.profile.clock_hour, _night)
	if ctx.has("hour"):   # SYS-08: a board starts at the same hour on every phone
		clock = WorldClock.new(_time_cfg, float(ctx.hour))
		clock.persists = false
	_env_cfg = EnvPreset.load_config()
	var lit := float(_env_cfg.maps.get(EnvPreset.map_of_track(str(cfg.get("track", ""))), {}).get("hour", -1.0))
	if lit >= 0.0:   # a map with its own light holds it; night events and boards keep their hour
		clock = WorldClock.held(_time_cfg, clock.hour if _night or ctx.has("hour") else lit)
	_wx = Weather.load_config()
	season = _pick_season(p_event)
	_season = Season.of(season, EnvPreset.map_of_track(str(cfg.get("track", ""))))
	weather = _pick_weather(p_event)
	_day = EnvPreset.day_frames(_env_cfg, EnvPreset.map_of_track(str(cfg.get("track", ""))))
	_night = bool(EnvPreset.blend(_day, _time_cfg, clock.hour).night)
	_night_race = _night
	_setup_world(_night)
	_deal_rivals(p_event, car_id)
	await _load_track()
	if mode_id == "circuit" and track.map_id != "":
		_laps = track.laps
	if mode_id == "circuit" and ctx.has("laps"):
		_laps = int(ctx.laps)
	elif mode_id == "circuit" and _quest.is_empty() and not p_event.is_empty():   # tier variant (Event Select only)
		var tv: Dictionary = Config.modes.get("tier_variants", {})
		_laps = EventVariants.laps(_laps, _tier, tv)

	controls = RaceInput.new()
	add_child(controls)

	player = CarController.new()
	player.police = _pursuit
	var paint_cfg := JsonData.load_file("res://data/paint.json")
	if not Config.car(car_id).special:
		player.body_color = Paint.color_for(GameState.profile, car_id, paint_cfg)
		var st: Variant = Paint.stripe_for(GameState.profile, car_id, paint_cfg)
		player.stripe_color = st if st is Color else Color(0, 0, 0, 0)
		player.decals = DecalSet.on(GameState.profile, car_id)
	player.stats_override = Quests.loaner_stats(Config.car(car_id)) if ctx.get("loaner", false) or _duel and not GameState.profile.is_owned(car_id) else GameState.effective_car(car_id)
	if ctx.get("ranked", false):
		player.stats_override = Ruleset.spec_car(Config.car(car_id), Config.parts,
			Tyres.ranked_type(GameState.profile, car_id, track.route_road, not (_quest.get("params", {}).get("weekly", {}) as Dictionary).is_empty()))
	player.smoke_tint = Paint.smoke_for(GameState.profile, car_id, paint_cfg)
	player.kit = GameState.equipped_kit(car_id) if not Config.car(car_id).special else {}
	if not Config.car(car_id).special and GameState.profile.is_owned(car_id):
		player.wheel_look = Paint.wheels_of(GameState.profile, car_id)
	if GameState.profile.is_owned(car_id) and not bot_enabled and not ctx.get("ranked", false) and CarSetup.on_in(mode_id) and CarSetup.on_in(str(_quest.get("mode", ""))) and not ctx.get("daily", false):
		player.tune = CarSetup.of(GameState.profile, car_id)
	add_child(player)
	LoadPacer.at(0.88, "Rolling out the cars")
	if LoadPacer.due():
		await LoadPacer.frame()
	player.setup(track, car_id, true)
	track.gutters_on = str(_quest.get("id", "")) != "tutorial"   # ENV-18
	health_on = not _free and CarHealth.on_in(mode_id) and CarHealth.on_in(str(_quest.get("mode", ""))) and str(_quest.get("id", "")) != "tutorial" and not ctx.get("ranked", false) and not ctx.get("daily", false)
	if health_on:
		player.sim.health = CarHealth.new(CarHealth.health_of(GameState.profile, car_id) if _keeps_car() else float(CarHealth.config().max))
		player.sim.model.damage = player.sim.health.slow()

	var n := 0 if (_free or _scripted) else int(cfg.get("suspects", cfg.get("ai_count", 1)))
	var rival_ids := _rival_car_ids(n, car_id)
	var gaps := AIDriver.gap_targets(Config.ai, n, _seed)
	for i in n:
		if LoadPacer.due():
			await LoadPacer.frame()
		var c := CarController.new()
		c.car_id = rival_ids[i]
		c.body_color = Color(0.85, 0.1, 0.1) if _pursuit else null
		c.driver_name = _driver_name(i)
		if Cutscenes.look(c.driver_name).has("color"):   # GDM-28: a King or Jace drives the car his film shows
			c.body_color = Color.html(str(Cutscenes.look(c.driver_name).color))
			c.kit = Cutscenes.look_kit(c.driver_name, c.car_id)
		add_child(c)
		var story_touge := mode_id == "touge" and ctx.has("event_id")
		c.stats_override = Campaign.loaner(Campaign.event(str(ctx.event_id))) if story_touge else _rival_stats(rival_ids[i])
		if mode_id == "tandem":   # the lead car is the player's equal, in its driver's own colour
			c.stats_override = player.stats_override.duplicate()
			c.body_color = Color.html(str(TandemRules.lead_of(str(cfg.track), cfg).paint))
		if mode_id != "tandem":   # a rival comes on the tyres for this road
			c.stats_override.tyre_type = Tyres.rival_type(track.route_road)
		var grudge := _grudge_of(i)
		if not grudge.is_empty():   # they come back faster, and from the second step in their own paint
			c.stats_override = Rivals.faster(c.stats_override, int(grudge.pr), float(Config.parts.pr_per_point))
			if grudge.get("paint", false):
				c.body_color = Color.html(str(_cast[i].paint))
		c.decals = RivalDecals.set_for(c.driver_name, c.car_id, c.body_color if c.body_color is Color else RivalDecals.stock_paint(c.car_id))
		c.setup(track, rival_ids[i], false)
		var ai := AIDriver.new()
		ai.configure(Config.ai, _tier, int(Config.ai.get("seed", 1)) + i * 7919, c.model.top_speed)
		if _duel:   # the boss: faster than a tier rival and never makes a mistake
			ai.speed_scale += float(_quest.params.get("boss_speed_bonus", 0.1))
			ai.gutter_share = float(GutterFinder.config().ai_share.king)
			ai.mistake_per_s = 0.0
			c.body_color = Color(0.9, 0.75, 0.15)
		if story_touge:
			ai.speed_scale = (ai.speed_scale + float(cfg.story_bonus)) * (1.0 - float(ctx.get("help", 0.0)))
			ai.mistake_per_s = 0.0
		elif ctx.get("king", false):
			ai.gutter_share = float(GutterFinder.config().ai_share.king)
			ai.speed_scale = (ai.speed_scale + float(ctx.bonus)) * (1.0 - float(ctx.get("help", 0.0)))
			ai.mistake_per_s = 0.0
			if float(ctx.get("help", 0.0)) > 0.0:
				Telemetry.event("king_help", {"event": str(ctx.event_id), "help": float(ctx.help)})
		elif ctx.has("bonus"):   # a rematch
			ai.speed_scale += float(ctx.bonus)
		if hunt:
			ai.flee = true
		else:
			ai.race_on(track.road_width)
			ai.set_personality(_seed, i)
			ai.gap_target = gaps[i]
			ai.rubber_enabled = not chase   # a hunted racer does not wait for the police
		ai.think_at(float(Config.ai.think.hz), i)
		c.ai = ai
		if health_on and _pursuit:
			var p: Dictionary = PoliceRules.config().pursuit
			c.health_max = float(p.health["hunt" if hunt else "race"])
			c.sim.health = CarHealth.new(c.health_max)
			c.sim.health.table = {"wall": float(p.crash), "traffic": float(p.crash)}
			c.sim.health.floor_at = float(p.floor)
		elif health_on:
			c.sim.health = CarHealth.new()
		rivals.append(c)

	if hunt and cfg.has("traffic") and _traffic_wanted():
		if LoadPacer.due():
			await LoadPacer.frame()
		road_traffic = RoadTraffic.new()
		add_child(road_traffic)
		await road_traffic.setup_streets(track, str(cfg.track), int(cfg.traffic.seed), int(cfg.traffic.count), traffic_ids(int(cfg.traffic.count)))
		extra_cars = road_traffic.cars
	if _pursuit and track.map_id != "":
		tools = PursuitTools.new()
		add_child(tools)

	await _bring_traffic()
	_bring_hazards()
	_bring_train()
	var chased := _police_heat(p_event)
	if not _free and not _scripted:
		_rec_cars = [player]
		_rec_cars.append_array(rivals)
		_rec_main = _rec_cars.size()
		if road_traffic != null:
			_rec_cars.append_array(road_traffic.cars)
		var rc: Dictionary = Config.feedback.get("replay", {})
		_rec = RaceRecording.new()
		_rec.setup(_rec_cars.size(), float(rc.get("hz", 20.0)), float(rc.get("minutes", 10.0)), float(rc.get("snap_m", 8.0)))
		if track.smacks != null:   # ENV-17: what gets knocked down goes into the footage
			track.smacks.knocked.connect(_on_knocked)
			track.smacks.restored.connect(_on_smacks_restored)

	if LoadPacer.due():
		await LoadPacer.frame()
	LoadPacer.at(0.97, "Ready")
	cam = CameraRig.new()
	add_child(cam)
	cam.target = player
	cam.view = str(Prefs.get_s("camera_view"))
	for a in OS.get_cmdline_user_args():   # dev: view=cockpit
		if a.begins_with("view="):
			cam.view = a.substr(5)
	cam.apply_config(Config.physics.get("camera", {}))
	juice.configure(Config.feedback.get("juice", {}))
	juice.sense = Config.feedback.get("speed_sense", {})
	juice.time_effects = not bool(ctx.get("ranked", false))
	cam.juice = juice
	CarController.set_beam_fade(true)
	_slip.configure(Config.physics.get("slipstream", {}))

	hud = RaceHud.new()
	add_child(hud)
	if health_on:
		hud.tyre_set = Tyres.on(GameState.profile, player.car_id) if _keeps_car() else Tyres.default_set()
		hud.tyre_road = track.route_road
	hud.set_pursuit(_pursuit)
	hud.bind(player, track, rivals, _pursuit)
	hud.use_input(controls)
	hud.pause_pressed.connect(toggle_pause)
	hud.apply_handedness(bool(Prefs.get_s("left_handed")))
	_apply_controls()
	hud.view_pressed.connect(next_view)
	hud.set_view(cam.view)
	hud.set_curve_arrow(_has_curve_arrow())
	Prefs.changed.connect(_on_pref_changed)

	overlay = DebugOverlay.new()
	add_child(overlay)
	overlay.car = player
	overlay.controls = controls
	overlay.visible = OS.get_cmdline_user_args().has("dev=1") or bool(Prefs.get_s("dev_overlay"))   # developer overlay is off by default
	overlay.reset_pressed.connect(func() -> void: request_retry.emit())
	overlay.menu_pressed.connect(func() -> void: request_menu.emit())
	overlay.tuning_changed.connect(apply_config)

	if bot_enabled:
		var bot := AIDriver.new()
		bot.configure(Config.ai, "S", 99, player.model.top_speed)
		bot.gutter_share = 1.0   # it drives them all, to show nothing gets stuck in one
		bot.rubber_enabled = false
		bot.mistake_per_s = 0.0
		if _pursuit:   # it has to catch somebody
			bot.race_on(track.road_width)
			bot.speed_scale += 0.12
			bot.free_boost = true
			bot.flee = true
			bot.boost_cooldown_s = 8.0
			bot.boost_trigger_m = 1000.0
		player.ai = bot
	for c in rivals:
		c.sim.auto_respawn = true
	for c in rivals:   # PERF-04: the racing lines are the longest single step of a load, so they are solved a piece at a time
		if c.ai.racer:
			await track.routes[0].prepare_line(c.ai._line_limit, c.ai.line_sweeps)
	_place_all()
	if tools != null:
		tools.setup(self, _seed)
		tools.said.connect(func(text: String, tone: String) -> void:
			hud.alert(text, tone, 2.2)
			if tone == "gold":
				_impact_fx("bump", false)
			if bot_enabled:
				print("POLICE %.1f %s" % [race_time, text]))
	if chased > 0:
		await _call_police(chased)
	if mode_id == "touge":
		_touge = TougeRules.new()
		_touge.setup(self, cfg)
	if mode_id == "tandem":
		_tandem = TandemRules.new()
		_tandem.setup(self, cfg)
	if bot_enabled:
		player.ai.set_route(track.routes[0], player.model.pos)
	if _scripted:
		_rule = QuestRules.create(str(_quest.mode))
		_rule.setup(self, _quest)
		if _rule is TutorialRule:
			hud.skip_pressed.connect(_ask_skip)
	_setup_feedback()
	_apply_time()
	if not (_free or _scripted or _pursuit):
		_update_hud()   # the bar is filled in before the countdown
	_setup_weather()
	if not hold:
		begin()
	print("DRIFTLINE %s: track %s %.0f m, %d cars" % [mode_id, track.track_id, track.main.length, rivals.size() + 1])


# --- GDM-31 police and GDM-33 traffic in races ---------------------------------------------------------------------------

## The highest heat of this race, 0 = no police: the story's own choice, or the roll kept for the route.
func _police_heat(event: Dictionary) -> int:
	for a in OS.get_cmdline_user_args():   # dev: police=3
		if a.begins_with("police="):
			return int(a.substr(7)) if mode_id in ["circuit", "sprint"] else 0
	if not mode_id in ["circuit", "sprint"] or _duel or rivals.is_empty():
		return 0
	if not ctx.is_empty():
		return int(ctx.get("police", 0))
	if event.is_empty() or bot_enabled:
		return 0
	var had := GameState.profile.police.has(str(event.track))
	var yes := PoliceRules.for_route(GameState.profile, str(event.track), _night_race, RandomNumberGenerator.new())
	if not had:
		GameState.save()
	return 3 if yes else 0


func _call_police(most: int) -> void:
	var best: CarStats = Config.car(rivals[0].car_id)
	for r in rivals:   # as quick as the best rival
		if Config.car(r.car_id).total_rating() > best.total_rating():
			best = Config.car(r.car_id)
	police = PoliceChase.new()
	add_child(police)
	await police.setup(self, _tier, best, most, _seed)
	for c in police.cars:
		_give_grip(c)
	_rec_cars.append_array(police.cars)
	if _rec != null:
		_rec.setup(_rec_cars.size(), _rec.hz, float(Config.feedback.get("replay", {}).get("minutes", 10.0)), _rec.snap_m)
	hud.set_police(police.cars)
	police.heat_changed.connect(func(h: int) -> void:
		hud.set_heat(h)
		hud.alert(["", "Patrol car behind you", "Heat 2: spikes and chopper", "Heat 3: roadblocks"][h], "blue", 2.6)
		Haptics.pulse("boost"))
	police.cut.connect(func(i: int, what: String) -> void:
		if i == 0 and what == "flat":
			hud.alert("Flat tyres: slow for %d s" % int(PoliceRules.config().spikes.flat_s), "red", 2.0)
			_impact_fx("hit", false)
		elif i > 0 and what != "wall" and _car(i).driver_name != "":
			hud.alert("%s hit the %s" % [_car(i).driver_name, "spikes" if what == "flat" else "roadblock"], "gold", 2.0))
	if bot_enabled:
		police.heat_changed.connect(func(h: int) -> void: print("POLICE %.1f heat %d" % [race_time, h]))
		police.cut.connect(func(i: int, what: String) -> void: print("POLICE %.1f racer %d %s %s" % [race_time, i, police.hazard.kind, what]))
	if _field.count > 0:
		_size_field()


func _traffic_wanted() -> bool:
	for a in OS.get_cmdline_user_args():   # dev: traffic=0
		if a == "traffic=0":
			return false
	return not _scripted


func _bring_traffic() -> void:
	var on: bool = (mode_id == "sprint" or chase and not track.closed) and RoadTraffic.config().sprint.maps.has(track.map_id) and _traffic_wanted() \
			and not bool(ctx.get("ranked", false)) and not ctx.get("king", false) and not _duel
	if not on:
		return
	road_traffic = RoadTraffic.new()
	add_child(road_traffic)
	await road_traffic.setup_road(track, traffic_ids(3), _seed)
	extra_cars = road_traffic.cars


func _bring_hazards() -> void:
	var set_data := MapSet.of(track.map_id)
	if set_data.get("traffic", {}).get("forklift_crossings", []).is_empty() and set_data.get("crane_loads", []).is_empty() or not _traffic_wanted() \
			or bool(ctx.get("ranked", false)) or ctx.get("king", false) or _duel \
			or str(_quest.get("mode", "")) == "time_trial" or str(_quest.get("id", "")) == "tutorial":
		return
	hazards = SetHazards.new()
	add_child(hazards)
	hazards.setup(track)
	for c in _all_cars():
		_hazard_sims.append(c.sim)
	hazards.tick(0.0, [])


func _bring_train() -> void:
	jump = JumpRecord.make(track, float(GameState.profile.jumps.get(_tier, 0.0)))
	if not SetTrain.on(track.map_id):
		return
	train = SetTrain.new()
	add_child(train)
	train.setup(track, track.track_id.get_slice(":", 1))


func _tick_train() -> void:
	var left := INF if track.closed else track.main.length - track.main.s_of(player.sim.main_idx)
	var sims: Array = []
	for c in _all_cars():
		sims.append(c.sim)
	train.tick(race_time, left, player.model.speed(), sims)


## Moves the traffic, after telling it what else is on the road, and hits whoever runs into it.
func _tick_traffic(dt: float) -> void:
	var flow := road_traffic.flow
	flow.clear_others()
	flow.player_pos = player.model.pos
	flow.player_vel = player.model.vel
	for i in rivals.size() + 1:
		var c := _car(i)
		flow.add_other(c.model.pos, c.model.vel, 0.9, 2.1)
	if _pursuit:
		flow.add_siren(player.model.pos)   # the player is the police here
	if police != null:
		for i in police.cars.size():
			if police.active(i):
				flow.add_other(police.cars[i].model.pos, police.cars[i].model.vel, 0.9, 2.1)
				flow.add_siren(police.cars[i].model.pos)
	var block: RoadHazard = police.hazard if police != null else (tools.hazard if tools != null else null)
	if hazards != null:
		for l: Dictionary in hazards.loads:   # traffic stops behind a hanging load
			if l.over:
				flow.add_other(l.pos, Vector2.ZERO, 1.25, 3.0)
	if block != null and block.visible and block.kind == RoadHazard.BLOCK:
		flow.add_other(block.path.pos_at_s(block.s), Vector2.ZERO, track.road_width * 0.5, 0.8)
	var back := INF
	var at := 0.0
	if not _pursuit:
		for i in progress.size():
			if finish_time[i] == INF:
				back = minf(back, progress[i].unwrapped)
		at = progress[0].unwrapped
		back = maxf(back, at - 250.0)
	elif chase:
		at = track.main.s_of(player.sim.main_idx)
		back = at
	road_traffic.tick(dt, back, at)
	for i in rivals.size() + 1:
		if road_traffic.touch(_car(i).sim) and i == 0:
			_impact_fx("bump", false)
			player.sim.consume_wall_event()


## What the rivals see: the racers, then the traffic, then the police.
func _size_field() -> void:
	var n := rivals.size() + 1
	_field.setup(n + (road_traffic.cars.size() if road_traffic != null else 0) + (police.cars.size() if police != null else 0), track.main.length, track.closed)
	if police != null:
		for i in police.cars.size():
			police.cars[i].ai.field = _field
			police.cars[i].ai.me = _field.count - police.cars.size() + i


func _tick_guests(dt: float) -> void:
	lit_up = false
	var k := rivals.size() + 1
	if road_traffic != null:
		_tick_traffic(dt)
		for c in road_traffic.flow.cars:   # one coming the other way has a speed below 0
			_field.s[k] = c.s if c.live else NAN
			_field.lat[k] = c.lat * c.dir
			_field.speed[k] = c.speed * c.dir
			k += 1
	if police != null:
		for i in police.cars.size():
			var c := police.cars[i]
			if police.active(i):
				_field.set_car(k + i, track.main, c.model.pos, c.sim.main_idx, c.model.speed())
			else:
				_field.s[k + i] = NAN
		police.tick(dt)
		_warn(police.hazard, track.main.s_of(player.sim.main_idx), track.main)


## GDM-31: the message about what stands ahead, with the side to take, and its place on the map.
func _warn(h: RoadHazard, s: float, path: PathSamples) -> void:
	hud.set_hazard(h)
	if h == null:
		return
	if h.broken and _rec != null:
		for m in _rec.marks:
			if m.get("node") == h and m.broken == INF:
				m.broken = race_time
	var g := h.s - s
	if path.closed:
		g = wrapf(g, -path.length * 0.5, path.length * 0.5)
	var c: Dictionary = PoliceRules.config().block if h.kind == RoadHazard.BLOCK else PoliceRules.config().spikes
	if g > 3.0 and g <= float(c.warn_m):
		hud.alert("%s %d m, keep %s" % ["Roadblock" if h.kind == RoadHazard.BLOCK else "Spikes", maxi(roundi(g / 10.0) * 10, 10), "right" if h.side > 0 else "left"], "red", 0.3)


func _on_knocked(id: int, vel: Vector2) -> void:
	if _rec != null:
		_rec.add_knock(race_time, id, vel)


func _on_smacks_restored() -> void:
	if _rec != null:
		_rec.add_knock(race_time, -1, Vector2.ZERO)


## Remembers a roadblock or strip for the replay.
func mark(h: RoadHazard) -> void:
	if bot_enabled:
		print("POLICE %.1f %s at %d, free side %d" % [race_time, h.kind, int(h.s), h.side])
	if _rec != null:
		_rec.marks.append({"kind": h.kind, "s": h.s, "side": h.side, "path": h.path, "from": race_time, "to": INF, "broken": INF, "node": h})


func mark_gone(h: RoadHazard) -> void:
	if _rec != null:
		for m in _rec.marks:
			if m.get("node") == h:
				m.to = race_time
				m.erase("node")


## GDM-25: only an event picked in Choose event has weather. It waits in the profile, so a restart meets the same one.
func _pick_weather(event: Dictionary) -> String:
	for a in OS.get_cmdline_user_args():   # dev: weather=rain
		if a.begins_with("weather="):
			return a.substr(8)
	if str(ctx.get("weather", "")) != "":   # the daily challenge's wet day
		return str(ctx.weather)
	if not ctx.is_empty():   # story events and time trials are always clear
		return "clear"
	if event.is_empty() or not (mode_id == "circuit" or mode_id == "sprint") or bot_enabled:
		return "clear"
	var rng := RandomNumberGenerator.new()
	var had := GameState.profile.weather.has(str(event.track))
	var id := Weather.for_route(GameState.profile, str(event.track), _wx, rng)
	if not had:
		GameState.save()
	return Season.weather_kind(id, season, str(event.track).get_slice(":", 0))


## ENV-16: what the event was given when it was first seen. Bots, quests, time trials and Highway Runs have no season.
func _pick_season(event: Dictionary) -> String:
	for a in OS.get_cmdline_user_args():   # dev: season=winter
		if a.begins_with("season="):
			return a.substr(7)
	if bot_enabled or not _quest.is_empty() or bool(ctx.get("ranked", false)) or not mode_id in ["circuit", "sprint", "pursuit", "touge", "testdrive"]:
		return ""
	if _free:
		return Season.at_day(GameState.profile.season_day)
	var key := season_key(event)
	var had := GameState.profile.held_season.has(key)
	var id := Season.for_event(GameState.profile, key)
	if not had:
		GameState.save()
	return id


func season_key(event: Dictionary) -> String:
	return str(ctx.get("event_id", event.get("track", cfg.get("track", ""))))


## The countdown (or the free drive) starts.
func begin() -> void:
	_running = true
	_begin_countdown()


# --- GDM-28 films before the race -----------------------------------------------------------------------------

## The film that belongs to this race when the story has none: "" for quests, trials and test drives.
func intro_film() -> String:
	if _free or _scripted or _duel or rivals.is_empty() or bool(ctx.get("ranked", false)):
		return ""
	return Cutscenes.intro(mode_id, lamps_lit)


## What a film needs of this race: its track, light, cars, and the words of the event card.
func film_ctx() -> Dictionary:
	var who := {"you": player}
	for i in rivals.size():
		who["r%d" % (i + 1)] = rivals[i]
	var n := rivals.size()
	var words := {"route": track.display_name.to_upper(), "tier": "TIER " + _tier, "laps": "", "rivals": "%d RIVAL%s" % [n, "" if n == 1 else "S"],
		"suspects": "%d SUSPECT%s" % [n, "" if n == 1 else "S"], "time": "%d:%02d" % [int(time_left) / 60, int(time_left) % 60],
		"weather": "" if weather == "clear" else str(Weather.kind(_wx, weather).get("name", weather)).to_upper(),
		"kicker": {"circuit": "CIRCUIT", "sprint": "SPRINT", "pursuit": "POLICE PURSUIT"}.get(mode_id, "")}
	if track.closed and mode_id == "circuit":
		words.laps = "%d LAP%s" % [_laps, "" if _laps == 1 else "S"]
	elif mode_id == "sprint":
		words.laps = "A TO B"
	if ctx.get("kind", "") == "campaign":
		words.kicker = "%s %s" % [ctx.event_id, str(ctx.title).to_upper()]
	if mode_id == "pursuit":
		words.route = str(MapPack.definition(track.map_id).name).get_slice(" (", 0).to_upper()
	return {"track": track, "env": _world_env.environment, "sun": _sun, "look": _sample, "spec": str(cfg.get("track", "")), "cars": who, "words": words}


## The race steps back while a film uses its world, and takes its place again afterwards.
func film_mode(on: bool) -> void:
	hud.visible = not on
	for c: CarController in _all_cars():
		c.visible = not on   # the film shows the ones it needs
	if road_traffic != null:
		for c in road_traffic.cars:
			c.visible = false
		if not on:
			road_traffic.show_cars(true)
	if on:
		overlay.visible = false
		return
	overlay.visible = OS.get_cmdline_user_args().has("dev=1") or bool(Prefs.get_s("dev_overlay"))
	for c in _all_cars():
		c.set_lights(lamps_lit)
	_place_all()
	if bot_enabled:
		player.ai.set_route(track.routes[0], player.model.pos)
	var sun := EnvPreset.sun_angles(_day, _time_cfg, clock.hour)
	_sun.rotation_degrees = Vector3(sun.x, sun.y, 0.0)
	if _touge != null:
		_touge.place()
	if _tandem != null:
		_tandem.place()
	_apply_time()
	cam.apply_config(Config.physics.get("camera", {}))   # snaps behind the car
	cam.make_current()
	AudioManager.engine_start(player.car_id, self)


## Builds the track, or takes over the one of the race before when nothing it was built from has changed.
func _load_track() -> void:
	var spec := str(cfg.get("track", ""))
	var key := "%s|%s|%s|%s" % [spec, Prefs.get_s("quality"), UiTheme.colorblind, season]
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
		track.season = season
		await track.load_from(Config.track_data(spec))
		track.set_meta("key", key)
	if track.smacks != null:
		track.smacks.reset()   # everything back in its place for this race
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
	_sample = _look()
	var p := EnvPreset.for_quality(_sample, Config.physics.get("perf", {}))
	WorldEnv.apply(p, _world_env.environment, _sun)
	_haze.apply(bool(p.get("haze", false)), bool(Config.physics.get("perf", {}).get("haze", false)))


## The map's look at this hour under this weather, with the view closed in while the headlights are off.
func _look() -> Dictionary:
	return Weather.over(Season.over(EnvPreset.blend(_day, _time_cfg, clock.hour), _season.look), _wx, weather, smoothstep(0.0, 1.0, _dark), _fog_thin())


## Morning fog lies in the valley: 0 down there, 1 up by the teahouse.
func _fog_thin() -> float:
	var below: Array = Weather.kind(_wx, weather).get("thin_below_m", [])
	if below.is_empty() or player == null:
		return 0.0
	if is_nan(_fog_top):
		for l: Dictionary in MapSet.of(track.map_id).get("landmarks", []):
			if str(l.kind) == "tea_house":
				_fog_top = track.height_at(Vector2(float(l.at[0]), float(l.at[1])))
		if is_nan(_fog_top):
			return 0.0
	return smoothstep(_fog_top - float(below[0]), _fog_top - float(below[1]), track.height_at(player.model.pos))


## ENV-13: the view follows the headlights smoothly; the rest of the world waits for _apply_time().
func _tick_dark(dt: float) -> void:
	var want := 1.0 if lamps_lit and not lights_on else 0.0
	if _dark == want:
		return
	_dark = move_toward(_dark, want, dt / maxf(float(Config.feedback.get("lights", {}).get("fade_s", 0.45)), 0.01))
	_sample = _look()
	WorldEnv.update(EnvPreset.for_quality(_sample, Config.physics.get("perf", {})), _world_env.environment, _sun)


## ENV-10: sky, fog, light, water, windows, lamps, road sheen, flares and headlights for the clock's hour. Twice a second.
func _apply_time() -> void:
	_sample = _look()
	var p := EnvPreset.for_quality(_sample, Config.physics.get("perf", {}))
	WorldEnv.update(p, _world_env.environment, _sun)
	_haze.apply(bool(p.get("haze", false)), bool(Config.physics.get("perf", {}).get("haze", false)))
	track.apply_time(_sample)
	lamps_lit = WorldClock.lamps_lit(_time_cfg, _sample) or bool(Weather.kind(_wx, weather).get("lamps", false))
	_apply_car_lights()
	hud.set_time(WorldClock.text(clock.hour))


func _apply_car_lights() -> void:
	for c: CarController in [player] + _others():
		c.set_lights(lamps_lit)


## The clock runs only while racing. The sun moves every frame; everything else twice a second.
func _tick_clock(dt: float) -> void:
	var hour := clock.hour
	clock.advance(dt)
	if clock.persists and not bot_enabled:
		GameState.profile.season_day += fposmod(clock.hour - hour, 24.0) / 24.0   # ENV-16
		GameState.profile.clock_hour = clock.hour
		_clock_moved = true
	var sun := EnvPreset.sun_angles(_day, _time_cfg, clock.hour)
	_sun.rotation_degrees = Vector3(sun.x, sun.y, 0.0)
	_refresh += dt
	if _refresh >= float(_time_cfg.refresh_s):
		_refresh = 0.0
		_apply_time()


## GDM-25: grip for every car, and the rain. ENV-13 / ENV-14: road light on the nearest rivals (High) and brake streaks.
func _setup_weather() -> void:
	for c: CarController in [player] + rivals:
		_give_grip(c)
	var look_more := float(Weather.kind(_wx, weather).get("ai_brake_look", 1.0))
	for c: CarController in rivals:   # in thick fog they brake a little earlier
		c.ai.brake_look_s *= look_more
	if bool(Weather.kind(_wx, weather).get("marks", false)):
		var marks := RidgeBuilder.fog_marks(track)
		if marks != null:
			add_child(marks)
	var quality := str(Prefs.get_s("quality"))
	if float(Weather.kind(_wx, weather).wet) > 0.0:
		_rain = Rain.new()
		_rain.setup(int(_wx.streaks.get(quality, 600)))
		add_child(_rain)
		_cam_at = cam.global_position
	var set_leaves: bool = not MapSet.of(track.map_id).get("leaf_piles", []).is_empty()
	if set_leaves or not (_free or _scripted or _pursuit):
		var more := 1.0 if set_leaves else float(_season.road.get("piles", 0.0))
		if more > 0.0:
			_leaves = LeafPiles.new()
			add_child(_leaves)
			_leaves.setup(track, JsonData.load_file("res://data/hazards.json"), quality, more, bool(Weather.kind(_wx, weather).get("wet_leaves", false)))
		if not (_season.road.get("patches", []) as Array).is_empty():
			_patches = RoadSeason.new()
			add_child(_patches)
			_patches.setup(track, _season.road, quality)
	var falling := "snowfall" if weather in ["snow", "blizzard"] else str(_season.look.get("fall", ""))
	if falling != "":
		_fall = SeasonFall.new()
		_fall.setup(falling, quality)
		add_child(_fall)
		_cam_at = cam.global_position
	cam.snow = weather in ["snow", "blizzard"]
	cam.wet = 1.0 if cam.snow or float(Weather.kind(_wx, weather).wet) > 0.0 else 0.0
	if cam.cockpit != null:
		cam.cockpit.set_weather(cam.wet, cam.snow)
	streaks = LightStreaks.new()
	add_child(streaks)
	streaks.configure(Config.feedback.get("streaks", {}), quality)
	var perf: Dictionary = Config.physics.get("perf", {})
	ViewRanges.apply(track, float(perf.get("scenery_m", 500.0)))   # roads, barriers and the rest the map builder never saw
	for i in mini(int(perf.get("rival_lamps", 0)), rivals.size()):
		rivals[i].set_road_light(true)
		_lit_rivals.append(rivals[i])
	if DisplayServer.get_name() != "headless":
		_step = StepDown.new(Prefs.cfg().step_down, float(perf.get("render_scale", 1.0)), int(Prefs.get_s("fps_cap")))
		overlay.step = _step


## Effects drawn once while the loading screen still covers the race, so none of them stutters the first time.
func warm_up(on: bool) -> void:
	var cars := _all_cars()
	if police != null:
		cars.append_array(police.cars)
	for c in cars:
		c.warm_up(on)


## GDM-34: the camera button and the C key.
func next_view() -> void:
	if state == State.FINISHED or _replay != null:
		return
	var i := CameraRig.VIEWS.find(cam.view)
	Prefs.set_s("camera_view", CameraRig.VIEWS[(i + 1) % CameraRig.VIEWS.size()])
	hud.banner(str(CameraRig.NAMES[cam.view]).to_upper(), 0.9)


func _unhandled_key_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k != null and k.pressed and not k.echo and k.keycode == KEY_C and _running:
		next_view()


## GDM-34: cars the low cameras cannot show: beside the player or just behind, within 12 m.
func _tick_around() -> void:
	var side := [-1.0, -1.0]
	if cam.rides() and state == State.RACING:
		var fwd := Vector2(sin(player.model.heading), -cos(player.model.heading))
		for c: CarController in _others():
			var rel := c.model.pos - player.model.pos
			var d := rel.length()
			if not c.visible or d > 12.0 or rel.dot(fwd) > 3.5:
				continue
			var k := 0 if rel.dot(Vector2(-fwd.y, fwd.x)) < 0.0 else 1
			if side[k] < 0.0 or d < side[k]:
				side[k] = d
	hud.set_around(side[0], side[1], _police_behind())


func _others() -> Array:
	return rivals + extra_cars + (police.cars if police != null else [])


func _police_behind() -> float:
	return police.behind() if police != null and state == State.RACING else -1.0


func _give_grip(c: CarController) -> void:
	c.sim.weather_cfg = _wx
	c.sim.weather = weather
	c.sim.season_road = _season.road if season != "" else {}


func _process(dt: float) -> void:
	_tick_step()
	if _fall != null and not _picture and dt > 0.0:
		var eye := get_viewport().get_camera_3d()
		if eye != null:
			_fall.follow(eye.global_position, ((eye.global_position - _cam_at) / dt).limit_length(40.0))
			_cam_at = eye.global_position
	if _rain != null and not _picture and dt > 0.0:
		var active := get_viewport().get_camera_3d()
		var at := active.global_position if active != null else _cam_at
		_rain.tick(((at - _cam_at) / dt).limit_length(60.0), dt)
		_cam_at = at


func _car(i: int) -> CarController:
	return player if i == 0 else rivals[i - 1]


func _place_all() -> void:
	if _pursuit:
		_place_pursuit()
		return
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
	_size_field()
	_field.lose_s = float(Config.ai.get("night", {}).get("lose_s", 1.5))
	for i in rivals.size():
		rivals[i].ai.field = _field
		rivals[i].ai.me = i + 1
	progress.clear()
	finish_time.clear()
	for i in _slot_s.size():
		var rp := RaceProgress.new()
		rp.configure(main.length, track.closed, track.checkpoints_s, _laps, RaceProgress.gate_for(Config.modes, track.track_id))
		rp.reset(fposmod(_slot_s[i], main.length) if track.closed else _slot_s[i])
		progress.append(rp)
		finish_time.append(INF)


## Pursuit: a hunt starts on a random road with the suspect about 120 m from the police; a race pursuit starts the
## police 60 m behind the last racer.
func _place_pursuit() -> void:
	var p: Dictionary = PoliceRules.config().pursuit
	suspect_routes.clear()
	_chase_progress.clear()
	gone.clear()
	gone.resize(rivals.size())
	gone.fill(false)
	away = 0.0
	last_seen = Vector2.INF
	progress.clear()
	finish_time.clear()
	time_left = float(cfg.get("time_limit_s", 150.0))
	if hunt:
		var hunt_seed := int(Config.ai.get("seed", 1)) if bot_enabled else randi()
		player.sim.free_roam = true
		for i in rivals.size():
			var way := SuspectRoute.new()
			way.setup(track.map_def, hunt_seed + i)
			var at := way.start_spots(float(p.start_m), float(p.start_spread_m))
			if i == 0:
				player.place(at.police)
			rivals[i].place(at.suspect)
			rivals[i].ai.set_route(way.begin(int(at.suspect.road), int(at.suspect.dir), at.police.pos), at.suspect.pos)
			suspect_routes.append(way)
		return
	var main := track.main
	player.place(track.grid_pose(track.player_slot))
	var mine := float(track.grid_slots[track.player_slot][0])
	for k in rivals.size():
		# two by two, the last pair race_back_m ahead of the police
		var at := mine + float(p.race_back_m) + 10.0 * ((rivals.size() - 1 - k) / 2)
		var lat := -3.5 if k % 2 == 0 else 3.5
		var h := main.heading_at_s(at)
		var pos := main.pos_at_s(at) + Vector2(cos(h), sin(h)) * lat
		rivals[k].place({"pos": pos, "heading": h})
		rivals[k].ai.set_route(track.routes[0], pos)
		var rp := RaceProgress.new()
		rp.configure(main.length, track.closed, track.checkpoints_s, _laps, RaceProgress.gate_for(Config.modes, track.track_id))
		rp.reset(fposmod(at, main.length) if track.closed else at)
		rp.armed = true   # it starts past the line
		_chase_progress.append(rp)
	_size_field()
	for i in rivals.size():
		rivals[i].ai.field = _field
		rivals[i].ai.me = i + 1


func suspect_down(i: int) -> bool:
	return rivals[i].sim.health != null and rivals[i].sim.health.out()


## Down, or already over the finish line.
func suspect_out(i: int) -> bool:
	return suspect_down(i) or gone[i]


func _down_count() -> int:
	var n := 0
	for i in rivals.size():
		n += int(suspect_down(i))
	return n


## A suspect's way changed: put it back on it where it drives.
func follow_suspect_route(i: int) -> void:
	var ai := rivals[i].ai
	var r := suspect_routes[i].path
	ai.set_route(r, rivals[i].model.pos)
	ai.gutter_ready = false   # its lines are worked out on a later tick, not on the one that built the road
	ai.idx = r.nearest_index(rivals[i].model.pos, mini(int((SuspectRoute.KEEP_BACK_M + 8.0) / r.ds), r.count - 1), 40)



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
			controls.consume_boost()
			controls.consume_lights()
			countdown -= dt
			var n := ceili(countdown)
			if n != _last_count and n > 0:
				_last_count = n
				hud.show_big(str(n))
			if countdown <= 0.0:
				if controls:
					controls.set_centre()   # tilt: the way the phone is held now is straight ahead
				state = State.RACING
				player.frozen = false
				for c in rivals:
					c.frozen = false
				hud.banner("GO!", 0.8)
				_record(true)
				_radio("start")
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
	_tick_dark(dt)
	_tick_tips(dt)
	if bot_enabled:
		player.tick_ai(0.0, dt)
	else:
		input_steer = controls.poll(dt)   # already in the 127 steps a recording holds (SYS-08)
		input_handbrake = controls.handbrake
		input_boost = controls.consume_boost()
		input_brake = controls.brake
		player.tick_player(input_steer, input_handbrake, input_boost, dt, input_brake)
	if player.sim.surface_name == "dirt":
		_dirt_points += player.sim.last_points
	_feedback(dt)
	if player.sim.is_out() and state == State.RACING:
		_out_t += dt
		if _out_t >= float(CarHealth.config().out_results_after_s):
			_wrecked()
			return
	if train != null:
		_tick_train()
	if jump != null:
		var record := jump.tick(player.sim, dt)
		if record > 0.0 and not bot_enabled:
			GameState.profile.jumps[_tier] = record
			GameState.save()
			hud.popup("JUMP", "NEW RECORD %s" % JumpRecord.text(record))
	if _free:
		return
	if _scripted:
		_rule.tick(dt)
		_hud_acc += dt
		if _hud_acc >= 0.1:
			_hud_acc = 0.0
			_rule.update_hud(hud)
			_radio_at(_rule.time / maxf(float(_rule.params.get("time_limit_s", 120.0)), 1.0))
		if _rule.finished and state == State.RACING:
			_finish_quest(_rule.success, _rule.medal, _rule.lines, _rule.bonus_dd)
		return
	if _pursuit:
		_tick_pursuit(dt)
	elif _touge != null:
		_tick_field(dt)
		_touge.tick(dt)
		_tick_sight()
	elif _tandem != null:
		_tick_field(dt)
		progress[0].update(track.main.s_of(player.sim.main_idx), player.sim.main_lat)
		progress[1].update(track.main.s_of(rivals[0].sim.main_idx), rivals[0].sim.main_lat)
		_tandem.tick(dt)
	else:
		_tick_race(dt)
	_car_collisions()
	if hazards != null:
		hazards.tick(race_time, _hazard_sims)
	if _leaves != null and _leaves.tick(_all_cars(), dt):
		hud.popup("LEAVES", "LOW GRIP")
		Haptics.pulse("drift_start")
	if _patches != null:
		var word := _patches.tick(_all_cars(), dt)
		if word != "":
			hud.popup("LEAVES", "%s, LOW GRIP" % word)
			Haptics.pulse("drift_start")
	if state == State.RACING:
		_record()
		_best.tick(race_time, player.sim.last_points, player.model.speed())
	_hud_acc += dt
	if _hud_acc >= 0.1 and state == State.RACING:
		_hud_acc = 0.0
		_update_hud()


## The player's car is at no health: the race is over and lost.
func _wrecked() -> void:
	if _scripted:
		_finish_quest(false, "", ["Your car is wrecked."], 0)
	elif _pursuit:
		_finish_pursuit(false)
	elif _touge != null:
		_finish_touge({"won": false, "why": "wrecked"})
	elif _tandem != null:
		tandem_over()
	else:
		_finish_race()


## A car the player owns keeps its damage and tyre wear; a loaner and a bot run do not.
func _keeps_car() -> bool:
	return not bot_enabled and GameState.profile.is_owned(player.car_id) and not ctx.get("loaner", false)


## Puts the race's damage (and, after a finished race, the tyre wear) into the save once. Returns the result lines.
func _keep_car(finished: bool) -> Array[String]:
	var out: Array[String] = []
	if not health_on or _car_kept or player == null or player.sim.health == null or not _keeps_car():
		return out
	_car_kept = true
	var p := GameState.profile
	var hp := player.sim.health.health
	if finished:
		Tyres.wear_race(p, player.car_id, player.sim.slide_m, track.route_road)
	CarHealth.store(p, player.car_id, hp)
	GameState.save()
	var left := CarHealth.health_of(p, player.car_id)
	if left < float(CarHealth.config().max):
		out.append("CAR HEALTH %d: repair %s in the garage%s" % [roundi(left), GameDialog.money("dd", CarHealth.repair_price(p, Config.car(player.car_id))),
			", patched up to %d for free" % roundi(left) if hp < left else ""])
	var worn := float(Tyres.on(p, player.car_id).get("wear", 0.0))
	if finished and worn >= float(Tyres.config().wear.warn):
		out.append("TYRES nearly gone: %d%% worn" % roundi(worn * 100.0))
	return out


## GDM-15: the headlight button (touch or L), only while the lamps are lit. Lights are on at the start and again after
## every day.
func _tick_headlights() -> void:
	var pressed := controls.consume_lights()
	var usable := _can_blind and lamps_lit
	if not usable:
		lights_on = true
	elif pressed:
		lights_on = not lights_on
	if player.is_dark() == lights_on:
		player.set_dark(not lights_on)
	hud.set_headlights(usable, lights_on)


## ONB-01: one line on a mechanic the first time it matters. Never over another warning, in the tutorial, a ranked race
## or a bot run. Looked at twice a second.
func _tick_tips(dt: float) -> void:
	_tip_wait -= dt
	if _tip_wait > 0.0:
		return
	_tip_wait = 0.5
	if bot_enabled or ctx.get("ranked", false) or str(_quest.get("id", "")) == "tutorial" or hud.alert_busy():
		return
	var id := Tips.race_due(GameState.profile, {"t": race_time, "health": player.sim.health.health if health_on else 100.0,
		"gutter": player.sim.gutter.active >= 0, "blind": _can_blind and lamps_lit, "tyres": health_on})
	if id != "":
		hud.alert(Tips.take(GameState.profile, id), "blue", 4.0)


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
	for c: CarController in [player] + _others():
		c.update_tag(cam, player.model.pos, player.model.heading)   # the player has no tag
		c.face_lamps(cam.global_position)
		c.tick_lights(get_physics_process_delta_time())
	_tick_rival_card()
	_tick_around()


## GDM-27: a new nearest rival ahead shows its driver and type on the HUD for card_s, a Nervous one as long as it feels the
## pressure. After that, and for the others, only the name.
func _tick_rival_card() -> void:
	var best := -1
	var near := float(Rivals.config().tag_range_m)
	if state == State.RACING:
		for i in _cast.size():
			var rel := rivals[i].model.pos - player.model.pos
			if rel.length() < near and rivals[i].driver_name == _cast[i].name and rivals[i].tag_shown():
				near = rel.length()
				best = i
	if best != _card_i:
		_card_i = best
		_card_s = 0.0
	_card_s += get_physics_process_delta_time()
	if best >= 0 and _card_s > float(Rivals.config().card_s) and rivals[best].ai.pressure < 0.05:
		best = -1
	for i in _cast.size():
		rivals[i].tag_on_hud = i == best
	if best < 0:
		hud.set_rival({}, 0.0, Vector2.ZERO)
	else:
		hud.set_rival(_cast[best], rivals[best].ai.pressure if rivals[best].ai.feels_pressure else -1.0, cam.unproject_position(rivals[best].tag_point()))


## GDM-19, before the player's own step. Rivals are the only lead cars (suspects in Pursuit): traffic is not one, and
## Test Drive and scripted quests have no rivals.
func _tick_slipstream(dt: float) -> void:
	var sim := player.sim
	var hits := sim.wall_hits + sim.car_bumps + sim.respawns
	var towed := false
	var charging := not player.model.drifting   # sliding behind a car keeps the charge but adds none
	if hits != _slip_hits:
		_slip_hits = hits
		_slip.reset()
	else:
		for c in rivals:
			if _slip.in_tow(player.model.pos, player.model.vel, c.model.pos, c.model.vel):
				towed = true
				break
		if _slip.tick(towed, dt, charging):
			AudioManager.sfx("boost", 1.35)
			Haptics.pulse("drift_start")
	player.model.slip_top = _slip.top_bonus()
	player.model.slip_push = _slip.push()
	juice.sling = _slip.eased()
	juice.dark = smoothstep(0.0, 1.0, _dark)
	hud.set_slipstream(_slip.strength, juice.sling)
	hud.set_edges(juice.sling, juice.dark)


# --- Circuit / Sprint ---------------------------------------------------------

func _tick_field(dt: float) -> void:
	_field.lamps = lamps_lit
	_field.set_lights(0, lights_on or lit_up, dt)
	for i in rivals.size() + 1:
		var sim := _car(i).sim
		_field.set_car(i, track.main, sim.model.pos, sim.main_idx, sim.model.speed())


func _tick_race(dt: float) -> void:
	_tick_field(dt)
	_tick_guests(dt)
	for i in rivals.size():
		rivals[i].ai.race_frac = progress[i + 1].unwrapped / maxf(track.main.length * (_laps if track.closed else 1), 1.0)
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
	# the last stretch: the last lap, or on one long lap or run the last checkpoints
	var from_cp := rp.cps.size() if rp.cps.size() <= 8 else ceili(rp.cps.size() * 0.6)
	if ev in ["checkpoint", "lap"] and (rp.laps_done == _laps - 1 and ev == "lap" if track.closed and _laps > 1 else rp.next_cp == from_cp):
		_was_last = progress.size() > 1 and _place_of_player() == progress.size()
		_radio("final")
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


## Raced to the end: the next visit gets new weather, the season of that day and a new roll for the police.
func _event_done() -> void:
	if bot_enabled:
		return
	Season.used(GameState.profile, str(ctx.get("event_id", cfg.get("track", ""))))
	if ctx.is_empty():
		Weather.used(GameState.profile, track.track_id)   # GDM-25
		GameState.profile.police.erase(track.track_id)


func _place_of_player() -> int:
	if player.sim.is_out() and finish_time[0] == INF:
		return progress.size()
	var rank := 1
	var pf := finish_time[0] < INF
	for i in range(1, progress.size()):
		var jf := finish_time[i] < INF
		if not jf and _car(i).sim.is_out():
			continue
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
		_quest_place = place
		_finish_quest(place == 1, "", ["You finished %s." % _ord(place)], 0)
		return
	_event_done()
	var banked := player.sim.scorer.banked
	var lv0: int = 1 if bot_enabled else GameState.profile.level
	var xp0: int = 0 if bot_enabled else GameState.profile.xp
	var clean := ResultsCalc.is_clean(player.sim.wall_hits, player.sim.car_bumps - player.sim.police_bumps)   # UI-06 clean-race bonus
	var res := _award({"mode": mode_id, "track": track.track_id, "tier": _tier, "place": place, "points": banked, "night": _night_race, "clean": clean, "weather_bonus": Weather.bonus(_wx, weather, place)})
	var gap := -1.0
	if place == 1 and progress.size() > 1:
		gap = INF
		for i in range(1, progress.size()):
			gap = minf(gap, maxf(progress[0].unwrapped - progress[i].unwrapped, 0.0) / maxf(rivals[i - 1].model.speed(), 1.0) - penalty)
	var grudge_dd := _remember_race()   # before the result is recorded, which saves
	var rec := _record_result({"kind": "duel" if ctx.has("who") else "race", "place": place, "field": progress.size(), "time_s": finish_time[0] if finish_time[0] < INF else 0.0, "best_lap_s": best_lap if best_lap < INF else 0.0,
		"clean": clean, "last_at_final_lap": _was_last, "win_gap_s": gap})
	var lines: Array[String] = []
	lines.append("WRECKED: out of the race" if finish_time[0] == INF else "TIME  %s" % RaceHud.fmt_time(finish_time[0]))
	if penalty > 0.0:
		lines.append("(includes +%d s penalty)" % int(penalty))
	if best_lap < INF and _laps > 1:
		lines.append("BEST LAP  %s" % RaceHud.fmt_time(best_lap))
	lines.append("DRIFT SCORE  %d" % int(banked))
	if player.sim.respawns > 0:
		lines.append("RESPAWNS  %d" % player.sim.respawns)
	lines.append("")
	lines.append_array(_award_lines(res))
	var info: Array[String] = []
	if grudge_dd > 0:
		lines.append("GRUDGE SETTLED  +%d DD" % grudge_dd)
		info.append("Grudge settled: +%d DD" % grudge_dd)
	if penalty > 0.0:
		info.append("Includes a %d s penalty" % int(penalty))
	if best_lap < INF and _laps > 1:
		info.append("Best lap %s" % RaceHud.fmt_time(best_lap))
	if player.sim.respawns > 0:
		info.append("Respawns: %d" % player.sim.respawns)
	var data := _payout_data(res, info).merged({"title": "%s of %d" % [_ord(place), progress.size()], "place": place,
		"header": "%s, %s, Tier %s" % [track.display_name, _mode_name(), _tier],
		"stars": ResultsCalc.stars(place, _tier, Config.economy), "score": int(banked), "board": _board_rows(),
		"stats": [{"label": "Time", "value": finish_time[0], "kind": "time"}, {"label": "Score", "value": int(banked), "kind": "points"}, {"label": "Best speed", "value": player.sim.best_speed * 3.6, "kind": "speed"}],
		"clean": clean, "clean_dd": int(res.clean_dd), "level_before": lv0, "xp_before": xp0, "xp_after": int(res.xp) if bot_enabled else GameState.profile.xp})
	if Weather.bonus(_wx, weather) > 0.0:
		data["weather"] = {"name": str(Weather.kind(_wx, weather).name), "pct": Weather.bonus(_wx, weather), "dd": int(res.weather_dd), "earned": Weather.bonus(_wx, weather, place) > 0.0}
	_add_story(data, rec)
	_show_results("%s of %d" % [_ord(place), progress.size()], lines, data)


# --- GDM-30 touge duel, GDM-29 highway run ------------------------------------

## A run of the duel ended: the card and the next run, or the results.
func touge_run_over() -> void:
	state = State.FINISHED
	player.sim.scorer.break_chain()
	hud.set_sight(RaceHud.SIGHT_NONE, Vector2.ZERO)
	hud.set_rival({}, 0.0, Vector2.ZERO)
	hud.set_speed_lines(false)
	hud.set_slipstream(0.0)
	_slip.reset()
	juice.sling = 0.0
	hud.set_edges(0.0, juice.dark)
	AudioManager.engine_stop()
	var end := Touge.outcome(_touge.margins, cfg)
	if end.done:
		_finish_touge(end)
		return
	var card := TougeCard.new()
	add_child(card)
	card.show_card(_touge)
	card.next.connect(func() -> void:
		card.queue_free()
		_next_touge_run())
	if bot_enabled:
		card.next.emit()


func _next_touge_run() -> void:
	var banked := player.sim.scorer.banked   # place() starts the scorer again, the duel keeps its points
	_touge.place()
	player.sim.scorer.banked = banked
	_slip_hits = player.sim.wall_hits + player.sim.car_bumps + player.sim.respawns
	_respawning = false
	lights_on = true
	AudioManager.engine_start(player.car_id, self)
	_update_hud()
	_begin_countdown()


func _finish_touge(end: Dictionary) -> void:
	_event_done()
	var won: bool = end.won
	var banked := player.sim.scorer.banked
	var lv0: int = 1 if bot_enabled else GameState.profile.level
	var xp0: int = 0 if bot_enabled else GameState.profile.xp
	var k := 0 if won else 1
	var res := _award({"mode": mode_id, "track": track.track_id if ctx.has("event_id") else str(cfg.event), "tier": _tier, "points": banked, "purse_share": cfg.pay[k], "xp_share": cfg.xp[k], "won": won})
	var rec := _record_result({"kind": "duel", "place": k + 1, "field": 2, "time_s": race_time, "clean": ResultsCalc.is_clean(player.sim.wall_hits, player.sim.car_bumps)})
	var who := _touge.rival_name()
	var rows := _touge.rows()
	match str(end.why):
		"gap":
			rows.append(["%s fell %d m behind" % ["%s" % who if won else "You", int(cfg.win_gap_m)], "Win" if won else "Loss", won])
		"decider":
			rows.append(["Without the %d m start" % int(cfg.gap_m), "Win" if won else "Loss", won])
		"wrecked":
			rows.append(["Your car is wrecked", "Loss", false])
		_:
			rows.append(["Total", TougeRules.signed(Touge.total(_touge.margins)), won])
	var info: Array[String] = []
	var data := _payout_data(res, info).merged({"title": "You beat %s" % who if won else "%s wins" % who, "place": 0, "stars": -1, "score": int(banked), "board": [], "rows": rows,
		"header": "%s, Touge duel, Tier %s" % [track.display_name, _tier], "again": "REMATCH", "pay_label": "Duel won" if won else "Duel lost",
		"stats": [{"label": "Drift", "value": int(banked), "kind": "points"}, {"label": "Best speed", "value": player.sim.best_speed * 3.6, "kind": "speed"}],
		"level_before": lv0, "xp_before": xp0, "xp_after": int(res.xp) if bot_enabled else GameState.profile.xp})
	_add_story(data, rec)
	var lines: Array[String] = []
	lines.assign(rows.map(func(r: Array) -> String: return "%s: %s" % [r[0], r[1]]))
	_show_results(data.title, lines, data)


## Big Rework page 11: the follow is over; medals by the score, pay like a Highway Run.
func tandem_over() -> void:
	if state != State.RACING:
		return
	state = State.FINISHED
	player.sim.scorer.break_chain()
	hud.set_rival({}, 0.0, Vector2.ZERO)
	hud.set_speed_lines(false)
	AudioManager.engine_stop()
	_event_done()
	var points := _tandem.score.score()
	var n := Tandem.medal(points, cfg)
	var board := "%s|%s" % [track.track_id, _tier]
	var best := 0 if bot_enabled else int(GameState.profile.tandem.get(board, 0))
	if not bot_enabled and points > best:
		GameState.profile.tandem[board] = points
	var lv0: int = 1 if bot_enabled else GameState.profile.level
	var xp0: int = 0 if bot_enabled else GameState.profile.xp
	var res := _award({"mode": "tandem", "track": "", "tier": _tier, "points": 0.0, "purse_share": cfg.pay[n], "xp_share": cfg.xp[n]})
	var medal: String = ["", "bronze", "silver", "gold"][n]
	var rec := _record_result({"kind": "tandem", "place": 1 if n > 0 else 2, "field": 1, "points": points, "medal": medal})
	var who := _tandem.lead_name()
	var title := "%s MEDAL" % medal.to_upper() if n > 0 else "No medal"
	var rows: Array = [["Tandem with %s" % who, UiWidgets._num(points), n > 0]]
	for i in (cfg.medals as Array).size():
		rows.append([["Bronze", "Silver", "Gold"][i], UiWidgets._num(int(cfg.medals[i])), points >= int(cfg.medals[i])])
	var info: Array[String] = []
	var data := _payout_data(res, info).merged({"title": title, "place": 0, "stars": -1, "score": points, "board": [], "rows": rows,
		"header": "%s, Tandem drift, Tier %s" % [track.display_name, _tier], "again": "AGAIN", "pay_label": "Tandem",
		"stats": [{"label": "Score", "value": points, "kind": "points"}, {"label": "Best", "value": maxi(best, points), "kind": "points"}],
		"level_before": lv0, "xp_before": xp0, "xp_after": int(res.xp) if bot_enabled else GameState.profile.xp})
	_add_story(data, rec)
	var lines: Array[String] = ["SCORE  %d" % points]
	_show_results(title, lines, data)


func event_tier() -> String:
	return _tier


## Cars of the event's tier and below for the traffic of a Highway Run.
func traffic_ids(n: int) -> Array[int]:
	return Matchmaking.pick(Config.roster.filter(func(c: CarStats) -> bool: return c.tier == "F" and not c.special and c.id != player.car_id), 0, n)


func _finish_highway() -> void:
	state = State.FINISHED
	player.sim.scorer.break_chain()
	var rule := _rule as HighwayRules
	var s := rule.score
	var score := roundi(s.points)
	var n := HighwayScore.MEDALS.find(rule.medal)
	var hw: Dictionary = rule.params
	var board := "%s|%s" % [track.track_id, _tier]
	var best := 0 if bot_enabled else int(GameState.profile.highway.get(board, 0))
	if not bot_enabled and score > best:
		GameState.profile.highway[board] = score
	var lv0: int = 1 if bot_enabled else GameState.profile.level
	var xp0: int = 0 if bot_enabled else GameState.profile.xp
	var res := _award({"mode": "highway", "track": "", "tier": _tier, "points": 0.0, "purse_share": hw.pay[n], "xp_share": hw.xp[n]})
	var rec := _record_result({"kind": "highway", "place": 1 if n > 0 else 2, "field": 1}.merged(rule.report(), true))
	var rows: Array = [["Best" if score <= best else "New best", UiWidgets._num(maxi(score, best)), score >= best],
		["Near misses", str(s.misses), s.misses > 0], ["Cars touched", str(s.hits), s.hits == 0]]
	if n < 3:
		rows.push_front(["Next medal: %s" % HighwayScore.MEDALS[n + 1], UiWidgets._num(int(hw.medals[_tier][n])), false])
	var info: Array[String] = []
	var data := _payout_data(res, info).merged({"title": "%s medal" % rule.medal.capitalize() if n > 0 else "Time is up", "place": 0, "stars": n, "score": score, "board": [], "rows": rows,
		"header": "%s, Highway run, Tier %s" % [track.display_name, _tier], "pay_label": "Medal",
		"stats": [{"label": "Score", "value": score, "kind": "points"}, {"label": "Distance", "text": "%.1f km" % (s.distance / 1000.0)}, {"label": "Best speed", "value": player.sim.best_speed * 3.6, "kind": "speed"}],
		"level_before": lv0, "xp_before": xp0, "xp_after": int(res.xp) if bot_enabled else GameState.profile.xp})
	_add_story(data, rec)
	var lines: Array[String] = []
	lines.assign(rows.map(func(r: Array) -> String: return "%s: %s" % [r[0], r[1]]))
	_show_results(data.title, lines, data)


func _mode_name() -> String:
	return str(Config.modes.get(mode_id, {}).get("name", mode_id.capitalize()))


func _payout_data(res: Dictionary, info: Array[String]) -> Dictionary:
	var unlocks: Array[String] = []
	for up: Dictionary in res.levels:
		for tier: String in Config.tiers.get("order", []):
			if Config.tier_unlock_level(tier) == up.level:
				unlocks.append(tier)
	return {"dd": int(res.dd), "place_dd": int(res.place_dd), "drift_dd": int(res.drift_dd), "first_win_dd": int(res.first_win_dd),
		"xp": int(res.xp), "style_mult": float(res.get("style_mult", 1.0)), "levels": res.levels, "unlocks": unlocks, "lines": info}


## UI-25 leaderboard: rivals carry their name tag's name.
func _board_rows() -> Array[Dictionary]:
	var done := []
	for p in progress:
		done.append(p.unwrapped)
	var rows := ResultsCalc.board(finish_time, done, track.main.length * (_laps if track.closed else 1), race_time)
	for r in rows:
		r["name"] = "You, %s" % Config.car(player.car_id).display_name if r.car == 0 else ("%s, %s" % [_car(r.car).driver_name, Config.car(_car(r.car).car_id).display_name] if _car(r.car).driver_name != "" else Config.car(_car(r.car).car_id).display_name)
	var wrecked := func(r: Dictionary) -> bool: return finish_time[r.car] == INF and _car(r.car).sim.is_out()
	var sorted_rows: Array[Dictionary] = []   # a wrecked car is last, whatever it had driven
	sorted_rows.assign(rows.filter(func(r: Dictionary) -> bool: return not wrecked.call(r)))
	for r: Dictionary in rows.filter(wrecked):
		r.name += " (wrecked)"
		r["dnf"] = true
		sorted_rows.append(r)
	for i in sorted_rows.size():
		sorted_rows[i].place = i + 1
		sorted_rows[i].gap = maxf(float(sorted_rows[i].time) - float(sorted_rows[0].time), 0.0)
	return sorted_rows


## Pays the result into the profile (autosaves) unless a headless bot is driving.
func _award(ev: Dictionary) -> Dictionary:
	if ctx.get("daily", false):   # trying again is free, so a run pays nothing: the days in a row do
		return {"dd": 0, "place_dd": 0, "drift_dd": 0, "first_win_dd": 0, "clean_dd": 0, "weather_dd": 0, "xp": 0, "gold": 0, "style_mult": 1.0, "levels": []}
	ev["points"] = Economy.paid_points(float(ev.get("points", 0.0)), track.map_id, Config.economy)
	if bot_enabled:
		return Economy.race_award(Profile.new_game(1), ev, Config.economy)   # bot runs never touch the save
	var res := GameState.award_race(ev, false)   # _record_result() saves
	if int(res.first_win_dd) > 0:   # waits until the race is left
		GameDialog.reward("First win!", [["+%s DD" % UiWidgets._num(int(res.first_win_dd)), "First win bonus"]])
	return res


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
## A rival drives the stock car, on the same brakes as the player's.
func _rival_stats(car_id: int) -> CarStats:
	var st: CarStats = Config.car(car_id).duplicate()
	st.brake_mps2 = player.stats_override.brake_mps2
	st.nitrous_tier = player.stats_override.nitrous_tier   # the same shots as the player
	return st


func _rival_car_ids(n: int, player_id: int) -> Array[int]:
	if ctx.get("king", false):
		return [PrRules.boss(_tier, Config.roster, player_id, Campaign.king_pick(_tier) if ctx.has("event_id") else -1).id] as Array[int]
	if _duel:
		return [PrRules.boss(_tier, Config.roster, player_id).id] as Array[int]
	var pool: Array = []
	for c in Config.roster:
		if c.tier == _tier and c.id != player_id:
			pool.append(c)
	if pool.is_empty():
		pool.append(Config.car(player_id))
	var pr: int = player.stats_override.total_rating() if player != null and player.stats_override != null else GameState.effective_car(player_id).total_rating()
	return Matchmaking.pick(pool, pr, n, int(Config.modes.get("rival_pr_cap", -1)))   # close to the player's PR, never far above it


# --- Police Pursuit -----------------------------------------------------------

## GDM-32: the player drove into his own strip or roadblock.
func hit_own_tool(what: String) -> void:
	if what == "flat":
		hud.alert("Your own spikes: slow for %d s" % int(PoliceRules.config().spikes.flat_s), "red", 2.0)
	_impact_fx("hit", false)


func _tick_pursuit(dt: float) -> void:
	if tools != null:
		tools.call_tool(tools.bot() if bot_enabled else controls.consume_tool())
		tools.tick(dt)
		hud.set_hazard(tools.hazard)
		hud.set_tools(tools.left, tools.pause_left(), tools.busy())
		_warn_own(tools.hazard)
		var w := maxi(tools.target(), 0)
		if bot_enabled and player.ai.route != rivals[w].ai.route or bot_enabled and race_time < 0.1:   # the walk passes many places twice
			player.ai.set_route(rivals[w].ai.route, player.model.pos)
			player.ai.idx = player.ai.route.nearest_index(player.model.pos, rivals[w].ai.idx)
	_ready_gutters()
	if road_traffic != null:
		_tick_traffic(dt)
	if chase:
		_tick_field(dt)
	var p: Dictionary = PoliceRules.config().pursuit
	var open := 0
	for i in rivals.size():
		var sus := rivals[i]
		sus.tick_ai(player.model.pos.distance_to(sus.model.pos), dt)
		if suspect_out(i):
			continue
		if hunt:
			if suspect_routes[i].advance(sus.ai.idx * sus.ai.route.ds, player.model.pos):
				follow_suspect_route(i)
		elif _chase_progress[i].update(track.main.s_of(sus.sim.main_idx), sus.sim.main_lat) == "finish" or _chase_progress[i].finished:
			gone[i] = true
			continue
		open += int(not suspect_down(i))
	var target := maxi(tools.target() if tools != null else 0, 0)
	var at := rivals[target].model.pos
	hud.set_suspect(rivals[target], not suspect_out(target))
	if chase:
		if open == 0:
			_finish_pursuit(_down_count() > 0)
		return
	time_left -= dt
	var seen := tools != null and tools.seen()
	var lost := player.model.pos.distance_to(at) > float(p.escape_m)
	if not lost:
		away = 0.0
	elif not seen:
		away += dt
	if not lost or seen:
		last_seen = at
	hud.set_lost(last_seen if lost and not seen else Vector2.INF)
	if _down_count() == rivals.size():
		_finish_pursuit(true)
	elif away >= float(p.escape_s) or time_left <= 0.0:
		_finish_pursuit(false)


## One suspect's new road a tick gets its gutter lines.
func _ready_gutters() -> void:
	for c in rivals:
		if not c.ai.gutter_ready:
			if track.gutters_on and track.gutters != null and c.ai.gutter_share > 0.0:
				GutterLine.of(c.ai.route, track.gutters)
			c.ai.gutter_ready = true
			return


func _warn_own(h: RoadHazard) -> void:
	if h == null:
		return
	var rel := h.path.pos_at_s(h.s) - player.model.pos
	var fwd := Vector2(sin(player.model.heading), -cos(player.model.heading))
	var g := rel.dot(fwd)
	if g > 4.0 and g < 90.0 and absf(rel.dot(Vector2(-fwd.y, fwd.x))) < 14.0:
		var along: bool = fwd.dot(h.path.tangents[h.path.index_at_s(h.s)]) > 0.0
		hud.alert("Your %s %d m, keep %s" % ["roadblock" if h.kind == RoadHazard.BLOCK else "spikes", maxi(roundi(g / 10.0) * 10, 10), "right" if (h.side > 0) == along else "left"], "red", 0.2)


func _finish_pursuit(busted: bool) -> void:
	state = State.FINISHED
	_event_done()
	player.sim.scorer.break_chain()
	var lv0: int = 1 if bot_enabled else GameState.profile.level
	var xp_before: int = 0 if bot_enabled else GameState.profile.xp
	var res := _award({"mode": "pursuit", "track": track.track_id, "tier": _tier, "busted": busted, "points": 0.0})
	var caught := _down_count()
	var rec := _record_result({"kind": "pursuit", "place": 1 if busted else 2, "busted": caught, "suspects": rivals.size(), "time_left_s": maxf(time_left, 0.0)})
	var lines: Array[String] = []
	lines.append("TAKEN DOWN  %d of %d" % [caught, rivals.size()] if chase else "TIME LEFT  %s" % RaceHud.fmt_time(maxf(time_left, 0.0)))
	lines.append("")
	lines.append_array(_award_lines(res))
	var xp0: int = 0 if bot_enabled else GameState.profile.xp
	var info: Array[String] = []
	var title := "%d of %d taken down" % [caught, rivals.size()] if chase else ("Busted!" if busted else "Suspect escaped")
	var stars := ResultsCalc.pursuit_stars(busted, Config.economy)
	if chase:
		stars = 3 if caught >= rivals.size() else (2 if caught >= 3 else mini(caught, 1))
	var data := _payout_data(res, info).merged({"title": title, "place": 0,
		"header": "%s, %s, Tier %s" % [track.display_name, _mode_name(), _tier], "stars": stars, "score": 0,
		"stats": [{"label": "Time left", "value": maxf(time_left, 0.0), "kind": "time"}, {"label": "Drift score", "value": int(player.sim.scorer.banked), "kind": "points"}, {"label": "Best speed", "value": player.sim.best_speed * 3.6, "kind": "speed"}],
		"level_before": lv0, "xp_before": xp_before, "xp_after": xp0})
	_add_story(data, rec)
	_show_results(title.to_upper(), lines, data)


# --- HUD / results ------------------------------------------------------------

func _update_hud() -> void:
	if _tandem != null:
		_tandem.update_hud(hud)
		return
	if _touge != null:
		_touge.update_hud(hud)
		return
	if _pursuit:
		var b := maxi(tools.target() if tools != null else 0, 0)
		var sus := rivals[b]
		if chase:
			var names: Array = []
			var total := track.main.length * (_laps if track.closed else 1)
			var to_go := total
			for i in rivals.size():
				names.append([sus_name(i), suspect_down(i)])
				if not suspect_out(i):
					to_go = minf(to_go, total - _chase_progress[i].unwrapped)
			hud.update_chase(_down_count(), names, maxf(to_go, 0.0))
		else:
			var hp := 0.0 if sus.sim.health == null else sus.sim.health.health
			hud.update_pursuit(time_left, hp, float(PoliceRules.config().pursuit.health.hunt), away / float(PoliceRules.config().pursuit.escape_s), player.model.pos.distance_to(sus.model.pos))
	else:
		var lap := progress[0].laps_done + 1 if progress[0].armed else 1
		var total := track.main.length * (_laps if track.closed else 1)
		var gone := maxf(progress[0].unwrapped, 0.0)
		hud.update_race(_place_of_player(), progress.size(), lap, _laps if track.closed else 0, race_time, best_lap, penalty, gone / total, total - gone)
		hud.set_target(_next_rival())


func sus_name(i: int) -> String:
	return rivals[i].driver_name if rivals[i].driver_name != "" else "Racer %d" % (i + 1)


## The closest rival ahead on the road; null for the leader.
func _next_rival() -> CarController:
	var best: CarController = null
	var lead := INF
	for i in range(1, progress.size()):
		var d := progress[i].unwrapped - progress[0].unwrapped
		if d > 0.0 and d < lead:
			lead = d
			best = rivals[i - 1]
	return best


## UI-22: a race on one road (Circuit, Sprint, Tier King), unless the setting is off. Pursuit has no fixed road.
func _has_curve_arrow() -> bool:
	return bool(Prefs.get_s("curve_arrow")) and (not (_pursuit or _free or _scripted) or str(_quest.get("mode", "")) in ["time_trial", "highway_run"])


func _show_results(title: String, lines: Array[String], data: Dictionary = {}) -> void:
	if _daily_note != "":
		lines.append(_daily_note)
		if data.has("lines") and not is_same(data.lines, lines):
			data.lines.append(_daily_note)
	controls.enabled = false
	lights_on = true
	player.set_dark(false)
	hud.set_headlights(false, true)
	hud.set_sight(RaceHud.SIGHT_NONE, Vector2.ZERO)
	hud.show_hint("")
	hud.set_slipstream(0.0)
	_slip.reset()
	juice.sling = 0.0
	juice.dark = 0.0
	hud.set_edges(0.0, 0.0)
	hud.set_speed_lines(false)
	if police != null:
		police.stop()
	if tools != null:
		tools.stop()
	hud.end_police()
	var kept := _keep_car(true)
	if jump != null and jump.best > 0.0 and JumpRecord.on_route(track.map_id, track.track_id.get_slice(":", 1)):
		kept.append("LONGEST JUMP  %s" % JumpRecord.text(jump.best))
	lines.append_array(kept)
	if data.has("lines"):
		var info: Array[String] = []
		info.assign(data.lines)
		info.append_array(kept)
		data["lines"] = info
	print("RESULT: %s | %s" % [title, " | ".join(lines)])
	Telemetry.event("race_finish", {"mode": mode_id, "track": track.track_id, "result": title, "time": snappedf(race_time, 0.1), "respawns": player.sim.respawns, "wall_hits": player.sim.wall_hits, "quest": str(_quest.get("id", ""))})
	_record(true)   # the last frame, at the finish time
	var r := ResultsScreen.new()
	_results = r
	r.can_replay = _rec != null and _rec.count > 1
	add_child(r)
	r.replay.connect(open_replay)
	r.photo.connect(open_photo)
	if data.is_empty():
		r.show_results(title, lines, _levelup)
	else:
		r.show_race(data, _levelup)
		_take_picture()
	AudioManager.engine_stop()
	AudioManager.results_music()
	AudioManager.sfx("finish" if _levelup else "coin")
	Haptics.pulse("reward")
	r.retry.connect(func() -> void: request_retry.emit())
	r.menu.connect(func() -> void: request_menu.emit())
	if _offer_30:
		_offer_30 = false
		add_child(Fps30Offer.new())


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
	hud.visible = false
	if _ghost_mesh:
		_ghost_mesh.visible = false
	get_viewport().disable_3d = true
	if _rec == null or _rec.count < 2:
		return
	_picture = true
	cam.set_view("chase")   # no hidden body in the picture
	var p := ResultPhoto.new()
	p.rec = _rec
	p.track = track
	p.cars = _rec_cars
	p.at = _best.time
	p.rain = _rain
	p.night = _night_amount()
	add_child(p)
	p.taken.connect(func(tex: Texture2D) -> void:
		_picture = false
		if is_instance_valid(_results):
			_results.set_photo(tex))


func _chopper() -> Chopper:
	return police.chopper if police != null else (tools.chopper if tools != null else null)


## REWORK Part 2: real frame time, whatever the game's time scale.
func _tick_step() -> void:
	if _step == null:
		return
	var now := Time.get_ticks_usec()
	var real := (now - _step_us) / 1000000.0
	_step_us = now
	if state != State.RACING or get_tree().paused or real > 0.25:
		_step.rest()
		return
	if _step.tick(real) or (_step.level > 0 and not is_equal_approx(get_viewport().scaling_3d_scale, _step.scale)):
		var cars: Array = [player]
		cars.append_array(rivals)
		StepEffects.apply(_step, Prefs.cfg().step_down, get_viewport(), get_tree(), cars, _lit_rivals)
	if _step.wants_30():
		_offer_30 = true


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
		var flags := (RaceRecording.DRIFT if c.model.drifting else 0) | (RaceRecording.BRAKE if c.sim.braking else 0) | (RaceRecording.BOOST if c.sim.nitrous.is_active() else 0)
		if not c.visible and i >= _rec_main:
			flags |= RaceRecording.AWAY
		if c.gutter_side != 0.0:
			flags |= RaceRecording.GUTTER_R if c.gutter_side > 0.0 else RaceRecording.GUTTER_L
		_rec.set_car(i, c.model.pos, c.model.heading, c.sim.steer, flags)
	var air := _chopper()
	if air != null and air.visible:
		_rec.add_air(race_time, air.position, air.target, air.lit)


## Hides Results and the HUD and plays the recording on the loaded track with the same cars.
func open_replay() -> void:
	if _replay != null or _picture or _rec == null or _rec.count < 2:
		return
	get_viewport().disable_3d = false
	_results.visible = false
	hud.visible = false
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
	_replay.streaks = streaks
	_replay.night = _night_amount()
	_replay.rivals = rivals
	_replay.pursuit = _pursuit
	_replay.racers = _rec_main
	if police != null:
		_replay.police = police.cars
		if police.hazard != null:
			police.hazard.visible = false
	elif tools != null and tools.hazard != null:
		tools.hazard.visible = false
	_replay.chopper = _chopper()
	_replay.hazards = hazards
	_replay.train = train
	_replay.close_requested.connect(close_replay)
	add_child(_replay)


## UI-26: the picture behind the numbers, tapped: photo mode at the best moment, and straight back to Results.
func open_photo() -> void:
	open_replay()
	if _replay != null:
		_replay.photo_closed.connect(close_replay, CONNECT_DEFERRED)
		_replay.open_photo(_best.time)


## Back to the same Results screen.
func close_replay() -> void:
	if _replay == null:
		return
	_replay.stop()
	_replay.queue_free()
	_replay = null
	_results.visible = true
	get_viewport().disable_3d = DisplayServer.get_name() != "headless"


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
	if ctx.get("kind", "") == "campaign":
		_finish_story_job(success, medal)
		return
	if _rule is TimeTrialRule:
		_finish_trial()
		return
	if _rule is HighwayRules:
		_finish_highway()
		return
	state = State.FINISHED
	var out := {"first": false, "dd": 0, "gold": 0, "items": [], "medal_dd": 0, "medal_gold": 0}
	if success and not ctx.get("daily", false):
		if bot_enabled:
			out = Quests.complete(Profile.new_game(1), _quest, true, medal, Config.quests, Config.kits, RandomNumberGenerator.new())
		else:
			out = GameState.complete_quest(_quest, true, medal, bonus_dd, false)
	var rec := {"kind": "duel" if _duel else "quest", "place": _quest_place if _duel else (1 if success else 2), "field": progress.size() if _duel else 1, "medal": medal, "time_left_s": _job_time_left()}
	if _duel:
		rec["clean"] = ResultsCalc.is_clean(player.sim.wall_hits, player.sim.car_bumps)
	_record_result(rec.merged(_rule.report() if _rule != null else {}, true))
	var lines: Array[String] = []
	lines.append_array(extra)
	lines.append("")
	if ctx.get("daily", false):
		pass   # the daily's own line is added with the results
	elif success:
		lines.append("QUEST COMPLETE%s" % ("  (%s)" % medal.to_upper() if medal != "" else ""))
		lines.append("%s clear: +%d DD  +%d Gold" % ["First" if out.first else "Replay (25%)", out.dd + bonus_dd, out.gold])
		if out.medal_dd > 0 or out.medal_gold > 0:
			lines.append("MEDAL BONUS: +%d DD  +%d Gold" % [out.medal_dd, out.medal_gold])
		for it in out.items:
			lines.append("REWARD: %s" % it)
	else:
		lines.append("QUEST FAILED. Try again!")
	_show_results(str(_quest.title).to_upper(), lines)


# --- SYS-07 one RaceResult per finished event, GDM-22 story, GDM-18 time trial ----------------------------------------

## Fills in what every mode knows and books the result. Bots print it instead.
func _record_result(values: Dictionary) -> Dictionary:
	var sim := player.sim
	sim.scorer.break_chain()
	var r := RaceResult.make({"mode": mode_id, "route": str(cfg.get("track", "")), "tier": _tier, "car_id": player.car_id, "event_id": str(ctx.get("event_id", "")),
		"drift_points": int(sim.scorer.banked), "dirt_points": int(_dirt_points), "best_chain": int(sim.scorer.best_chain), "max_combo": sim.scorer.max_combo,
		"best_x5_hold_s": sim.scorer.best_hold_s, "wall_hits": sim.wall_hits, "car_bumps": sim.car_bumps, "respawns": sim.respawns, "night": _night_race,
		"has_turbo": sim.nitrous.equipped() or sim.model.gearbox.push > 0.0}.merged(values, true))
	print("RECORD: %s" % RaceResult.text(r))
	if ctx.get("daily", false):   # booked before record_result, which saves
		var ok := Objectives.evaluate(ctx.daily_goal, r)
		var got := DailyChallenge.complete(Profile.new_game(1) if bot_enabled else GameState.profile, int(ctx.daily_day)) if ok else {}
		_daily_note = DailyChallenge.words(ok, got)
	if bot_enabled:
		var ev := Campaign.event(str(ctx.get("event_id", "")))
		return {"story": Campaign.finish(Profile.new_game(1), ev, r, Config.economy, Config.tiers) if not ev.is_empty() else {}, "trophies": {}, "result": r}
	return GameState.record_result(r).merged({"result": r})


## Adds the story's goals and pay to the data of the results screen.
func _add_story(data: Dictionary, rec: Dictionary) -> void:
	var st: Dictionary = rec.story
	if st.is_empty():
		return
	var ev := Campaign.event(st.id)
	data["header"] = "%s %s" % [st.id, ev.title]
	data["stars"] = Campaign.count(st.after)
	data["star_bits"] = st.after
	data["goals"] = []
	for i in (ev.goals as Array).size():
		var bit := 1 << i
		var fresh: bool = st.fresh & bit != 0
		data.goals.append({"text": Objectives.text(ev.goals[i]), "done": st.after & bit != 0, "note": "New" if fresh else ("Done" if st.got & bit != 0 else ("Won before" if st.after & bit != 0 else Objectives.missed(ev.goals[i], rec.result)))})
	data["story_dd"] = int(st.dd)
	data["dd"] = int(data.dd) + int(st.dd)
	data["xp"] = int(data.xp) + int(st.xp)
	data["levels"] = data.levels + st.levels
	data["xp_after"] = GameState.profile.xp if not bot_enabled else int(data.xp_after)
	data["items"] = st.items
	data["next"] = "NEXT" if st.after & Campaign.CLEARED else "STORY MAP"
	for up: Dictionary in st.levels:
		for tier: String in Config.tiers.get("order", []):
			if Config.tier_unlock_level(tier) == up.level:
				data.unlocks.append(tier)
	_levelup = _levelup or not (st.levels as Array).is_empty()


func _job_time_left() -> float:
	return maxf(float(_rule.params.get("time_limit_s", 0.0)) - _rule.time, 0.0) if _rule != null else 0.0


## A story event that runs on a rule script (zones, time, delivery, gymkhana, taxi). It pays like a race: reaching the first
## goal is a win, anything else is last place. No first-win bonus, that belongs to races.
func _finish_story_job(success: bool, medal: String) -> void:
	state = State.FINISHED
	player.sim.scorer.break_chain()
	var values := {"kind": "quest", "place": 1 if success else 2, "field": 1, "medal": medal, "time_left_s": _job_time_left()}
	values.merge(_rule.report(), true)
	var goal: Dictionary = Campaign.event(str(ctx.event_id)).goals[0]
	var probe := RaceResult.make(values)
	var ok := Objectives.evaluate(goal, probe)
	values["place"] = 1 if ok else 2
	var lv0: int = 1 if bot_enabled else GameState.profile.level
	var xp0: int = 0 if bot_enabled else GameState.profile.xp
	var res := _award({"mode": "circuit", "track": "", "tier": _tier, "place": 1 if ok else 6, "points": player.sim.scorer.banked})
	var rec := _record_result(values)
	var stats: Array = []
	if _rule is TimeTrialRule:
		stats.append({"label": "Best lap" if track.closed else "Time", "text": TimeTrialRule.time_text(float(rec.result.time_s)) if rec.result.time_s > 0.0 else "none"})
	elif int(rec.result.points) > 0:
		stats.append({"label": "Score", "value": int(rec.result.points), "kind": "points"})
	stats.append({"label": "Drift", "value": int(player.sim.scorer.banked), "kind": "points"})
	stats.append({"label": "Best speed", "value": player.sim.best_speed * 3.6, "kind": "speed"})
	var data := _payout_data(res, _rule.lines).merged({"title": "Cleared" if ok else "Not yet", "place": 0, "stars": 0, "score": int(player.sim.scorer.banked), "stats": stats, "board": [],
		"level_before": lv0, "xp_before": xp0, "xp_after": int(res.xp) if bot_enabled else GameState.profile.xp})
	_add_story(data, rec)
	_show_results("CLEARED" if ok else "NOT YET", _rule.lines, data)


## The end of a time trial run. Laps were booked one by one; this only shows them.
func _finish_trial() -> void:
	state = State.FINISHED
	var rule := _rule as TimeTrialRule
	var rec := _record_result({"kind": "trial", "place": 1 if rule.success else 2, "field": 1}.merged(rule.report(), true))
	var info: Array[String] = []
	info.assign(rule.lines)
	var weekly: Dictionary = rule.params.get("weekly", {})
	var data := {"title": "%s medal" % rule.medal.capitalize() if rule.medal != "" else "No medal yet", "place": 0, "header": "%s, Tier %s" % [track.display_name, _tier],
		"stars": mini(Objectives.MEDALS.find(rule.medal), 3), "score": int(rule.best_points), "lines": info, "board": [], "dd": rule.gained.dd, "place_dd": 0, "drift_dd": 0, "xp": rule.gained.xp,
		"trial": true, "gold": rule.gained.gold, "level_before": GameState.profile.level, "xp_before": 0, "xp_after": GameState.profile.xp, "levels": [], "unlocks": [],
		"stats": [{"label": "Points in one lap", "value": int(rule.best_points), "kind": "points"}] if rule.is_drift() else [{"label": "Best lap" if track.closed else "Time", "text": TimeTrialRule.time_text(rec.result.time_s) if rec.result.time_s > 0.0 else "none"}]}
	var rows: Array = []
	if weekly.is_empty() and rule.params.has("board"):
		var b := Boards.best(GameState.profile, str(rule.params.board))
		for t: float in b.get("runs", []):
			rows.append("%d.  %s" % [rows.size() + 1, TimeTrialRule.time_text(t)])
	data["runs"] = rows.slice(0, 5)
	var goal := rule.target()
	data["next_medal"] = "%s: %s" % [str(goal.name).capitalize(), TimeTrialRule.time_text(goal.time)] if not goal.is_empty() and not rule.is_drift() else ""
	_show_results(data.title, info, data)


## GDM-18 rule 5: the same run again at once. The track and the car stay; only the race starts over.
func restart_in_place() -> void:
	if not _rule is TimeTrialRule or _replay != null:
		return
	if _results != null:
		_results.queue_free()
		_results = null
	get_viewport().disable_3d = false
	hud.visible = true
	controls.enabled = true
	for n in _ghosts:
		n.queue_free()
	_ghosts.clear()
	race_time = 0.0
	paused_ms = 0
	_dirt_points = 0.0
	_radio_final = false
	_respawning = false
	_slip.reset()
	if ctx.has("hour"):
		clock.hour = float(ctx.hour)
	if track.smacks != null:
		track.smacks.reset()   # ENV-17: a restart puts everything back
		if _rec != null:
			_rec.knocks.clear()
	_place_all()
	player.sim.new_race()
	player.sim.wall_hits = 0
	player.sim.car_bumps = 0
	player.sim.respawns = 0
	player.sim.best_speed = 0.0
	_slip_hits = 0
	_rule = QuestRules.create(str(_quest.mode))
	_rule.setup(self, _quest)
	_apply_time()
	AudioManager.engine_start(player.car_id, self)
	AudioManager.race_music(false)
	_begin_countdown()


var _ghosts: Array[Node3D] = []


## A see-through copy of a car. It touches nothing and casts no shadow. `own`: the player's ghost, with their decals.
func add_ghost_car(car_id: int, own: bool = false) -> Node3D:
	var node := CarModels.instance_for(car_id, Config.car_models, null, {}, Color.TRANSPARENT, DecalSet.on(GameState.profile, car_id) if own else [])
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(UiTheme.CYAN_TEXT, 0.34)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var art := m.duplicate() as StandardMaterial3D   # decals keep their shapes
	art.albedo_texture = load("res://assets/decals/atlas.png")
	art.albedo_color = Color(UiTheme.CYAN_TEXT, 0.5)
	for mi: Node in node.find_children("*", "GeometryInstance3D", true, false):
		(mi as GeometryInstance3D).material_override = art if mi.name == &"Decals" else m
		(mi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visible = false
	add_child(node)
	_ghosts.append(node)
	return node


func pose_ghost_car(node: Node3D, pose: Dictionary) -> void:
	if pose.is_empty():
		node.visible = false
		return
	_ghost_car_air.follow(track.height_at, pose.pos, get_physics_process_delta_time(), track.raised)
	node.position = Vector3(pose.pos.x, _ghost_car_air.y, pose.pos.y)
	node.rotation.y = -float(pose.heading)


## GDM-16: at most two radio lines per story event, off with the setting.
func _radio(when: String) -> void:
	if when == "final":
		if _radio_final:
			return
		_radio_final = true
	if ctx.get("kind", "") != "campaign" or not bool(Prefs.get_s("story_radio")):
		return
	var line := Story.radio(str(ctx.event_id), when)
	if not line.is_empty():
		hud.radio(Story.speaker(line[0]), line[1])


## Events without laps: the second line comes at 60% of the time.
func _radio_at(share: float) -> void:
	if share >= 0.6:
		_radio("final")


func _driver_name(i: int) -> String:
	if mode_id == "tandem":
		return str(TandemRules.lead_of(str(cfg.track), cfg).name)
	if ctx.has("who"):
		return str(ctx.who)
	var cast: Array = ctx.get("cast", [])
	if i < cast.size():
		return str(cast[i])
	return str(_cast[i].name) if i < _cast.size() else ""


## GDM-27: who races. A normal event deals new rivals after every finished race; the story and bot runs keep one deal.
func _deal_rivals(event: Dictionary, car_id: int) -> void:
	_seed = int(Config.ai.get("seed", 1))
	var n := int(cfg.get("ai_count", 0))
	if chase:
		n = int(cfg.get("suspects", 4))
	if _free or _scripted or hunt or _duel or mode_id == "tandem" or ctx.has("who") or ctx.get("king", false) or n <= 0:
		return
	var normal := ctx.is_empty() and not event.is_empty()
	if normal and not bot_enabled:
		_seed = Rivals.race_seed(str(cfg.track), _tier, int(GameState.profile.stats.race.races))
	_cast = Rivals.lineup(Config.ai.personality.archetypes.keys(), n, _seed)
	if _grudges_count():
		for i in _cast.size():
			var level := Rivals.grudge(GameState.profile, str(_cast[i].name))
			if level > 0:
				_cast[i] = _cast[i].duplicate()
				_cast[i]["grudge"] = level
				_cast[i]["grudge_line"] = Rivals.grudge_line(GameState.profile, str(_cast[i].name))
	if normal:
		var ids := _rival_car_ids(n, car_id)
		lineup_ready.emit(range(n).map(func(i: int) -> Dictionary: return {"who": _cast[i], "car": Config.car(ids[i]).display_name}))


## Big Rework page 11: rivals remember you in races, not in pursuits, ranked runs or bot runs.
func _grudges_count() -> bool:
	return mode_id in ["circuit", "sprint"] and not bot_enabled and not ctx.get("ranked", false) and not ctx.get("daily", false)


## The grudge step of rival i ({} when it holds none).
func _grudge_of(i: int) -> Dictionary:
	if i >= _cast.size():
		return {}
	return Rivals.grudge_step(int(_cast[i].get("grudge", 0)))


## Books who finished ahead of whom. Returns the bonus for beating a top grudge, in Drift Dollars.
func _remember_race() -> int:
	if not _grudges_count():
		return 0
	var mine := finish_time[0]
	var bonus := false
	for i in mini(_cast.size(), rivals.size()):
		var theirs := finish_time[i + 1]
		var done := theirs < INF
		var ahead := done and (mine == INF or theirs < mine) or mine == INF and not rivals[i].sim.is_out()
		var gap := absf(theirs - mine) if done and mine < INF else absf(progress[0].unwrapped - progress[i + 1].unwrapped) / maxf(rivals[i].model.speed(), 10.0)
		Rivals.remember(GameState.profile, str(_cast[i].name), not ahead, track.display_name, gap)
		bonus = bonus or not ahead and bool(_grudge_of(i).get("bonus", false))
	if not bonus:
		return 0
	var dd := roundi(float(Config.economy.purse_dd[_tier]) * float(Rivals.config().grudge.bonus_share))
	GameState.profile.wallet.add("dd", dd, "grudge")
	return dd


# --- pause (HUD button, Android back) ---------------------------------------------------

## Android back during a race: closes settings over the pause menu first, otherwise pauses or resumes.
func go_back() -> void:
	if _replay != null:
		if not _replay.step_back():
			close_replay()
		return
	if _pause_menu and _pause_menu.close_settings():
		return
	toggle_pause()


func toggle_pause_off() -> void:
	if _pause_menu:
		_resume()


func toggle_pause() -> void:
	if state == State.FINISHED:
		return
	if _pause_menu:
		_resume()
	else:
		get_tree().paused = true
		_pause_from = Time.get_ticks_msec()
		AudioManager.set_race_paused(true)
		_pause_menu = PauseMenu.new()
		_pause_menu.track = track
		_pause_menu.player = player
		_pause_menu.rivals = rivals
		_pause_menu.suspects = _pursuit
		_pause_menu.target = _next_rival() if not _pursuit and progress.size() > 1 else null
		_pause_menu.info = {"route": track.display_name, "lap": (progress[0].laps_done + 1) if not progress.is_empty() else 1, "laps": _laps if track.closed else 0, "place": _place_of_player() if not progress.is_empty() else 0, "time": race_time}
		add_child(_pause_menu)
		_pause_menu.resume.connect(_resume)
		_pause_menu.set_centre.connect(func() -> void: controls.set_centre())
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
	elif ctx.get("kind", "") == "campaign":
		title = "Leave the event?"
		text = "You keep the stars you have, but this try does not count."
	elif ctx.get("kind", "") == "trial":
		title = "Leave the time trial?"
		text = "Laps you finished are saved."
	elif _touge != null or _tandem != null or _rule is HighwayRules:
		text = "This run will not count and you earn nothing for it."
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


func _resume() -> void:
	AudioManager.set_race_paused(false)
	get_tree().paused = false
	paused_ms += Time.get_ticks_msec() - _pause_from
	if _pause_menu:
		_pause_menu.queue_free()
		_pause_menu = null


func _apply_controls() -> void:
	if controls != null:
		controls.configure(Prefs.get_s, Config.feedback.get("controls", {}))
	if player != null:
		var analog := Steering.usable(str(Prefs.get_s("control_type"))) != "tap"
		player.model.steer_rate = float(Config.feedback.get("controls", {}).get("analog_steer_rate", 10.0)) if analog else 0.0
	hud.apply_controls(Steering.usable(str(Prefs.get_s("control_type"))), bool(Prefs.get_s("wheel_follow")), Prefs.get_s("layouts"))


## Live settings (SYS-02): quality caps, shadows, draw distance, HUD side.
func _on_pref_changed(key: String) -> void:
	match key:
		"left_handed":
			hud.apply_handedness(bool(Prefs.get_s("left_handed")))
		"control_type", "wheel_angle", "wheel_follow", "tilt_angle", "tilt_dead", "tilt_reverse", "layouts":
			_apply_controls()
		"dev_overlay":
			overlay.visible = bool(Prefs.get_s("dev_overlay"))
		"camera_view":
			cam.set_view(str(Prefs.get_s("camera_view")))
			hud.set_view(cam.view)
		"curve_arrow":
			hud.set_curve_arrow(_has_curve_arrow())
		_:
			apply_config()
			_apply_world()


func _enter_tree() -> void:
	GameDialog.hold(true)


func _exit_tree() -> void:
	if _step != null and _step.level > 0:
		Prefs.apply_config()   # give the preset back
	_keep_car(false)   # a race left half way still leaves its dents
	GameDialog.hold(false)
	get_viewport().disable_3d = false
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
	AudioManager.race_music(_pursuit)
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
	var boosting := sim.nitrous.is_active()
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
	juice.speed_mps = sim.model.speed()
	var fast_lines := 0.0
	if not juice.sense.is_empty():
		fast_lines = float(juice.sense.lines_alpha) * Juice.speed_amount(juice.speed_mps * 3.6, float(juice.sense.lines_from_kmh), float(juice.sense.lines_full_kmh))
	_lines_a = move_toward(_lines_a, 1.0 if boosting else maxf(juice.sling * 0.7, fast_lines), dt / 0.25)
	hud.set_speed_lines(_lines_a > 0.01, _lines_a)
	if juice.on_combo(sim.scorer.combo) and track.map_id == "closed_circuit":
		AudioManager.sfx("crowd_cheer")   # the crowd cheers a big combo on the circuit
		if track.life != null:
			track.life.cheer()
	_wall_feedback()
	_air_feedback()
	_smack_feedback()
	_wear_feedback()
	_gutter_feedback()
	_player_respawn()
	_skid.update(player, dt)
	streaks.tick(_all_cars(), _night_amount(), dt)
	for c in rivals:
		if not c.frozen:
			_rival_skid.update(c, dt)
	AudioManager.drive_update(player)


## The player's car has landed: a light shake and a thud (dust and the dip are drawn by the car itself).
func _air_feedback() -> void:
	var sim := player.sim
	if sim.landed_s <= 0.0:
		return
	if sim.landed_s > 0.15:
		var w: Dictionary = Config.physics.walls
		cam.shake(float(w.shake.graze_amp), float(w.shake.graze_dur_s))
		Haptics.pulse("collision")
		AudioManager.sfx("wall_hit", 0.55)
	if jump != null:
		var metres := jump.landed(sim)
		if metres > 0.0:
			hud.popup("JUMP", "Jump %s" % JumpRecord.text(metres))
	sim.landed_s = 0.0


## A pothole or the studs of a centre line under the player's car: a thud or a short rattle, and the car body jumps.
func _wear_feedback() -> void:
	var sim := player.sim
	var ev := sim.bump_event
	if ev == "":
		return
	sim.bump_event = ""
	var cfg := RoadWear.config()
	if ev == "studs":
		AudioManager.sfx("knock", 1.9)
		Haptics.pulse("drift_start")
		return
	AudioManager.sfx("knock", 0.75)
	player.motion.kick(Vector2(sim.bump_side, 0.4), float(cfg.kick_mps))
	if ev == "hole_fast":
		var w: Dictionary = Config.physics.walls
		cam.shake(float(w.shake.graze_amp), float(w.shake.graze_dur_s))
		Haptics.pulse("collision")


## A roadside thing the player's car knocked down (ENV-17): its sound, a shake and a haptic that match the hit, and the
## points it paid.
func _smack_feedback() -> void:
	var sim := player.sim
	var ev := sim.smack_event
	if ev == "":
		return
	sim.smack_event = ""
	var fx: Dictionary = SmackIndex.config().fx
	var sound := str(fx.sound[ev])
	if ev != "soft" and sim.smack_last in fx.wood:
		sound = str(fx.sound.wood)
	elif sim.smack_last in fx.jet:
		sound = str(fx.sound.jet)
	AudioManager.sfx(sound)
	var w: Dictionary = Config.physics.walls
	match ev:
		"heavy":
			cam.shake(float(w.shake.hit_amp), float(w.shake.hit_dur_s))
			player.spark_burst(Color.html(str(Config.feedback.get("sparks", {}).get("wall", "#FF7A1A"))))
			Haptics.pulse("collision")
			juice.on_impact()
		"light", "points":
			cam.shake(float(w.shake.graze_amp) * 0.5, float(w.shake.graze_dur_s))
			Haptics.pulse("drift_start")
			if ev == "points":
				hud.popup("SMACK", "SMACK +%d" % int(SmackIndex.config().hits.light.points))


## ENV-18: what the player sees, hears and feels of a gutter.
func _gutter_feedback() -> void:
	var run := player.sim.gutter
	var ev := run.event
	if ev == "":
		return
	run.event = ""
	var fx: Dictionary = GutterFinder.config().fx
	if fx.sound.has(ev):
		AudioManager.sfx(str(fx.sound[ev]))
	var w: Dictionary = Config.physics.walls
	match ev:
		"enter":
			hud.popup("GUTTER", "GUTTER RUN +%d%%" % roundi(float(GutterFinder.config().speed_gain) * 100.0))
			Haptics.pulse("boost")
		"miss":
			cam.shake(float(w.shake.graze_amp) * 0.5, float(w.shake.graze_dur_s))
			Haptics.pulse("drift_start")
		"thrown":
			cam.shake(float(w.shake.graze_amp), float(w.shake.graze_dur_s))
			Haptics.pulse("collision")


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
	if ev == "bump" or ev == "stun":   # stun: hit hard enough to lose control
		cam.shake(float(w.collision.shake_amp) * (1.8 if ev == "stun" else 1.0), float(w.collision.shake_dur_s) * (1.8 if ev == "stun" else 1.0))
		hud.popup("HIT" if ev == "stun" else "BUMP", "HIT" if ev == "stun" else "BUMP")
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
	if police != null or _sims.size() != rivals.size() + 1:
		_sims.clear()
		for i in rivals.size() + 1:
			_sims.append(_car(i).sim)
	if police != null:   # those that are not on the road stand far from everything
		for c in police.cars:
			_sims.append(c.sim)
	var before: Array[Vector2] = []
	if tools != null:
		for s in _sims:
			before.append(s.model.vel)
	CarCollision.resolve_all(_sims, cc, _bumped, 0.0 if _pursuit else float(CarHealth.config().rival_floor), not _pursuit and _tandem == null)
	for k in range(0, _bumped.size(), 2):
		var one := _contact(_bumped[k])
		var two := _contact(_bumped[k + 1])
		if police != null:
			police.touched(_bumped[k], _bumped[k + 1])
		if tools != null and _bumped[k] == 0:
			tools.slammed(_bumped[k + 1] - 1, (before[0] - before[_bumped[k + 1]]).length())
		# white sparks and a paint flash on BOTH cars (also AI against AI); the rival's name tag flashes
		var white := Color.html(str(Config.feedback.get("sparks", {}).get("bump", "#FFFFFF")))
		for car in [one, two]:
			car.spark_burst(white)
			car.contact_flash()
		if _skid != null:   # a paint-scrape streak on the road where they touched
			_skid.scrape((one.sim.model.pos + two.sim.model.pos) * 0.5, one.position.y, one.sim.model.vel - two.sim.model.vel)


func _contact(i: int) -> CarController:
	return _car(i) if i <= rivals.size() else police.cars[i - rivals.size() - 1]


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
	_ghost_air.follow(track.height_at, pose.pos, get_physics_process_delta_time(), track.raised)
	_ghost_mesh.position = Vector3(pose.pos.x, _ghost_air.y + 0.7, pose.pos.y)
	_ghost_mesh.rotation.y = -float(pose.heading)
