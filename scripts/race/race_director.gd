class_name RaceDirector
extends Node3D
## Runs one event: Circuit (GDM-07), Sprint (GDM-08) or Police Pursuit (GDM-09).
## Builds track, cars, camera and HUD from data/*.json, ticks every car in a fixed order,
## tracks laps/checkpoints/bust meters and shows the results screen.

signal request_retry
signal request_menu
signal lineup_ready(rows: Array)   # GDM-27: early in setup(), for the loading screen

enum State { COUNTDOWN, RACING, FINISHED, FILM }   # FILM: a chase film is on and the race stands still

var _screens: RaceScreens = RaceScreens.new(self)   # CODE-01
var _fx: RaceFeedback = RaceFeedback.new(self)   # CODE-01
var _records: RaceRecords = RaceRecords.new(self)   # CODE-01
var _roads: RaceTraffic = RaceTraffic.new(self)   # CODE-01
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
var gone: Array[bool] = []                # race pursuit: a racer that reached the finish, or sat still for good
var _stall_s: Array[float] = []           # race pursuit: how long each suspect has stood still
var away := 0.0                           # hunt: seconds the suspect has been too far
var last_seen := Vector2.INF              # hunt: where it was when it was lost
var hunt := false                         # pursuit of one suspect over the whole map
var chase := false                        # race pursuit: street racers on a race route
var _chase_progress: Array[RaceProgress] = []
var hud: RaceHud
var online_overlay: RaceOnlineOverlay
var broadcast: OnlineBroadcast
var _pending_net_results: Dictionary = {}
var health_on := false        # Big Rework page 3: damage and tyre wear count in this race
var _car_kept := false        # the player's damage and wear are in the save
var _out_t := 0.0             # seconds the wrecked player has been rolling
var overlay: DebugOverlay
var _step: StepDown            # automatic step-down; null headless
var _step_us := 0
var _lit_rivals: Array = []
var _slow_60 := false

var state := State.COUNTDOWN
static var skip_start_film := false   # set by a restart: the pursuit start is not shown twice in a row
var chase_film: ChaseFilm             # the film on screen, null = none
var lesson: LessonRun                 # SYS-04: the driving lesson this race is, null = none
var lesson_done := false              # the tutorial or a lesson ran to its end (main goes on with the next one)
var _hunt_seed := 0                   # one start place per pursuit, however often the cars are placed
var _down_seen := {}                  # suspect index -> true once its takedown has been handled
var _last_down := -1                  # the suspect taken down last
var _arrested := false
var _before_film := State.COUNTDOWN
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
var _field_live := false       # this race keeps _field up to date (a pursuit or quest does not)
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
var police_radio: PoliceRadioPlayer
var pursuit_breakers: PursuitBreakers
var speedbreaker := Speedbreaker.new()
var net: NetRace               # NET-04: an online race; null offline. main.gd sets it before setup()
var _speedbreaker_on := false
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
var _motion_blur: MotionBlur
var _vfx_mgr: VisualFxManager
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
	_records._deal_rivals(p_event, car_id)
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
	player.police = _pursuit or Config.car(car_id).police_car
	var paint_cfg := JsonData.load_file("res://data/paint.json")
	if not Config.car(car_id).special:
		player.body_color = Paint.color_for(GameState.profile, car_id, paint_cfg)
		player.paint_finish = Paint.finish_for(GameState.profile, car_id, paint_cfg)
		var st: Variant = Paint.stripe_for(GameState.profile, car_id, paint_cfg)
		player.stripe_color = st if st is Color else Color(0, 0, 0, 0)
		player.decals = Liveries.dressed(GameState.profile, car_id, DecalSet.on(GameState.profile, car_id), paint_cfg)
	player.stats_override = Quests.loaner_stats(Config.car(car_id)) if ctx.get("loaner", false) or _duel and not GameState.profile.is_owned(car_id) else GameState.effective_car(car_id)
	if ctx.get("ranked", false):
		player.stats_override = Ruleset.spec_car(Config.car(car_id), Config.parts,
			Tyres.ranked_type(GameState.profile, car_id, track.route_road, not (_quest.get("params", {}).get("weekly", {}) as Dictionary).is_empty()))
	player.smoke_tint = Paint.smoke_for(GameState.profile, car_id, paint_cfg)
	player.kit = GameState.equipped_kit(car_id) if not Config.car(car_id).special else {}
	player.underglow_id = Underglow.equipped_on(GameState.profile, car_id) if GameState.profile.is_owned(car_id) and not Config.car(car_id).special else ""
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
	if net != null:
		n = net.rival_count()
	var rival_ids := _rival_car_ids(n, car_id) if net == null else net.rival_car_ids()
	var gaps := AIDriver.gap_targets(Config.ai, n, _seed)
	for i in n:
		if LoadPacer.due():
			await LoadPacer.frame()
		var c := CarController.new()
		c.car_id = rival_ids[i]
		c.police = Config.car(rival_ids[i]).police_car
		c.body_color = Color(0.85, 0.1, 0.1) if _pursuit else null
		c.driver_name = _records._driver_name(i) if net == null else net.rival_name(i)
		if Cutscenes.look(c.driver_name).has("color"):   # GDM-28: a King or Jace drives the car his film shows
			c.body_color = Color.html(str(Cutscenes.look(c.driver_name).color))
			c.kit = Cutscenes.look_kit(c.driver_name, c.car_id)
		add_child(c)
		var story_touge := mode_id == "touge" and ctx.has("event_id")
		c.stats_override = Campaign.loaner(Campaign.event(str(ctx.event_id))) if story_touge else _rival_stats(rival_ids[i])
		if mode_id == "tandem":   # the lead car is the player's equal, in its driver's own colour
			c.stats_override = player.stats_override.duplicate()
			c.body_color = Color.html(str(TandemRules.lead_of(str(cfg.track), cfg).paint))
		if mode_id != "tandem" and net == null:   # a rival comes on the tyres for this road
			c.stats_override.tyre_type = Tyres.rival_type(track.route_road)
		var grudge := _records._grudge_of(i)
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

	if hunt and cfg.has("traffic") and _roads._traffic_wanted():
		if LoadPacer.due():
			await LoadPacer.frame()
		road_traffic = RoadTraffic.new()
		add_child(road_traffic)
		var traf_seed := 0 if net == null and not bot_enabled else int(cfg.traffic.seed)
		await road_traffic.setup_streets(track, str(cfg.track), traf_seed, int(cfg.traffic.count), traffic_ids(int(cfg.traffic.count)))
		extra_cars = road_traffic.cars
	if _pursuit and track.map_id != "":
		tools = PursuitTools.new()
		add_child(tools)

	await _roads._bring_traffic()
	_roads._bring_hazards()
	_roads._bring_train()
	var chased := _roads._police_heat(p_event)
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
			track.smacks.knocked.connect(_roads._on_knocked)
			track.smacks.restored.connect(_roads._on_smacks_restored)
		if road_traffic != null:
			road_traffic.vehicle_knocked.connect(_roads._on_vehicle_knocked)
		if hazards != null:
			hazards.forklift_tipped.connect(_roads._on_forklift_tipped)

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
	juice.time_effects = not bool(ctx.get("ranked", false)) and net == null
	cam.juice = juice
	CarController.set_beam_fade(true)
	_slip.configure(Config.physics.get("slipstream", {}))

	hud = RaceHud.new()
	add_child(hud)
	if health_on:
		hud.tyre_set = Tyres.on(GameState.profile, player.car_id) if _keeps_car() else Tyres.default_set()
		hud.tyre_road = track.route_road
		cam.tyre_set = hud.tyre_set
		cam.tyre_road = hud.tyre_road
	hud.set_pursuit(_pursuit)
	hud.bind(player, track, rivals, _pursuit)
	hud.use_input(controls)
	speedbreaker.configure(Config.feedback.get("speedbreaker", {}))
	speedbreaker.reset()
	_speedbreaker_on = (ctx.get("kind", "") == "campaign") and not _free and not _scripted and not bool(ctx.get("ranked", false)) and not bool(ctx.get("daily", false))
	hud.set_speedbreaker(_speedbreaker_on, speedbreaker.meter, false)
	hud.pause_pressed.connect(toggle_pause)
	hud.apply_handedness(bool(Prefs.get_s("left_handed")))
	_apply_controls()
	hud.view_pressed.connect(next_view)
	hud.siren_pressed.connect(toggle_siren)
	hud.set_siren_button(player.police, false)
	hud.set_view(cam.view)
	hud.set_curve_arrow(_screens._has_curve_arrow())
	online_overlay = RaceOnlineOverlay.new()
	hud.add_child(online_overlay)
	online_overlay.configure(net != null, bool(Prefs.get_s("left_handed")))
	if net != null:
		online_overlay.taunt_triggered.connect(func(payload: Dictionary) -> void: net.send_taunt(payload))
		broadcast = OnlineBroadcast.new()
		add_child(broadcast)
		broadcast.setup(self)
		broadcast.finish_cutscene_done.connect(_on_finish_cutscene_done)
		broadcast.skip_to_summary.connect(_on_skip_broadcast_to_summary)
	Prefs.changed.connect(_on_pref_changed)
	_vfx_mgr = VisualFxManager.new()
	add_child(_vfx_mgr)
	_vfx_mgr.setup(self, track, player, _sun)

	overlay = DebugOverlay.new()
	add_child(overlay)
	overlay.car = player
	overlay.controls = controls
	overlay.visible = DebugOverlay.wanted()   # off by default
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
				_fx._impact_fx("bump", false)
			if bot_enabled:
				print("POLICE %.1f %s" % [race_time, text]))
	if chased > 0:
		await _roads._call_police(chased)
	if chased > 0 or _pursuit:
		pursuit_breakers = PursuitBreakers.new()
		add_child(pursuit_breakers)
		pursuit_breakers.setup(track)
		pursuit_breakers.triggered.connect(func(_idx: int, caught: int) -> void:
			hud.alert("PURSUIT BREAKER! %d unit%s down" % [caught, "" if caught == 1 else "s"] if caught > 0 else "PURSUIT BREAKER!", "gold", 2.4)
			_fx._impact_fx("bump", false)
			Haptics.pulse("hit"))
	if hunt or chase or chased > 0:
		police_radio = PoliceRadioPlayer.new()
		add_child(police_radio)
		police_radio.setup(self, "hunt" if hunt else ("chase" if chase else "chased"), _seed)
	if ctx.get("kind", "") == "lesson":
		lesson = LessonRun.new()
		add_child(lesson)
		lesson.setup(self, LessonRule.by_id(str(ctx.lesson)))
		lesson.completed.connect(_finish_lesson)
		hud.skip_pressed.connect(lesson.ask_skip)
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
	_fx._setup_feedback()
	_apply_time()
	if not (_free or _scripted or _pursuit or lesson != null):
		_screens._update_hud()   # the bar is filled in before the countdown
	_setup_weather()
	if not hold:
		begin()
	print("DRIFTLINE %s: track %s %.0f m, %d cars" % [mode_id, track.track_id, track.main.length, rivals.size() + 1])


