extends Node
## Flow: hub (UI-13) -> (Events | Garage | Shop | Quest board | Settings) -> RaceDirector -> results.
## Short fade transitions (<= 220 ms) between screens; Android back button handled per screen.
## Launch directly for testing:
##   godot --path . -- mode=circuit|sprint|pursuit [car=<id>] [bot=1] | garage=1 | shop=1 | quests=1 | quest=<id> | settings=1 | events=1

var _hub: HubScreen
var _return_tab := "race"   # the room a screen opened from, and returns to
var _hub_drive := false     # the drive was started from a room, so it ends there (UI-15)
var _garage: CarSelect
var _shop: ShopScreen
var _quests: QuestBoard
var _events: EventSelect
var _settings: SettingsScreen
var _director: RaceDirector
var _screen := ""
var _mode := ""
var _car := -1
var _event: Dictionary = {}
var _fade: ColorRect
var _busy := false
var _loading: LoadingScreen   # up while a race is being built
var _splash: SplashScreen
var _hold_music := false   # the splash starts the menu music when its wordmark lands


func _ready() -> void:
	get_tree().set_auto_accept_quit(true)
	var fade_layer := CanvasLayer.new()
	fade_layer.layer = 100
	add_child(fade_layer)
	_fade = ColorRect.new()
	_fade.color = Color(0.02, 0.03, 0.06, 0.0)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade_layer.add_child(_fade)

	var args := OS.get_cmdline_user_args()
	for a in args:   # dev: winsize=540x1200 resizes the window to test other aspect ratios
		if a.begins_with("winsize="):
			var wh := a.substr(8).split("x")
			get_window().size = Vector2i(int(wh[0]), int(wh[1]))
	var splash := SplashScreen.wanted(args)
	if args.has("splash=1"):   # dev: force the splash; everything else starts as without it
		args.remove_at(args.find("splash=1"))
	if args.has("bot=1"):
		GameState.save_path = "user://save_bot.json"   # headless bot runs never touch the real save
		GameState.reset_progress()
		for a in args:
			if a.begins_with("quality="):
				Prefs.set_s("quality", a.substr(8))
	if splash:
		_play_splash(args)
	else:
		_boot(args)


## The screen the launch arguments ask for; without any, the tutorial or the hub.
func _boot(args: PackedStringArray) -> void:
	var car := -1
	for a in args:
		if a.begins_with("car="):
			car = int(a.substr(4))
	for a in args:
		if a.begins_with("mode="):
			_start(a.substr(5), car)
			return
		if a.begins_with("quest="):
			_start_quest(a.substr(6))
			return
		if a == "tutorial=1":
			_start_tutorial()
			return
	if args.has("quests=1"):
		_show_quests()
	elif args.has("shop=1"):
		_show_shop()
	elif args.has("garage=1"):
		_show_garage()
	elif args.has("events=1"):
		_show_events()
	elif args.has("settings=1"):
		_show_settings()
	elif not GameState.profile.tutorial_done and args.is_empty():
		_start_tutorial()   # first launch: the guided first race (skippable)
	else:
		_show_hub("race")


## UI-18: the still first frame goes up, the hub is built behind it, then the clock starts. On a first launch there is no hub:
## the splash fades to ink and the tutorial loads under the fade layer (built earlier, its race would run unseen).
func _play_splash(args: PackedStringArray) -> void:
	var tutorial := args.is_empty() and not GameState.profile.tutorial_done
	_hold_music = true
	_splash = SplashScreen.new()
	_splash.reduced = UiTheme.reduced_motion
	_splash.to_ink = tutorial
	add_child(_splash)
	_splash.landed.connect(func() -> void:
		_hold_music = false
		AudioManager.music_for("menu"))
	_splash.finished.connect(_end_splash.bind(tutorial))
	await _on_screen()
	if not tutorial:
		var t0 := Time.get_ticks_msec()
		_boot(args)
		move_child(_splash, -1)   # the last child gets input first
		await _on_screen()
		print("Splash: hub built in %d ms" % (Time.get_ticks_msec() - t0))
	_splash.begin()


## Returns once the frame as it is now has been drawn. Headless draws nothing.
func _on_screen() -> void:
	await get_tree().process_frame
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw


func _end_splash(tutorial: bool) -> void:
	_splash.queue_free()
	_splash = null
	if tutorial:
		_fade.color.a = 1.0
		_start_tutorial()
		create_tween().tween_property(_fade, "color:a", 0.0, 0.11)