# --- GDM-31 police and GDM-33 traffic in races ---------------------------------------------------------------------------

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
	if str(ctx.get("season", "")) != "":   # NET-08 4: the room draws it once
		return str(ctx.season)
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
	var again := skip_start_film
	skip_start_film = false
	if _pursuit and films_on() and not again and not rivals.is_empty():
		var p: Dictionary = PoliceRules.config().pursuit
		_play_chase_film(func(film: ChaseFilm) -> void:
			film.start(player, rivals, track.main if chase else rivals[0].ai.route, float(p.roll_police_mps), float(p.roll_suspect_mps)), _begin_countdown)
		return
	_begin_countdown()


# --- the chase films (pursuit start, takedown, arrest) ----------------------------------------------------------------

func films_on() -> bool:
	return hold and not bot_enabled and bool(Prefs.get_s("race_intros"))   # hold: main runs this race, with its screens


## Every car a chase film may have to hide.
func film_cars() -> Array[CarController]:
	var out := _all_cars()
	if police != null:
		out.append_array(police.cars)
	return out


## Stops the race and clears the screen for a chase film, then puts both back.
func film_stage(on: bool) -> void:
	hud.visible = not on
	overlay.visible = not on and DebugOverlay.wanted()
	if road_traffic != null:
		road_traffic.show_cars(not on)
	if on:
		speedbreaker.deactivate()
		if player != null and player.police:
			player.set_siren_ducked(true)
		_before_film = state
		state = State.FILM
		Engine.time_scale = 1.0
		return
	if player != null and player.police:
		player.set_siren_ducked(false)
	state = _before_film
	chase_film = null
	cam.apply_config(Config.physics.get("camera", {}))   # snaps behind the car
	cam.make_current()


func _play_chase_film(stage: Callable, then: Callable) -> void:
	chase_film = ChaseFilm.new(self)
	add_child(chase_film)
	chase_film.finished.connect(func() -> void: then.call(), CONNECT_ONE_SHOT)
	stage.call(chase_film)


## How a suspect's driver looks: always the same for the same one.
func _suspect_look(i: int) -> Dictionary:
	return DriverLook.checked({"skin": (i * 2 + 1) % 6, "hair": (i + 1) % 6, "hair_color": i % 4, "top": (i + 1) % 3, "top_color": (i * 3 + 2) % 8, "legs_color": i % 6})


## A suspect just went down: its takedown, and the arrest too when nobody is left. True while a film is on.
func _takedown_film(open: int) -> bool:
	for i in rivals.size():
		if not suspect_down(i) or _down_seen.has(i):
			continue
		_down_seen[i] = true
		_last_down = i
		if not films_on():
			continue
		var last := open == 0 if chase else _down_count() == rivals.size()
		_arrested = last
		var others: Array = []
		_play_chase_film(func(film: ChaseFilm) -> void:
			film.takedown(rivals[i], player, last, last, _suspect_look(i), false, others), func() -> void:
			if last:
				_finish_pursuit(true))
		return true
	return false


## The player's car is at no health with the police on it: the takedown and arrest, before the results. False when this
## was an ordinary wreck or films are off.
func _arrest_player() -> bool:
	if police == null or _pursuit or _scripted or not films_on():
		return false
	var hunter: CarController = null
	var near := INF
	for i in police.cars.size():
		if police.active(i) and police.cars[i].model.pos.distance_to(player.model.pos) < near:
			near = police.cars[i].model.pos.distance_to(player.model.pos)
			hunter = police.cars[i]
	if not ChaseScenes.taken_down(player.sim.last_hurt, near):
		return false
	_play_chase_film(func(film: ChaseFilm) -> void:
		film.takedown(player, hunter, true, true, DriverLook.checked(GameState.profile.driver_look), true), _wrecked)
	return true


## A chase with police ends rolling: no 3-2-1.
func _go() -> void:
	state = State.RACING
	if _pursuit and player != null and player.police:
		set_player_siren(true)
	player.frozen = false
	for c in rivals:
		c.frozen = false
	hud.banner("GO!", 0.8)
	AudioManager.sfx("countdown_go")
	_record(true)
	_records._radio("start")
	Telemetry.event("race_start", {"mode": mode_id, "track": track.track_id, "car": player.car_id, "tier": _tier, "quest": str(_quest.get("id", ""))})


# --- GDM-28 films before the race -----------------------------------------------------------------------------

## The film that belongs to this race when the story has none: "" for quests, trials and test drives.
func intro_film() -> String:
	if _free or _scripted or _duel or lesson != null or rivals.is_empty() or bool(ctx.get("ranked", false)):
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
	overlay.visible = DebugOverlay.wanted()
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
	_motion_blur = MotionBlur.new()
	add_child(_motion_blur)
	_apply_world()


func _apply_world() -> void:
	_sample = _look()
	var perf: Dictionary = Config.physics.get("perf", {})
	var p := EnvPreset.for_quality(_sample, perf)
	WorldEnv.apply(p, _world_env.environment, _sun)
	_haze.apply(bool(p.get("haze", false)), bool(perf.get("haze", false)))
	if _motion_blur != null and not bool(perf.get("fx_motion_blur", false)):
		_motion_blur.hide_now()
	if _vfx_mgr != null:
		_vfx_mgr.apply_from_perf(perf)
	if cam != null:
		cam.far = float(Config.physics.get("camera", {}).get("far", cam.far))
		cam.apply_dof(str(perf.get("fx_dof", "off")))
	if track != null:
		ViewRanges.update_far(track, float(perf.get("scenery_m", 500.0)))
	var traffic_m := float(perf.get("traffic_m", 330.0))
	for c: CarController in extra_cars:
		if is_instance_valid(c):
			c.set_draw_distance(traffic_m)
	if player != null:
		player.set_underglow_env(str(Prefs.get_s("quality")), _night_amount(), weather)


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
	if player != null:
		player.set_underglow_env(str(Prefs.get_s("quality")), _night_amount(), weather)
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
		AudioManager.set_rain(float(Weather.kind(_wx, weather).wet))
	else:
		AudioManager.set_rain(0.0)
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
	if road_traffic != null:
		cars.append_array(road_traffic.cars)
	for c in cars:
		c.warm_up(on)
	var smack_fx := track.get_node_or_null("SmackFx") as SmackFx
	if smack_fx != null:
		smack_fx.warm_up(on, player.position)
	if hazards != null:
		hazards.warm_up(on, player.position)
	_fx.warm_up(on, player.position)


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
	if track != null and track.horizon != null and not _picture:
		var hor_cam := get_viewport().get_camera_3d()
		if hor_cam != null:
			track.horizon.follow(hor_cam.global_position)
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
	var perf: Dictionary = Config.physics.get("perf", {})
	if _motion_blur != null:
		if state == State.RACING and not _picture and player != null:
			_motion_blur.update_speed(player.model.speed(), player.model.top_speed, bool(perf.get("fx_motion_blur", false)), dt)
		else:
			_motion_blur.hide_now()


func _car(i: int) -> CarController:
	return player if i == 0 else rivals[i - 1]