## Fade out, swap the screen, fade in (about 200 ms in total).
func _go(action: Callable) -> void:
	if _busy or _loading != null:
		return
	if UiTheme.reduced_motion:
		action.call()
		return
	_busy = true
	get_tree().paused = false
	AudioManager.engine_stop()
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(_fade, "color:a", 1.0, 0.09)
	tw.tween_callback(action)
	tw.tween_callback(_enter_anim)
	tw.tween_property(_fade, "color:a", 0.0, 0.11)
	tw.tween_callback(func() -> void: _busy = false)


func _notification(what: int) -> void:
	if what != NOTIFICATION_WM_GO_BACK_REQUEST:
		return
	if _splash:
		_splash.skip()   # never quits the app
		return
	if _loading != null or ConfirmPrompt.close_top():   # a build cannot be left half way
		return
	match _screen:
		"hub":
			if _hub.room == "race":
				ConfirmPrompt.ask(self, "Close DriftLine?", "Your progress is saved.", "Close the game", "Keep playing", get_tree().quit)
			else:
				_hub.show_room("race")
		"race", "garage_drive":
			if _director:
				_director.go_back()
		"events":
			if _events == null or not _events.step_back():
				_back_to_hub()
		_:
			_back_to_hub()


func _clear() -> void:
	for n in [_hub, _garage, _shop, _quests, _events, _settings, _director]:
		if n:
			n.queue_free()
	_hub = null
	_garage = null
	_shop = null
	_quests = null
	_events = null
	_settings = null
	_director = null
	get_tree().paused = false
	AudioManager.engine_stop()


## Entrance animation per screen (data/feedback.json -> screen_anim): the new screen slides in while the fade clears.
## Skipped with Reduced motion.
func _enter_anim() -> void:
	var nodes := {"hub": _hub, "garage": _garage, "shop": _shop, "quests": _quests, "events": _events, "settings": _settings}
	var node: CanvasLayer = nodes.get(_screen)
	ScreenTransition.enter(node, str(Config.feedback.get("screen_anim", {}).get(_screen, "")), bool(Prefs.get_s("reduced_motion")))   # UI-07


func _show_hub(tab: String) -> void:
	if not _hold_music:
		AudioManager.music_for("menu")
	_clear()
	_screen = "hub"
	_hub = HubScreen.new()
	_hub.room = tab
	add_child(_hub)
	_hub.open.connect(_on_hub_open)


## A screen opened from a room. args: the last event for Choose event (the Race button).
func _on_hub_open(target: String, args: Dictionary) -> void:
	_return_tab = _hub.room
	match target:
		"events":
			_go(_show_events.bind(args))
		"car":
			_go(_show_garage.bind(int(args.get("car", -1))))
		"shop":
			_go(_show_shop.bind(str(args.get("tab", ""))))
		"quests":
			_go(_show_quests.bind(str(args.get("filter", ""))))
		"settings":
			_go(_show_settings)
		"testdrive":
			_hub_drive = true
			_go(_start.bind("testdrive", GameState.profile.active_car))
		"quest":
			_hub_drive = true
			_go(_start_quest.bind(str(args.id)))
		"tutorial":
			_hub_drive = true
			_go(_start_tutorial)


func _back_to_hub() -> void:
	_go(_show_hub.bind(_return_tab))


func _show_events(start: Dictionary = {}) -> void:
	AudioManager.music_for("events")
	_clear()
	_screen = "events"
	_hub_drive = false
	_events = EventSelect.new()
	var last := start if not start.is_empty() else HubInfo.last_event(GameState.profile.last_event)
	_events.start_map = str(last.map)
	_events.start_route = str(last.route)
	_events.start_tier = str(last.tier)
	add_child(_events)
	_events.back.connect(_back_to_hub)
	_events.chosen.connect(_on_event_chosen)


func _on_event_chosen(id: String, spec: String, tier: String) -> void:
	GameState.profile.last_event = {"map": spec.get_slice(":", 0), "route": spec.get_slice(":", 1), "tier": tier}
	GameState.save()
	_go(_start.bind(id, -1, {"track": spec, "tier": tier}))


func _show_garage(car_id: int = -1) -> void:
	AudioManager.music_for("garage")
	_clear()
	_screen = "garage"
	_hub_drive = false
	_garage = CarSelect.new()
	_garage.start_car = car_id
	add_child(_garage)
	_garage.back.connect(_back_to_hub)
	_garage.test_drive.connect(func(id: int) -> void: _go(func() -> void: _start("testdrive", id)))