func _place_all() -> void:
	if _pursuit:
		_place_pursuit()
		return
	var main := track.main
	if net != null:
		track.player_slot = clampi(net.my_grid, 0, track.grid_slots.size() - 1)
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
	_roads._size_field()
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
	_stall_s.clear()
	_stall_s.resize(rivals.size())
	_stall_s.fill(0.0)
	away = 0.0
	last_seen = Vector2.INF
	progress.clear()
	finish_time.clear()
	time_left = float(cfg.get("time_limit_s", 150.0))
	if hunt:
		if _hunt_seed == 0:
			_hunt_seed = int(Config.ai.get("seed", 1)) if bot_enabled else randi() | 1
		player.sim.free_roam = true
		for i in rivals.size():
			var way := SuspectRoute.new()
			way.setup(track.map_def, _hunt_seed + i)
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
	_roads._size_field()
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
	if _pursuit:   # both cars are already moving
		var p: Dictionary = PoliceRules.config().pursuit
		for c: CarController in _all_cars():
			var speed := float(p.roll_police_mps if c == player else p.roll_suspect_mps)
			c.model.vel = Vector2(sin(c.model.heading), -cos(c.model.heading)) * speed
		if controls:
			controls.set_centre()
		_go()
		return
	state = State.COUNTDOWN
	countdown = float(Config.modes.get("countdown_s", 3.0))
	_last_count = -1
	player.frozen = true
	for c in rivals:
		c.frozen = true
	if net != null and broadcast != null and not bot_enabled:
		broadcast.start_pre_race()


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
	var real_dt := dt / maxf(Engine.time_scale, 0.05)
	juice.reduced_motion = UiTheme.reduced_motion
	juice.tick(real_dt)
	if state == State.RACING and _speedbreaker_on and player != null:
		if controls != null and controls.consume_speedbreaker():
			speedbreaker.toggle()
		speedbreaker.tick(real_dt, player.model.speed(), player.model.top_speed, player.model.drifting)
		hud.set_speedbreaker(true, speedbreaker.meter, speedbreaker.active)
	else:
		speedbreaker.deactivate()
		speedbreaker.blend = move_toward(speedbreaker.blend, 0.0, real_dt / maxf(speedbreaker.blend_s, 0.01))
		if hud != null:
			hud.set_speedbreaker(_speedbreaker_on, speedbreaker.meter, false)
	AudioManager.set_slowmo(speedbreaker.blend if state == State.RACING else 0.0)
	Engine.time_scale = minf(juice.time_scale(), speedbreaker.time_scale()) if state == State.RACING else 1.0
	if state == State.RACING and juice.hitstop_active():
		return
	_tick_car_view()
	match state:
		State.COUNTDOWN:
			controls.consume_boost()
			controls.consume_lights()
			countdown = net.countdown_s() if net != null else countdown - dt
			if broadcast != null:
				broadcast.tick(real_dt, countdown)
			var n := ceili(countdown)
			if n != _last_count and n > 0 and (net == null or n <= 5):
				_last_count = n
				if broadcast == null or broadcast.mode == OnlineBroadcast.Mode.OFF:
					hud.show_big(str(n))
				AudioManager.sfx("countdown_tick")
			if countdown <= 0.0:
				if broadcast != null:
					broadcast.stop()
				if controls:
					controls.set_centre()   # tilt: the way the phone is held now is straight ahead
				_go()
		State.RACING:
			_tick_racing(dt)
			if broadcast != null and broadcast.mode != OnlineBroadcast.Mode.OFF:
				broadcast.tick(real_dt, 0.0)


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
	race_time = net.race_s() if net != null and not net.finished else race_time + dt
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
	elif net != null and net.finished:
		# Post-finish auto-stop: smoothly brake to a full stop after crossing the finish line
		player.tick_player(0.0, false, false, dt, true)
		var spd := player.model.speed()
		if spd < 1.0:
			player.model.vel = Vector2.ZERO
		else:
			player.model.vel = player.model.vel.move_toward(Vector2.ZERO, 22.0 * dt)
	else:
		input_steer = clampf(controls.poll(dt) * speedbreaker.steer_mult(), -1.0, 1.0)   # already in the 127 steps a recording holds (SYS-08)
		input_handbrake = controls.handbrake
		input_boost = controls.consume_boost()
		input_brake = controls.brake
		player.tick_player(input_steer, input_handbrake, input_boost, dt, input_brake)
	if player.sim.surface_name == "dirt":
		_dirt_points += player.sim.last_points
	_fx._feedback(dt)
	if player.sim.is_out() and state == State.RACING and _out_t == 0.0 and _arrest_player():
		return   # the takedown film replaces the roll to a stop
	if player.sim.is_out() and state == State.RACING:
		if player.police and player.siren_on:
			set_player_siren(false)
		_out_t += dt
		if _out_t >= float(CarHealth.config().out_results_after_s):
			_wrecked()
			return
	_tick_immobilize_and_crashes()
	if train != null:
		_roads._tick_train()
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
			_records._radio_at(_rule.time / maxf(float(_rule.params.get("time_limit_s", 120.0)), 1.0))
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
		if lesson != null and state == State.RACING:
			lesson.tick(dt)
			if state != State.RACING:
				return
	_car_collisions()
	if pursuit_breakers != null:
		pursuit_breakers.tick(dt, player.sim, police, rivals, road_traffic)
	if police != null:
		var avoid_pts: Array[Dictionary] = []
		if pursuit_breakers != null:
			avoid_pts.append_array(pursuit_breakers.avoid_points())
		if road_traffic != null:
			avoid_pts.append_array(road_traffic.cargo_avoid_points())
		police.set_avoid_points(avoid_pts)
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
	if _hud_acc >= 0.1 and state == State.RACING and lesson == null:
		_hud_acc = 0.0
		_screens._update_hud()
		if online_overlay != null:
			if net != null and net.client != null:
				online_overlay.set_ping(net.client.rtt_ms)
			var rnames: Array[String] = []
			for i in rivals.size():
				rnames.append(net.rival_name(i) if net != null else ("Rival %d" % (i + 1)))
			online_overlay.update_opponents(player, rivals, rnames)


func show_online_taunt(sender_name: String, dist_label: String, glyph: String, text: String, sfx_id: String) -> void:
	if online_overlay != null:
		online_overlay.show_taunt(sender_name, dist_label, glyph, text)
	if not bool(Prefs.get_s("mute_taunts")) and sfx_id != "":
		AudioManager.sfx(sfx_id, 1.15)


## NET-04 the player crossed the line: smoothly brake the car to a full stop, play the finish cutscene,
## then switch to live broadcast spectating (if others are still racing) or straight to official results.
func _net_finished() -> void:
	net.finished = true
	player.sim.scorer.break_chain()
	if not net.results.is_empty():
		_pending_net_results = net.results
	if broadcast != null and not bot_enabled:
		broadcast.start_finish_cutscene(_place_of_player(), finish_time[0] if finish_time[0] < INF else race_time)
	else:
		hud.banner("FINISHED", 2.0)
		hud.show_hint("Braking to stop • Waiting for other drivers")
		if not net.results.is_empty():
			net_results(net.results)


func _on_finish_cutscene_done() -> void:
	if state == State.FINISHED or net == null:
		return
	var res := _pending_net_results if not _pending_net_results.is_empty() else net.results
	if not res.is_empty():
		if broadcast != null:
			broadcast.stop()
		NetResults.show(self, res)
	elif broadcast != null:
		broadcast.start_spectate()


func _on_skip_broadcast_to_summary() -> void:
	if state == State.FINISHED or net == null:
		return
	if broadcast != null:
		broadcast.stop()
	var res := _pending_net_results if not _pending_net_results.is_empty() else net.results
	if not res.is_empty():
		NetResults.show(self, res)
	else:
		NetResults.show_provisional(self)


## The room's order arrived (NET-04 4): the results screen, once, paid once.
func net_results(r: Dictionary) -> void:
	if state == State.FINISHED or net == null:
		return
	if broadcast != null and broadcast.mode == OnlineBroadcast.Mode.FINISH_CUTSCENE:
		_pending_net_results = r
		return
	if broadcast != null:
		broadcast.stop()
	NetResults.show(self, r)


## The player's car is at no health: the race is over and lost.
func _wrecked() -> void:
	if lesson != null:
		_out_t = 0.0
		lesson.recover()
	elif _scripted:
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
	if bot_enabled or ctx.get("ranked", false) or str(_quest.get("id", "")) == "tutorial" or lesson != null or hud.alert_busy():
		return
	var id := Tips.race_due(GameState.profile, {"t": race_time, "health": player.sim.health.health if health_on else 100.0,
		"gutter": player.sim.gutter.active >= 0, "blind": _can_blind and lamps_lit, "tyres": health_on})
	if id != "":
		hud.alert(Tips.take(GameState.profile, id), "blue", 4.0)


## True while rival `i` has the player in view (GDM-15).
func rival_sees(i: int) -> bool:
	return _field_live and i + 1 < _field.count and _field.sees(i + 1, 0, rivals[i].ai.craft.side_len_m)


## The rivals that get a label over the road now (RaceHud.pick_tags).
func _rival_pick() -> Dictionary:
	var gaps: Array[float] = []
	var sees: Array[bool] = []
	var lamps := _can_blind and lamps_lit
	for i in rivals.size():
		var live := _field_live and i + 1 < _field.count
		gaps.append(_field.gap(0, i + 1) if live else player.model.pos.distance_to(rivals[i].model.pos))
		sees.append(live and lamps and _field.sees(i + 1, 0, rivals[i].ai.craft.side_len_m))
	return RaceHud.pick_tags(gaps, sees, float(Rivals.config().tag_range_m), float(Config.ai.get("night", {}).get("tag_range_m", 20.0)) if lamps else 0.0)


## GDM-15: "Sees you" / "Lost you" on the label of the rival that sees the player, else of the nearest one ahead.
func _tick_sight() -> void:
	var best: int = _rival_pick().sight
	if best >= 0:
		var at := rivals[best].global_position + Vector3(0.0, float(Config.feedback.get("headlights", {}).get("tag_height_m", 2.8)), 0.0)
		if not cam.is_position_behind(at):
			var state := RaceHud.SIGHT_SEES if _field.sees(best + 1, 0, rivals[best].ai.craft.side_len_m) else RaceHud.SIGHT_LOST
			hud.set_sight(state, cam.unproject_position(at), rivals[best].tag_text(), best == _card_i)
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


## GDM-27: the nearest rival ahead shows its driver and type on the HUD for card_s, a Nervous one as long as it feels the
## pressure. After that only the name. The HUD draws every label over a rival, so the cars' own name tags stay off.
func _tick_rival_card() -> void:
	var best := -1
	if state == State.RACING:
		best = _rival_pick().card
	if best >= 0 and not rivals[best].tag_shown():
		best = -1
	if best != _card_i:
		_card_i = best
		_card_s = 0.0
	_card_s += get_physics_process_delta_time()
	for c in rivals:
		c.tag_on_hud = true
	if best < 0:
		hud.set_rival({}, 0.0, Vector2.ZERO)
		return
	var who: Dictionary = _cast[best] if best < _cast.size() else {}
	if str(who.get("name", "")) != rivals[best].driver_name or who.is_empty():
		who = {"id": str(best), "name": rivals[best].tag_text()}
	hud.set_rival(who, rivals[best].ai.pressure if rivals[best].ai.feels_pressure else -1.0, cam.unproject_position(rivals[best].tag_point()),
		_card_s > float(Rivals.config().card_s) and rivals[best].ai.pressure < 0.05)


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
	hud.set_edges(juice.sling, juice.dark, speedbreaker.blend)


# --- Circuit / Sprint ---------------------------------------------------------

func _tick_field(dt: float) -> void:
	_field_live = true
	_field.lamps = lamps_lit
	_field.set_lights(0, lights_on or lit_up, dt)
	for i in rivals.size() + 1:
		var sim := _car(i).sim
		_field.set_car(i, track.main, sim.model.pos, sim.main_idx, sim.model.speed())


func _tick_race(dt: float) -> void:
	_tick_field(dt)
	_roads._tick_guests(dt)
	if net != null:
		net.pose(dt)
	for i in rivals.size():
		if net != null and not net.drives(i):
			continue   # another phone steers it; net.pose() shows it
		rivals[i].ai.race_frac = progress[i + 1].unwrapped / maxf(track.main.length * (_laps if track.closed else 1), 1.0)
		rivals[i].tick_ai(progress[i + 1].unwrapped - progress[0].unwrapped, dt)
	_tick_sight()
	var main := track.main
	for i in progress.size():
		if net != null and i > 0 and not net.drives(i - 1):
			continue   # its laps and place come from its own phone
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
	if net != null:
		net.send()
	if _lap_armed and track.closed:
		ghost.tick(dt, player.model.pos, player.model.heading)
		_update_ghost()
	# Wrong-way warning after ~1 s driving against the race direction (never in free-roam, drifts, spins, or post-crash reverse).
	var m := player.model
	var psim := player.sim
	var has_dir := not _free and not hunt and not _scripted and main != null and main.count > 0
	var tangent := main.tangents[clampi(psim.main_idx, 0, main.count - 1)] if has_dir else Vector2.UP
	var spinning := m._spun or m.oversteer_warn > 0.5 or psim.stun_t > 0.0 or psim.immobilize_t > 0.0
	var reversing := input_brake or psim.braking
	if RaceProgress.is_wrong_way(m.vel, m.heading, tangent, m.drifting, m.slip_deg(), spinning, reversing, psim._since_hit, has_dir):
		wrong_way += dt
		if wrong_way >= 1.0:
			hud.banner("WRONG WAY", 0.35, UiTheme.RED_TEXT)
	else:
		if wrong_way > 0.0 and (not has_dir or RaceProgress.turned_right_way(m.vel, m.heading, tangent)):
			hud.clear_wrong_way()
		wrong_way = 0.0