func _show_shop(tab: String = "") -> void:
	AudioManager.music_for("shop")
	_clear()
	_screen = "shop"
	_shop = ShopScreen.new()
	_shop.start_tab = tab
	add_child(_shop)
	_shop.back.connect(_back_to_hub)


func _show_quests(filter: String = "") -> void:
	AudioManager.music_for("quests")
	_clear()
	_screen = "quests"
	_hub_drive = false
	_quests = QuestBoard.new()
	_quests.start_filter = filter
	add_child(_quests)
	_quests.back.connect(_back_to_hub)
	_quests.start_quest.connect(func(id: String) -> void: _go(func() -> void: _start_quest(id)))


func _show_settings() -> void:
	AudioManager.music_for("settings")
	_clear()
	_screen = "settings"
	_hub_drive = false
	_settings = SettingsScreen.new()
	add_child(_settings)
	_settings.back.connect(_back_to_hub)
	_settings.replay_tutorial.connect(func() -> void: _go(_start_tutorial))


func _start(mode_id: String, car_id: int, event: Dictionary = {}) -> void:
	_mode = mode_id
	_car = car_id
	_event = event
	_load_race("garage_drive" if mode_id == "testdrive" else "race", _start.bind(mode_id, car_id, event), _race_title(mode_id, event),
		[mode_id, car_id, {}, event])


## SYS-10: builds a race behind the loading screen, a little every frame. `again` is what a restart calls. A restart of the
## same event keeps the built track, so only the cars are made again.
func _load_race(screen: String, again: Callable, title: String, setup_args: Array) -> void:
	if _loading != null:
		return
	_loading = LoadingScreen.new()
	_loading.title = title
	add_child(_loading)
	var kept: Track = _director.release_track() if _director else null
	_clear()
	_screen = screen
	await _on_screen()   # the loading screen is up before the work starts, and the old race is gone
	var t0 := Time.get_ticks_msec()
	var pacer := LoadPacer.start()
	pacer.progressed.connect(_loading.show_progress)
	Config.reload()   # picks up edited data/*.json (and saved tuning) on every start/retry
	_director = RaceDirector.new()
	_director.bot_enabled = OS.get_cmdline_user_args().has("bot=1")
	_director.hold = true
	_director.kept_track = kept
	add_child(_director)
	if setup_args[0] == "quest" and setup_args[2] is String:
		setup_args[2] = Quests.by_id(Config.quests, setup_args[2])
	await _director.setup.callv(setup_args)
	LoadPacer.stop()
	_loading.show_progress(1.0, "Ready")
	_director.request_retry.connect(func() -> void: again.call_deferred())
	_director.request_menu.connect(func() -> void: call_deferred("_after_drive"))
	for i in 2:   # the first frames compile shaders and upload meshes: still behind the loading screen
		await _on_screen()
	print("Loaded in %d ms, longest stretch without a frame %d ms" % [Time.get_ticks_msec() - t0, pacer.longest_ms])
	_loading.close()
	_loading = null
	_director.begin()


func _race_title(mode_id: String, event: Dictionary) -> String:
	if mode_id == "testdrive":
		return "Test drive"
	var spec := str(event.get("track", Config.modes.get(mode_id, {}).get("track", "")))
	for r in EventSelect.routes_of(MapPack.definition(spec.get_slice(":", 0))) if MapPack.exists(spec.get_slice(":", 0)) else []:
		if str(r.id) == spec.get_slice(":", 1):
			return str(r.name)
	return mode_id.capitalize()


func _after_drive() -> void:
	if _hub_drive:
		_back_to_hub()
	elif _mode == "testdrive":
		_go(_show_garage.bind(_car))
	elif _mode == "quest":
		_go(_show_quests)
	elif _mode == "tutorial":
		_go(_show_hub.bind("race"))
	else:
		_go(_show_events)


func _start_quest(quest_id: String) -> void:
	_mode = "quest"
	_load_race("race", _start_quest.bind(quest_id), str(Quests.by_id(Config.quests, quest_id).get("title", "Quest")), ["quest", -1, quest_id])


func _start_tutorial() -> void:
	_mode = "tutorial"
	var t: Dictionary = Config.tutorial
	_load_race("race", _start_tutorial, "Tutorial", ["quest", -1, {"id": "tutorial", "title": "Tutorial", "mode": "tutorial", "vehicle": "starter",
		"track": t.track, "params": {"steps": t.steps, "time_limit_s": 300.0}}])