func _player_event(ev: String) -> void:
	if state != State.RACING or lesson != null and ev != "missed":   # a lesson has no laps to count
		return
	var rp := progress[0]
	if net != null and not net.finished:
		net.on_event(ev)
	# the last stretch: the last lap, or on one long lap or run the last checkpoints
	var from_cp := rp.cps.size() if rp.cps.size() <= 8 else ceili(rp.cps.size() * 0.6)
	if ev in ["checkpoint", "lap"] and (rp.laps_done == _laps - 1 and ev == "lap" if track.closed and _laps > 1 else rp.next_cp == from_cp):
		_was_last = progress.size() > 1 and _place_of_player() == progress.size()
		_records._radio("final")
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
				if net != null:
					_net_finished()
				else:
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
	if player != null:
		player.model.vel = Vector2.ZERO
		if player.police:
			player.stop_siren_audio()
	state = State.FINISHED
	player.sim.scorer.break_chain()   # bank pending drift points
	var place := _place_of_player()
	if _rec != null:   # the last picture and the result, for the replay
		_record(true)
		_rec.note(race_time, RaceRecording.N_FINISH, 0, place)
	if _duel:   # Tier King Duel: beating the boss clears the quest (no race payout)
		_quest_place = place
		_finish_quest(place == 1, "", ["You finished %s." % RaceScreens._ord(place)], 0)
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
	var grudge_dd := _records._remember_race()   # before the result is recorded, which saves
	var rec := _records._record_result({"kind": "duel" if ctx.has("who") else "race", "place": place, "field": progress.size(), "time_s": finish_time[0] if finish_time[0] < INF else 0.0, "best_lap_s": best_lap if best_lap < INF else 0.0,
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
	var data := _payout_data(res, info).merged({"title": "%s of %d" % [RaceScreens._ord(place), progress.size()], "place": place,
		"header": "%s, %s, Tier %s" % [track.display_name, _mode_name(), _tier],
		"stars": ResultsCalc.stars(place, _tier, Config.economy), "score": int(banked), "board": _board_rows(),
		"stats": [{"label": "Time", "value": finish_time[0], "kind": "time"}, {"label": "Drift", "value": int(banked), "kind": "points"}, {"label": "Best speed", "value": player.sim.best_speed * 3.6, "kind": "speed"}],
		"clean": clean, "clean_dd": int(res.clean_dd), "level_before": lv0, "xp_before": xp0, "xp_after": int(res.xp) if bot_enabled else GameState.profile.xp})
	if Weather.bonus(_wx, weather) > 0.0:
		data["weather"] = {"name": str(Weather.kind(_wx, weather).name), "pct": Weather.bonus(_wx, weather), "dd": int(res.weather_dd), "earned": Weather.bonus(_wx, weather, place) > 0.0}
	_records._add_story(data, rec)
	if police_radio != null:
		police_radio.say_end("c_end")
	_screens._show_results("%s of %d" % [RaceScreens._ord(place), progress.size()], lines, data)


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
	_screens._update_hud()
	_begin_countdown()


func _finish_touge(end: Dictionary) -> void:
	_event_done()
	var won: bool = end.won
	var banked := player.sim.scorer.banked
	var lv0: int = 1 if bot_enabled else GameState.profile.level
	var xp0: int = 0 if bot_enabled else GameState.profile.xp
	var k := 0 if won else 1
	var res := _award({"mode": mode_id, "track": track.track_id if ctx.has("event_id") else str(cfg.event), "tier": _tier, "points": banked, "purse_share": cfg.pay[k], "xp_share": cfg.xp[k], "won": won})
	var rec := _records._record_result({"kind": "duel", "place": k + 1, "field": 2, "time_s": race_time, "clean": ResultsCalc.is_clean(player.sim.wall_hits, player.sim.car_bumps)})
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
		"header": "%s, Touge duel, Tier %s" % [track.display_name, _tier], "again": "Rematch", "pay_label": "Duel won" if won else "Duel lost",
		"stats": [{"label": "Drift", "value": int(banked), "kind": "points"}, {"label": "Best speed", "value": player.sim.best_speed * 3.6, "kind": "speed"}],
		"level_before": lv0, "xp_before": xp0, "xp_after": int(res.xp) if bot_enabled else GameState.profile.xp})
	_records._add_story(data, rec)
	var lines: Array[String] = []
	lines.assign(rows.map(func(r: Array) -> String: return "%s: %s" % [r[0], r[1]]))
	_screens._show_results(data.title, lines, data)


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
	var rec := _records._record_result({"kind": "tandem", "place": 1 if n > 0 else 2, "field": 1, "points": points, "medal": medal})
	var who := _tandem.lead_name()
	var title := "%s MEDAL" % medal.to_upper() if n > 0 else "No medal"
	var rows: Array = [["Tandem with %s" % who, UiWidgets._num(points), n > 0]]
	for i in (cfg.medals as Array).size():
		rows.append([["Bronze", "Silver", "Gold"][i], UiWidgets._num(int(cfg.medals[i])), points >= int(cfg.medals[i])])
	var info: Array[String] = []
	var data := _payout_data(res, info).merged({"title": title, "place": 0, "stars": -1, "score": points, "board": [], "rows": rows,
		"header": "%s, Tandem drift, Tier %s" % [track.display_name, _tier], "again": "Again", "pay_label": "Tandem",
		"stats": [{"label": "Score", "value": points, "kind": "points"}, {"label": "Best", "value": maxi(best, points), "kind": "points"}],
		"level_before": lv0, "xp_before": xp0, "xp_after": int(res.xp) if bot_enabled else GameState.profile.xp})
	_records._add_story(data, rec)
	var lines: Array[String] = ["SCORE  %d" % points]
	_screens._show_results(title, lines, data)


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
	var rec := _records._record_result({"kind": "highway", "place": 1 if n > 0 else 2, "field": 1}.merged(rule.report(), true))
	var rows: Array = [["Best" if score <= best else "New best", UiWidgets._num(maxi(score, best)), score >= best],
		["Near misses", str(s.misses), s.misses > 0], ["Cars touched", str(s.hits), s.hits == 0]]
	if n < 3:
		rows.push_front(["Next medal: %s" % HighwayScore.MEDALS[n + 1], UiWidgets._num(int(hw.medals[_tier][n])), false])
	var info: Array[String] = []
	var data := _payout_data(res, info).merged({"title": "%s medal" % rule.medal.capitalize() if n > 0 else "Time is up", "place": 0, "stars": n, "score": score, "board": [], "rows": rows,
		"header": "%s, Highway run, Tier %s" % [track.display_name, _tier], "pay_label": "Medal",
		"stats": [{"label": "Score", "value": score, "kind": "points"}, {"label": "Distance", "text": "%.1f km" % (s.distance / 1000.0)}, {"label": "Best speed", "value": player.sim.best_speed * 3.6, "kind": "speed"}],
		"level_before": lv0, "xp_before": xp0, "xp_after": int(res.xp) if bot_enabled else GameState.profile.xp})
	_records._add_story(data, rec)
	var lines: Array[String] = []
	lines.assign(rows.map(func(r: Array) -> String: return "%s: %s" % [r[0], r[1]]))
	_screens._show_results(data.title, lines, data)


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
	if net != null:   # online: every car is the same equal Sport spec
		return Ruleset.spec_car(Config.car(car_id), Config.parts)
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
		AudioManager.sfx("spike_hit")
		hud.alert("Your own spikes: TIRES SPIKED!", "red", 2.0)
		_on_player_spiked()
	_fx._impact_fx("hit", false)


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
		_roads._tick_traffic(dt)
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
		elif _suspect_stalled(i, sus.model.speed(), dt, float(p.get("stall_s", 8.0))):
			gone[i] = true   # stuck for good: he is out of the chase (not taken down), so the race can end
			continue
		open += int(not suspect_down(i))
	if _takedown_film(open):
		return
	var target := maxi(tools.target() if tools != null else 0, 0)
	var at := rivals[target].model.pos
	hud.set_suspect(rivals[target], not suspect_out(target))
	if chase:
		if open == 0 or race_time >= float(p.get("chase_max_s", 600.0)):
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


## A racing suspect that has not moved for `limit` seconds (a wreck on the road, a spot the driver cannot leave).
func _suspect_stalled(i: int, speed: float, dt: float, limit: float) -> bool:
	if race_time < 10.0 or speed > 1.0:
		_stall_s[i] = 0.0
		return false
	_stall_s[i] += dt
	return _stall_s[i] >= limit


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
	# some went down and the rest got away: one arrest, for the last one taken down
	if busted and chase and _last_down >= 0 and not _arrested and films_on() and not player.sim.is_out():
		_arrested = true
		_play_chase_film(func(film: ChaseFilm) -> void:
			film.arrest(rivals[_last_down], _suspect_look(_last_down)), _finish_pursuit.bind(true))
		return
	state = State.FINISHED
	_event_done()
	player.sim.scorer.break_chain()
	var lv0: int = 1 if bot_enabled else GameState.profile.level
	var xp_before: int = 0 if bot_enabled else GameState.profile.xp
	var res := _award({"mode": "pursuit", "track": track.track_id, "tier": _tier, "busted": busted, "points": 0.0})
	var caught := _down_count()
	var rec := _records._record_result({"kind": "pursuit", "place": 1 if busted else 2, "busted": caught, "suspects": rivals.size(), "time_left_s": maxf(time_left, 0.0)})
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
	_records._add_story(data, rec)
	if police_radio != null:
		police_radio.say_end("p_win" if busted else "p_escape")
	_screens._show_results(title, lines, data)


# --- HUD / results ------------------------------------------------------------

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
	if _step.wants_30():   # no popup: Settings warns when 60 is picked
		_slow_60 = true
		GameState.profile.settings["slow_at_60"] = true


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
		if c.police and c.siren_on:
			flags |= RaceRecording.SIREN
		_rec.set_car(i, c.model.pos, c.model.heading, c.sim.steer, flags)
	var air := _chopper()
	if air != null and air.visible:
		_rec.add_air(race_time, air.position, air.target, air.lit)
	_note_race()


## What the replay's commentator and cameras need and the poses do not say.
func _note_race() -> void:
	for i in _rec_cars.size():
		var sim := _rec_cars[i].sim
		if sim.is_out():
			_rec.note(race_time, RaceRecording.N_OUT, i, 1.0)
		if i == 0:
			if sim.air.airborne:
				_rec.note(race_time, RaceRecording.N_JUMP, 0, floorf(race_time))
			if sim.scorer.combo >= 3:
				_rec.note(race_time, RaceRecording.N_COMBO, 0, sim.scorer.combo)
	if progress.is_empty() or progress.size() != rivals.size() + 1 or _touge != null or _pursuit:
		return
	if track.closed and progress[0].laps_done > 0:
		_rec.note(race_time, RaceRecording.N_LAP, 0, progress[0].laps_done)
	if _tandem != null or rivals.is_empty():
		return
	_rec.note(race_time, RaceRecording.N_PLACE, 0, _place_of_player())
	for i in range(1, progress.size()):
		var ahead := progress[0].unwrapped - progress[i].unwrapped
		if finish_time[i] < INF:
			_rec.note(race_time, RaceRecording.N_FINISH, i, _rank_of_finisher(i))
		elif absf(ahead) > 1.0:   # side by side is neither
			_rec.note(race_time, RaceRecording.N_AHEAD, i, signf(ahead))


func _rank_of_finisher(i: int) -> int:
	var rank := 1
	for j in progress.size():
		if j != i and finish_time[j] < finish_time[i]:
			rank += 1
	return rank


## Hides Results and the HUD and plays the recording on the loaded track with the same cars.
func open_replay() -> void:
	if _replay != null or _picture or _rec == null or _rec.count < 2:
		return
	get_viewport().disable_3d = false
	_results.visible = false
	hud.visible = false
	if police_radio != null:
		police_radio._end_playing = false
		police_radio.stop()
	overlay.visible = false
	if _ghost_mesh:
		_ghost_mesh.visible = false
	_rec.info = {"laps": _laps if track.closed else 0, "field": rivals.size() + 1, "car": player.car_id,
		"rivals": rivals.map(func(c: CarController) -> String: return RaceRecords.driver_id(c.driver_name))}
	_replay = ReplayPlayer.new()
	_replay.murky = weather != "clear"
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
		_records._finish_story_job(success, medal)
		return
	if _rule is TimeTrialRule:
		_records._finish_trial()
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
	var rec := {"kind": "duel" if _duel else "quest", "place": _quest_place if _duel else (1 if success else 2), "field": progress.size() if _duel else 1, "medal": medal, "time_left_s": _records._job_time_left()}
	if _duel:
		rec["clean"] = ResultsCalc.is_clean(player.sim.wall_hits, player.sim.car_bumps)
	_records._record_result(rec.merged(_rule.report() if _rule != null else {}, true))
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
	_screens._show_results(str(_quest.title), lines)


# --- SYS-07 one RaceResult per finished event, GDM-22 story, GDM-18 time trial ----------------------------------------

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
	var node := CarModels.instance_for(car_id, Config.car_models, null, {}, Color.TRANSPARENT, Liveries.dressed(GameState.profile, car_id, DecalSet.on(GameState.profile, car_id)) if own else [])
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(UiTheme.BOOST_TEXT, 0.34)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var art := m.duplicate() as StandardMaterial3D   # decals keep their shapes
	art.albedo_texture = load("res://assets/decals/atlas.png")
	art.albedo_color = Color(UiTheme.BOOST_TEXT, 0.5)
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


# --- pause (HUD button, Android back) ---------------------------------------------------

## Android back during a race: closes settings over the pause menu first, otherwise pauses or resumes.
func go_back() -> void:
	if _replay != null:
		if not _replay.step_back():
			close_replay()
		return
	if lesson != null and lesson.card != null:   # GOT IT is the way on
		return
	if chase_film != null and _pause_menu == null:   # GDM-28 rule 6: Back does what SKIP does
		chase_film.skip()
		return
	if _pause_menu and _pause_menu.close_settings():
		return
	toggle_pause()


func toggle_pause_off() -> void:
	if _pause_menu:
		_resume()


## The app went to the background (a call, the home button): a race or its countdown waits under the pause menu.
func pause_for_focus_loss() -> void:
	if _replay != null:   # the finished race's replay (and its commentator) stands still too
		if _replay.playing:
			_replay.set_playing(false)
		return
	if net != null:
		return   # NET-04 6: an online race never waits; the car goes on and the room hears from us
	if _running and state != State.FINISHED and _pause_menu == null and not get_tree().paused:
		toggle_pause()


func toggle_pause() -> void:
	if state == State.FINISHED:
		return
	if net != null:   # no pause online: the race goes on under the question
		ConfirmPrompt.ask(self, "Leave the race?", "You earn nothing for it. The others race on.", "Leave", "Keep driving",
			func() -> void:
				net.leave()
				request_menu.emit())
		return
	if _pause_menu:
		_resume()
	else:
		get_tree().paused = true
		_pause_from = Time.get_ticks_msec()
		AudioManager.set_race_paused(true)
		if player != null and player.police:
			player.stop_siren_audio()
		_pause_menu = PauseMenu.new()
		_pause_menu.track = track
		_pause_menu.player = player
		_pause_menu.rivals = rivals
		_pause_menu.suspects = _pursuit
		_pause_menu.target = _screens._next_rival() if not _pursuit and progress.size() > 1 else null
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
	elif lesson != null:
		title = "Leave the lesson?"
		text = "You go on with this lesson next time."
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
		text = "You miss the %d Drift Dollars for finishing. You still get the parts package, and every event is open." % int(rw.dd)
	var was := AudioManager.is_race_paused()
	AudioManager.set_race_paused(true)
	ConfirmPrompt.ask(self, "Skip the tutorial?", text, "Skip it", "Keep learning", (_rule as TutorialRule).skip).closed.connect(
		func(_accepted: bool) -> void: AudioManager.set_race_paused(was))


func _resume() -> void:
	AudioManager.set_race_paused(false)
	if player != null and player.police and player.siren_on and state == State.RACING and not player.sim.is_out():
		player.set_siren(true, true)
	get_tree().paused = false
	paused_ms += Time.get_ticks_msec() - _pause_from
	if _pause_menu:
		_pause_menu.queue_free()
		_pause_menu = null


func toggle_siren() -> void:
	if player == null or not player.police or state == State.FINISHED or player.sim.is_out():
		return
	set_player_siren(not player.siren_on)


func set_player_siren(on: bool) -> void:
	if player == null or not player.police:
		return
	var active := on and state != State.FINISHED and not player.sim.is_out()
	player.set_siren(active, active and not AudioManager.is_race_paused())
	if hud != null:
		hud.set_siren_button(true, active)


func _on_player_spiked() -> void:
	if player == null or state != State.RACING:
		return
	_fx._impact_fx("hit", false)
	if net != null or bot_enabled or chase_film != null:
		hud.show_immobilized("TIRES SPIKED", player.sim.immobilize_t)
		return
	_play_chase_film(func(film: ChaseFilm) -> void:
		film.spike_hit(player),
		func() -> void:
			hud.show_immobilized("TIRES SPIKED", player.sim.immobilize_t))


func _tick_immobilize_and_crashes() -> void:
	if player == null or state != State.RACING:
		return
	var psim := player.sim
	if psim.major_crash_pending:
		psim.major_crash_pending = false
		var hit_pos := psim.major_crash_pos
		if net != null or bot_enabled or chase_film != null:
			# Online / bot: skip cutscene and race pause; apply 3 s immobilization directly.
			psim.start_immobilize(3.0, "crash")
			hud.show_immobilized("CAR IMMOBILIZED", psim.immobilize_t)
		else:
			_play_chase_film(func(film: ChaseFilm) -> void:
				film.major_crash(player, hit_pos),
				func() -> void:
					psim.respawn_to_road()
					player.place({"pos": psim.model.pos, "heading": psim.model.heading})
					psim.start_immobilize(3.0, "crash")
					hud.show_immobilized("CAR IMMOBILIZED", psim.immobilize_t))
		return
	if psim.immobilize_t > 0.0:
		var title := "TIRES SPIKED" if psim.immobilize_kind == "spikes" else "CAR IMMOBILIZED"
		hud.show_immobilized(title, psim.immobilize_t)
	else:
		hud.show_immobilized("", 0.0)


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
			overlay.visible = DebugOverlay.wanted()
		"camera_view":
			cam.set_view(str(Prefs.get_s("camera_view")))
			hud.set_view(cam.view)
		"curve_arrow":
			hud.set_curve_arrow(_screens._has_curve_arrow())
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
	lesson_done = not skipped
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
		lines.append("You can steer, drift with Slide and fire nitro.")
		lines.append("")
		lines.append("Next: three short lessons, gutters, blind attack and the police.")
	if skipped and r.granted:
		lines.append("REWARD: %d Parts Package" % r.packages)
	_screens._show_results("Tutorial skipped" if skipped else "Tutorial complete", lines)


## A driving lesson is over: it is marked as done, and the last one pays the course reward. SKIP marks all of them.
func _finish_lesson(skipped: bool) -> void:
	if state == State.FINISHED:
		return
	state = State.FINISHED
	lesson_done = not skipped
	var p := Profile.new_game(1) if bot_enabled else GameState.profile   # bot runs never touch the save
	for id: String in (LessonRule.ids() if skipped else [str(ctx.lesson)]):
		Story.mark(p, Ftue.lesson_mark(id))
	var lines: Array[String] = []
	lines.append("You skipped the lessons." if skipped else "%s: done." % str(lesson.lesson.name))
	if Ftue.next_lesson(p, LessonRule.ids()) == "":
		var r := Ftue.finish_course(p, Config.tutorial, skipped)
		if r.granted:
			if int(r.dd) > 0:
				lines.append("REWARD: +%d Drift Dollars" % r.dd)
			lines.append("REWARD: %d Parts Package" % r.packages)
	if not bot_enabled:
		GameState.save()
		Telemetry.event("lesson_done", {"lesson": str(ctx.lesson), "skipped": skipped})
	hud.show_hint("")
	_screens._show_results("Lessons skipped" if skipped else "Lesson complete", lines)


# --- SYS-05 audio / haptics / VFX hooks -----------------------------------------------------

## Car-to-car contact between the player and every AI car, and between the AI cars themselves (CarCollision).
func _car_collisions() -> void:
	if rivals.is_empty() and police == null or state != State.RACING or _respawning:
		return
	if net != null and (not net.contact or race_time < 3.0):   # NET-03 6: contact is off online unless the room turns it on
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
		var closing := maxf(one.sim.last_closing, two.sim.last_closing)
		if police != null:
			police.touched(_bumped[k], _bumped[k + 1], closing)
		if tools != null and _bumped[k] == 0:
			tools.slammed(_bumped[k + 1] - 1, (before[0] - before[_bumped[k + 1]]).length())
		# white sparks, paint flash and wobble on BOTH cars (also AI against AI); the rival's name tag flashes
		var white := Color.html(str(Config.feedback.get("sparks", {}).get("bump", "#FFFFFF")))
		var tiers: Dictionary = Config.feedback.get("crash_tiers", {})
		var tier_id := RaceFeedback.tier_for(closing, tiers)
		var sparks_n := int(tiers.get(tier_id, {}).get("sparks", 9))
		var sep := two.sim.model.pos - one.sim.model.pos
		var dir_ab := sep.normalized() if sep.length_squared() > 0.0001 else Vector2.RIGHT
		one.spark_burst(white, sparks_n)
		one.contact_flash()
		one.wobble_hit(dir_ab, closing)
		two.spark_burst(white, sparks_n)
		two.contact_flash()
		two.wobble_hit(-dir_ab, closing)
		if one == player or two == player:
			_fx._hit_at = (one.position + two.position) * 0.5
			_fx._hit_paint = (two if one == player else one).paint_color()
			_fx._hit_has_meta = true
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


func _bring_hazards() -> void:
	_roads._bring_hazards()


func mark(h: RoadHazard) -> void:
	_roads.mark(h)


func mark_gone(h: RoadHazard) -> void:
	_roads.mark_gone(h)


func _impact_fx(ev: String, graze: bool, closing: float = -1.0, at: Vector3 = Vector3.ZERO, vel: Vector2 = Vector2.ZERO, paint: Color = Color(0.7, 0.7, 0.7), horn: String = "") -> void:
	_fx._impact_fx(ev, graze, closing, at, vel, paint, horn)


func _show_results(title: String, lines: Array[String], data: Dictionary = {}) -> void:
	_screens._show_results(title, lines, data)
