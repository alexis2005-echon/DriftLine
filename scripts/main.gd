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
var _daily: DailyScreen
var _trophy_screen: TrophiesScreen
var _album_screen: AlbumScreen
var _quests: QuestBoard
var _driver_editor: DriverEditor
var _events: EventSelect
var _settings: SettingsScreen
var _picker: ControlPicker
var _slips: PinkSlipScreen
var _story: CampaignMap
var _trial: TimeTrialScreen
var _online: OnlineScreen
var _net: NetSession          # NET-01 the room this phone is in, if any
var _social: NetSocial        # Global chat, DMs, profile, invites
var _avatars: AvatarCache     # Custom WebP avatar disk/memory cache
var _online_overlays: OnlineOverlays # Floating Lobby Pill + Notification Toasts
var _net_race: NetRace        # handed to the next RaceDirector by _load_race
var _card: StoryCard
var _card_left: Array = []      # scenes still to show
var _card_then: Callable        # what follows them
var _story_event := ""          # the story event being driven
var _film: CutscenePlayer       # GDM-28: the film on screen
var _before: Array = []         # story scenes that play on the loaded race, before the countdown
var _again := false             # this load is a restart: no films
var _player_car := 0            # the car of the last race, for a film after it
var _trial_setup: Dictionary = {}
var _director: RaceDirector
var _screen := ""
var _mode := ""
var _lesson_queue: Array = []   # SYS-04: the driving lessons still to come in this sitting
var _lessons_again := false     # they are being taken again: the tour follows, and nothing of it is remembered
var _tour: ShopTour             # SYS-04: the tour of the Workshop and Garage, over whatever screen it is on
var _car := -1
var _event: Dictionary = {}
var _fade: ColorRect
var _busy := false
var _loading: LoadingScreen   # up while a race is being built
var _splash: SplashScreen
var _hold_music := false   # the splash starts the menu music when its wordmark lands


func _ready() -> void:
	get_tree().set_auto_accept_quit(true)
	GameDialog.on_go_race = func(event_id: String) -> void: _go(_show_story.bind(event_id))
	var fade_layer := CanvasLayer.new()
	fade_layer.layer = 100
	add_child(fade_layer)
	_fade = ColorRect.new()
	_fade.color = Color(0.02, 0.03, 0.06, 0.0)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade_layer.add_child(_fade)

	var args := OS.get_cmdline_user_args() if OS.is_debug_build() else PackedStringArray()   # SYS-09: a release takes none
	GameState.trophies_earned.connect(func(_r: Dictionary) -> void: _show_toast.call_deferred())
	GameState.save_failed.connect(func() -> void: add_child(TipToast.new("Could not save your progress. Free some storage space on the phone.")))
	_avatars = AvatarCache.new()
	_avatars.name = "AvatarCache"
	add_child(_avatars)
	_social = NetSocial.new()
	_social.name = "NetSocial"
	add_child(_social)
	_online_overlays = OnlineOverlays.new()
	_online_overlays.name = "OnlineOverlays"
	add_child(_online_overlays)
	_social.notification_in.connect(func(kind: String, d: Dictionary) -> void: _online_overlays.notify(kind, d))
	_online_overlays.return_to_room.connect(func() -> void:
		if _net != null:
			_net.restore_room()
		_go(_show_online))
	_online_overlays.join_invite.connect(func(code: String) -> void:
		_go(func() -> void:
			_show_online()
			if _net != null:
				_net.join_internet(code)))
	_online_overlays.open_online_chat.connect(func() -> void: _go(_show_online))
	Prefs.changed.connect(func(key: String) -> void:
		if key == "allow_dms" and _social != null:
			_social.sync_privacy_settings(bool(Prefs.get_s("allow_dms"))))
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
		if a.begins_with("campaign="):   # dev: campaign=1-3 bot=1
			var e := Campaign.event(a.substr(9))
			var choice := Campaign.choices(GameState.profile, e)[0]
			if args.has("bot=1"):
				_start_story(e.id, choice)
			else:
				_open_story(e.id, choice)
			return
		if a.begins_with("scene="):      # dev: scene=prologue or scene=3-K_before
			_play_scenes([a.substr(6)], _show_hub.bind("race"))
			return
		if a.begins_with("trial="):      # dev: trial=city:bridge_run bot=1
			_start_trial({"route": a.substr(6), "tier": "F", "car": 1, "ghost": "medal", "weekly": {}})
			return
		if a.begins_with("daily="):   # dev: daily=0 (Monday) .. daily=6 bot=1
			var today := GameState.daily_day()
			_load_race("race", _start_daily, "Daily challenge", DailyChallenge.race_args(today - DailyChallenge.weekday(today) + int(a.substr(6))))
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
	elif args.has("story=1"):
		_show_story()
	elif args.has("trials=1"):
		_show_trials()
	elif args.has("online=1"):
		_show_online()
	elif args.has("online_role=host") or args.has("online_role=join") or args.has("online_role=quick"):
		_online_probe("host" if args.has("online_role=host") else ("quick" if args.has("online_role=quick") else "join"))
	elif args.has("settings=1"):
		_show_settings()
	elif (not GameState.profile.tutorial_done or Ftue.course_pending(GameState.profile)) and args.is_empty():
		_first_drive()   # first launch: the guided first race (skippable), or the lessons it left to do
	else:
		_show_hub("race")
		if args.is_empty():
			_offer_lessons()


## UI-18: the still first frame goes up, the hub is built behind it, then the clock starts. On a first launch there is no hub:
## the splash fades to ink and the tutorial loads under the fade layer (built earlier, its race would run unseen).
func _play_splash(args: PackedStringArray) -> void:
	var tutorial := args.is_empty() and (not GameState.profile.tutorial_done or Ftue.course_pending(GameState.profile))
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
		_first_drive()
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
	if what == NOTIFICATION_APPLICATION_PAUSED:   # Android may end a background app without a close request
		if Tips.dirty:
			Tips.dirty = false
			GameState.save()
		if _settings != null:
			_settings.save_pending()
	if _director != null and _director.net != null:   # NET-04 7: away for over 10 s counts as leaving the race
		if what == NOTIFICATION_APPLICATION_PAUSED:
			_director.net.backgrounded(true)
		elif what == NOTIFICATION_APPLICATION_RESUMED and _director.net.backgrounded(false):
			_director.net.leave()
			_director.request_menu.emit()
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		if _director != null and _loading == null and _film == null and _card == null and _screen in ["race", "garage_drive"]:
			_director.pause_for_focus_loss()
		return
	if what != NOTIFICATION_WM_GO_BACK_REQUEST:
		return
	if _splash:
		_splash.skip()   # never quits the app
		return
	if _tour != null:   # SYS-04: the tour has no way out but through
		return
	if _film != null and _loading == null:
		_film.skip()
		return
	if _card != null and _loading == null and _screen == "race":   # a card over the loaded race
		_card.end()
		return
	if _loading != null or ConfirmPrompt.close_top() or GameDialog.close_top():   # a build cannot be left half way
		return
	match _screen:
		"hub":
			if _hub.dismiss_guide():
				pass
			elif _hub.room == "race":
				ConfirmPrompt.ask(self, "Close DriftLine?", "Your progress is saved.", "Close the game", "Keep playing", get_tree().quit)
			else:
				_hub.show_room("race")
		"race", "garage_drive":
			if _director:
				_director.go_back()
		"garage":
			if _garage == null or not _garage.step_back():
				_back_to_hub()
		"events":
			_back_to_hub()
		"quests":
			if _quests == null or not _quests.close_prompt():
				_back_to_hub()
		"online":
			if _online == null or not _online.step_back():
				_back_to_hub()
		"album":
			if _album_screen == null or not _album_screen.step_back():
				_back_to_hub()
		"story_card":
			if _card:
				_card.end()
		"pink_slip":
			if _slips.picked >= 0:   # a slip has to be turned over first
				_back_to_hub()
		_:
			_back_to_hub()


func _clear() -> void:
	if Tips.dirty:   # ONB-01: a tip shown on the screen or in the race just left
		Tips.dirty = false
		GameState.save()
	for n in [_hub, _garage, _shop, _quests, _events, _settings, _driver_editor, _slips, _story, _trial, _online, _daily, _trophy_screen, _album_screen, _card, _film, _director, _picker]:
		if n:
			n.queue_free()
	_hub = null
	_garage = null
	_shop = null
	_quests = null
	_driver_editor = null
	_events = null
	_settings = null
	_picker = null
	_slips = null
	_story = null
	_trial = null
	_online = null
	_daily = null
	_trophy_screen = null
	_album_screen = null
	_card = null
	if _film != null:
		AudioManager.hold_music(false)
	_film = null
	_director = null
	get_tree().paused = false
	AudioManager.engine_stop()


## Entrance animation per screen (data/feedback.json -> screen_anim): the new screen slides in while the fade clears.
## Skipped with Reduced motion.
func _enter_anim() -> void:
	var nodes := {"hub": _hub, "garage": _garage, "shop": _shop, "quests": _quests, "events": _events, "settings": _settings, "driver": _driver_editor, "story": _story, "trial": _trial, "online": _online, "daily": _daily, "trophies": _trophy_screen, "album": _album_screen}
	var node: CanvasLayer = nodes.get(_screen)
	ScreenTransition.enter(node, str(Config.feedback.get("screen_anim", {}).get(_screen, "")), bool(Prefs.get_s("reduced_motion")))   # UI-07


func _show_hub(tab: String) -> void:
	if not GameState.profile.pink_slip.is_empty():   # won and not picked yet, also after the game was closed
		_show_pink_slip()
		return
	if not _hold_music:
		AudioManager.music_for("menu")
	_mode = ""
	_clear()
	_screen = "hub"
	_hub = HubScreen.new()
	_hub.room = tab
	add_child(_hub)
	_hub.open.connect(_on_hub_open)
	if _online_overlays != null:
		_online_overlays.set_racing(false)
		_online_overlays.update_lobby_pill(_net)
	_show_toast()
	if _tour == null and ShopTour.pending(GameState.profile):
		_start_tour.call_deferred()
	if GameState.profile.notice == "tt_cleared":
		GameState.profile.notice = ""
		GameState.save()
		GameDialog.open({"kind": "notice", "title": "New driving, fresh boards", "yes": "OK",
			"lines": ["Cars now speed up at the rate the speedometer shows. Your old best times and ghosts were cleared.", "Your medals stay."]})
	elif bool(Prefs.get_s("layouts_notice")):
		Prefs.set_s("layouts_notice", false)
		GameDialog.open({"kind": "notice", "title": "New button places", "yes": "OK",
			"lines": ["The race buttons moved, so your saved layout was reset.", "Change it in Settings, Driving."]})


## GDM-24: the cars of the King just beaten.
func _show_pink_slip() -> void:
	if not _hold_music:
		AudioManager.music_for("garage")
	_clear()
	_screen = "pink_slip"
	_hub_drive = false
	_slips = PinkSlipScreen.new()
	add_child(_slips)
	_slips.done.connect(func() -> void:
		if _mode == "story":
			_go(_show_story.bind(Campaign.next_event(GameState.profile)))
		else:
			_back_to_hub())


## A screen opened from a room. args: the last event for Choose event (the Race button).
func _on_hub_open(target: String, args: Dictionary) -> void:
	_return_tab = _hub.room
	match target:
		"events":
			_go(_show_events.bind(args))
		"car":
			_go(_show_garage.bind(int(args.get("car", -1)), bool(args.get("photo", false))))
		"shop":
			_go(_show_shop.bind(str(args.get("tab", "")), int(args.get("car", -1))))
		"quests":
			_go(_show_quests.bind(str(args.get("filter", ""))))
		"story":
			_go(_show_story.bind(str(args.get("event", ""))))
		"next_event":
			_start_next_event()
		"trial":
			_go(_show_trials)
		"online":
			_go(_show_online)
		"settings":
			_go(_show_settings)
		"driver":
			_go(_show_driver)
		"trophies":
			_go(_show_trophies)
		"album":
			_go(_show_album)
		"testdrive":
			_hub_drive = true
			_go(_start.bind("testdrive", int(args.get("car", GameState.profile.active_car))))
		"quest":
			_hub_drive = true
			_go(_start_quest.bind(str(args.id)))
		"tutorial":
			_hub_drive = true
			_go(_first_drive)
		"daily":
			_go(_show_daily)


## The main menu's Race button: straight into the next story event. A lent car is shown on the story map first, so is a
## player with nothing left to drive.
func _start_next_event() -> void:
	var p := GameState.profile
	var id := Campaign.next_event(p)
	var choices: Array[Dictionary] = []
	if id != "" and Campaign.locked(p, id) == "":
		choices = Campaign.choices(p, Campaign.event(id))
	if choices.is_empty() or choices[0].loaner:
		_go(_show_story.bind(id))
	else:
		_go(_open_story.bind(id, choices[0]))


func _show_trophies() -> void:
	_clear()
	_screen = "trophies"
	_trophy_screen = TrophiesScreen.new()
	add_child(_trophy_screen)
	_trophy_screen.back.connect(_back_to_hub)


func _show_album() -> void:
	_clear()
	_screen = "album"
	_album_screen = AlbumScreen.new()
	add_child(_album_screen)
	_album_screen.back.connect(_back_to_hub)


## Big Rework page 11: today's challenge, its car and the days in a row; Drive starts it.
func _show_daily() -> void:
	AudioManager.music_for("events")
	_clear()
	_screen = "daily"
	_hub_drive = false
	_daily = DailyScreen.new()
	add_child(_daily)
	_daily.back.connect(_back_to_hub)
	_daily.drive.connect(func() -> void:
		_hub_drive = true
		_go(_start_daily))


func _start_daily() -> void:
	var day := GameState.daily_day()
	_mode = "daily"
	_event = {}
	_load_race("race", _start_daily, "Daily challenge: %s" % DailyChallenge.entry(day).title, DailyChallenge.race_args(day))


# --- the story (GDM-22, UI-09) --------------------------------------------------------------------------------

func _show_story(event_id: String = "") -> void:
	AudioManager.music_for("events")
	_clear()
	_screen = "story"
	_hub_drive = false
	_story = CampaignMap.new()
	_story.start_event = event_id
	add_child(_story)
	_story.back.connect(_back_to_hub)
	_story.go.connect(func(id: String, choice: Dictionary) -> void: _go(_open_story.bind(id, choice)))
	_story.replay_scene.connect(func(ids: Array) -> void: _go(_play_scenes.bind(ids, func() -> void: _go(_show_story.bind(event_id)))))
	_show_toast()


## The scenes before an event. A film uses the race's own track and cars, so then everything waits for the race to load.
func _open_story(id: String, choice: Dictionary) -> void:
	var ids := Story.before(GameState.profile, id)
	if Cutscenes.has_film(Cutscenes.steps(ids, bool(Prefs.get_s("cutscenes")))):
		_before = ids
		_start_story(id, choice)
	else:
		_play_scenes(ids, func() -> void:
			if _card != null:   # a repair or tyre window cannot open while a card is up (GameDialog.hold): back to the map first
				_show_story(id)
			_start_story(id, choice))


## How it all began (once), then the guided race. First launch, and the tutorial from Settings or the hub.
func _first_drive() -> void:
	if Ftue.course_pending(GameState.profile):
		_ask_controls(_start_course)
		return
	_play_scenes(["prologue", "prologue_garage"].filter(func(s: String) -> bool: return not Story.seen(GameState.profile, s)), _ask_controls.bind(_start_tutorial))


## Shows the scenes one after the other, then calls `then`. A scene counts as seen when it ends, also when skipped.
## Controls and Parts page 2: the tutorial asks for the control type once, then shows matching hints.
func _ask_controls(then: Callable) -> void:
	if bool(Prefs.get_s("control_asked")):
		then.call()
		return
	_clear()
	_screen = "controls"
	_picker = ControlPicker.new()
	add_child(_picker)
	_picker.picked.connect(func(type: String) -> void:
		Prefs.set_s("control_type", type)
		Prefs.set_s("control_asked", true)
		_picker.queue_free()
		_picker = null
		then.call())


func _play_scenes(ids: Array, then: Callable) -> void:
	_card_left = Cutscenes.steps(ids, bool(Prefs.get_s("cutscenes")))
	_card_then = then
	_next_scene()


func _next_scene() -> void:
	if _card_left.is_empty():
		_card_then.call()
		return
	var step: Dictionary = _card_left.pop_front()
	if step.has("film"):
		_play_film(step)
		return
	var id := str(step.card)
	_clear()
	_screen = "story_card"
	_card = StoryCard.new(id)
	add_child(_card)
	_card.done.connect(func() -> void:
		GameState.mark_scene(id)
		_next_scene())


## A film without a race around it: the prologue, the ending, or one watched again. It loads its own map, or takes the track
## of the race that just ended when that is the one it needs.
func _play_film(step: Dictionary) -> void:
	var f := Cutscenes.film(step.film)
	var kept: Track = _director.release_track() if _director else null
	_clear()
	_screen = "film"
	_loading = LoadingScreen.new()
	_loading.title = str(f.title)
	add_child(_loading)
	await _on_screen()
	var pacer := LoadPacer.start()
	pacer.progressed.connect(_loading.show_progress)
	var with := {"player_car": _player_car if _player_car > 0 else GameState.profile.active_car}
	if kept != null:
		if kept.track_id == str(f.track):
			with["track"] = kept
		else:
			kept.queue_free()
	_film = CutscenePlayer.new()
	add_child(_film)
	await _film.prepare(step.film, with)
	LoadPacer.stop()
	for i in 2:
		await _on_screen()
	_loading.close()
	_loading = null
	_film.play()
	await _film.finished
	for id: String in step.scenes:
		GameState.mark_scene(id)
	_next_scene()


## Films and cards on the loaded race, before its countdown. Returns when the last one is over.
func _open_race(first: Dictionary, list: Array[Dictionary]) -> void:
	for step in list:
		if step.has("card"):
			_card = StoryCard.new(step.card)
			add_child(_card)
			await _card.done
			_card.queue_free()
			_card = null
			GameState.mark_scene(step.card)
			continue
		if step.film == first.get("film", ""):
			_film = first.player
		else:
			_film = CutscenePlayer.new()
			add_child(_film)
			await _film.prepare(step.film, _director.film_ctx())
		_film.tap_skips = not step.has("scenes")
		_director.film_mode(true)
		_film.play()
		await _film.finished
		_film.release()
		_film.queue_free()
		_film = null
		_director.film_mode(false)
		for id: String in step.get("scenes", []):
			GameState.mark_scene(id)


func _start_story(id: String, choice: Dictionary) -> void:
	_mode = "story"
	_story_event = id
	var e := Campaign.event(id)
	_load_race("race", _start_story.bind(id, choice), "%s %s" % [id, e.title], Campaign.race_args(GameState.profile, e, choice))


## After a story event: what was said, the pink slip, then the map on the next event.
func _after_story() -> void:
	_go(_play_scenes.bind(Story.after(GameState.profile, _story_event), func() -> void:
		if not GameState.profile.pink_slip.is_empty():
			_show_pink_slip()
		else:
			var at := _story_event if not Campaign.cleared(GameState.profile, _story_event) else Campaign.next_event(GameState.profile)
			_show_story(at)))


# --- time trial (GDM-18, UI-11) ---------------------------------------------------------------------------------

func _show_trials() -> void:
	AudioManager.music_for("events")
	_clear()
	_screen = "trial"
	_hub_drive = false
	_trial = TimeTrialScreen.new()
	add_child(_trial)
	_trial.back.connect(_back_to_hub)
	_trial.drive.connect(func(s: Dictionary) -> void: _go(_start_trial.bind(s)))
	_show_toast()


## UI-12 and NET-09: Online play, rooms, social chat, and Wi-Fi races.
func _show_online() -> void:
	AudioManager.music_for("events")
	_clear()
	_screen = "online"
	_hub_drive = false
	if _online_overlays != null:
		_online_overlays.set_racing(false)
	if _net == null:
		_net = NetSession.new()
		_net.name = "NetSession"
		add_child(_net)
		_net.race_start.connect(_on_net_race)
		_net.changed.connect(func() -> void:
			if _online_overlays != null:
				_online_overlays.update_lobby_pill(_net))
		_net.minimize_changed.connect(func(_m: bool) -> void:
			if _online_overlays != null:
				_online_overlays.update_lobby_pill(_net))
	if _net.minimized:
		_net.restore_room()
	_online = OnlineScreen.new()
	_online.session = _net
	add_child(_online)
	_online.back.connect(_back_to_hub)
	_online.minimize_to_garage.connect(func() -> void: _go(_show_garage))
	if _online_overlays != null:
		_online_overlays.update_lobby_pill(_net)
	_show_toast()


## A damaged car, then a better tyre set for the road: asked before the race is built. True when a window is up;
## `go` runs once every answer is in.
func _before_race(setup_args: Array, go: Callable) -> bool:
	var mode := str(setup_args[0])
	var event: Dictionary = setup_args[3] if setup_args.size() > 3 else {}
	var ctx: Dictionary = event.get("ctx", {})
	var quest: Variant = setup_args[2] if setup_args.size() > 2 else {}
	if quest is String:
		quest = Quests.by_id(Config.quests, quest) if quest != "" else {}
	var p := GameState.profile
	var car_id := int(setup_args[1]) if int(setup_args[1]) > 0 else p.active_car
	if OS.get_cmdline_user_args().has("bot=1") or mode == "testdrive" or ctx.get("ranked", false) or ctx.get("loaner", false) or not p.is_owned(car_id):
		return false
	if not CarHealth.on_in(mode) or not CarHealth.on_in(str(quest.get("mode", ""))) or str(quest.get("id", "")) == "tutorial":
		return false
	var road := ""
	var spec := str(event.get("track", quest.get("track", "")))
	var map := spec.get_slice(":", 0)
	if MapPack.exists(map):
		road = RoadTypes.route_road(map, spec.get_slice(":", 1), str(MapPack.definition(map).get("surface", "asphalt")))
	var car := Config.car(car_id)
	var cost := CarHealth.repair_price(p, car)
	var tyres := func() -> void:
		var best := Tyres.best_for(p, car_id, road) if road != "" else Tyres.on_index(p, car_id)
		if best == Tyres.on_index(p, car_id):
			go.call()
			return
		GameDialog.open({"kind": "tyres", "title": "Swap tyres?", "car": car_id,
			"lines": ["This road is %s." % str(RoadTypes.info(road).name).to_lower(), "Your %s grip it better." % Tyres.name_of(Tyres.sets(p, car_id)[best], Config.parts)],
			"yes": "Swap and race", "no": "Keep these", "back_cancels": true,
			"on_yes": func() -> void:
				GameState.swap_tyres(car_id, best)
				go.call(),
			"on_no": go})
	if cost > 0:
		GameDialog.repair(car_id, "Repair first?", "Health %d of 100." % roundi(CarHealth.health_of(p, car_id)), cost,
			func() -> void:
				var r := GameState.repair_car(car_id)
				if r.ok:
					tyres.call()
				else:
					GameDialog.funds("dd", int(r.need)),
			tyres)
		return true
	if road != "" and Tyres.best_for(p, car_id, road) != Tyres.on_index(p, car_id):
		tyres.call()
		return true
	return false


func _start_trial(setup: Dictionary) -> void:
	_mode = "trial"
	_trial_setup = setup
	_load_race("race", _start_trial.bind(setup), TimeTrialScreen.route_name(setup.route), TimeTrialScreen.race_args(setup))


## ONB-01: the first of these tips not shown yet, as a short box over the left half of the screen. Never a dialog.
func _tip(screen: Node, ids: Array[String]) -> void:
	for id in ids:
		var text := Tips.take(GameState.profile, id)
		if text != "":
			screen.add_child(TipToast.new(text))
			return


## GDM-17: trophies wait until the player is on a menu or the results.
func _show_toast() -> void:
	if GameState.trophy_news.is_empty() or _loading != null or (_director != null and _director.state != RaceDirector.State.FINISHED):
		return
	var all := GameState.trophy_news[0].duplicate(true)
	for r in GameState.trophy_news.slice(1):
		all.ids.append_array(r.ids)
		all.dd += r.dd
		all.gold += r.gold
		all.rank = r.rank
	GameState.trophy_news.clear()
	add_child(TrophyToast.new(all))


func _back_to_hub() -> void:
	if _net != null and _screen == "online":
		_net.leave()
		DisplayServer.screen_set_keep_on(false)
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
	_events.pursuit_only = str(start.get("route", "")) == "pursuit"
	add_child(_events)
	_events.workshop.connect(func() -> void: _go(_show_shop.bind("parts")))
	_events.back.connect(_back_to_hub)
	_events.chosen.connect(_on_event_chosen)
	_tip(_events, ["pr_gate"])


func _on_event_chosen(id: String, spec: String, tier: String) -> void:
	GameState.profile.last_event = {"map": spec.get_slice(":", 0), "route": spec.get_slice(":", 1), "tier": tier}
	GameState.save()
	_go(_start.bind(id, -1, {"track": spec, "tier": tier}))


func _show_garage(car_id: int = -1, photo: bool = false) -> void:
	AudioManager.music_for("garage")
	_clear()
	_screen = "garage"
	_hub_drive = false
	_garage = CarSelect.new()
	_garage.start_car = car_id
	_garage.start_photo = photo
	add_child(_garage)
	_garage.shop.connect(func(tab: String, id: int) -> void: _go(_show_shop.bind(tab, id)))
	_garage.back.connect(_back_to_hub)
	_garage.test_drive.connect(func(id: int) -> void: _go(func() -> void: _start("testdrive", id)))
	var tips: Array[String] = ["parts"]
	if CarHealth.health_of(GameState.profile, GameState.profile.active_car) < float(CarHealth.config().max):
		tips.push_front("repair")
	_tip(_garage, tips)


func _show_shop(tab: String = "", car_id: int = -1) -> void:
	AudioManager.music_for("shop")
	_clear()
	_screen = "shop"
	_shop = ShopScreen.new()
	_shop.start_tab = tab
	_shop.start_car = car_id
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
	_quests.fit_parts.connect(func() -> void: _go(_show_shop.bind("parts")))
	_quests.start_quest.connect(func(id: String, loaner: int) -> void: _go(func() -> void: _start_quest(id, loaner)))


## UI-24: the driver editor.
func _show_driver() -> void:
	AudioManager.music_for("garage")
	_clear()
	_screen = "driver"
	_hub_drive = false
	_driver_editor = DriverEditor.new()
	add_child(_driver_editor)
	_driver_editor.back.connect(_back_to_hub)


func _show_settings() -> void:
	AudioManager.music_for("settings")
	_clear()
	_screen = "settings"
	_hub_drive = false
	_settings = SettingsScreen.new()
	add_child(_settings)
	_settings.back.connect(_back_to_hub)
	_settings.replay_tutorial.connect(func() -> void: _go(_first_drive))
	_settings.test_drive.connect(func() -> void:
		_hub_drive = true
		_go(_start.bind("testdrive", GameState.profile.active_car)))


## NET-04: the room's race was sent; load it. The same function serves a rematch (a new spec arrives).
func _on_net_race(spec: Dictionary) -> void:
	if _loading != null or _net == null or _net.client == null:
		return
	_mode = "online"
	_car = GameState.profile.active_car
	var event := NetSession.event_of(spec)
	_event = event
	var setup := event.duplicate(true)
	setup["track"] = EventSelect.track_of(str(event.track))
	_net_race = NetRace.new(_net.client)
	DisplayServer.screen_set_keep_on(true)
	var kind := str(spec.room.mode)
	_go(func() -> void:
		_load_race("race", _online_again, _race_title(kind, event), [kind, _car, {}, setup]))


func _online_again() -> void:
	if _net != null and _net.client != null and _net.client.is_owner and _net.client.phase == NetClient.Phase.RESULTS:
		_net.client.send_rematch()
	_go(_show_online)


## dev: online_role=host|join [route=map:road] [laps=n] [ip=a.b.c.d] bot=1. Two copies of the game race over the real network.
func _online_probe(role: String) -> void:
	var route := "city:downtown_loop"
	var laps := 1
	var ip := "127.0.0.1"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("route="):
			route = a.substr(6)
		elif a.begins_with("laps="):
			laps = int(a.substr(5))
		elif a.begins_with("ip="):
			ip = a.substr(3)
	OnlineScreen.mode = 0
	OnlineScreen.room.ai = false
	OnlineScreen.room.contact = false
	OnlineScreen.room.laps = laps
	var tier_now := Config.car(GameState.profile.active_car).tier
	var list := OnlineScreen.routes_for("circuit", tier_now)
	for k in list.size():
		if "%s:%s" % [list[k].map, list[k].route] == route:
			OnlineScreen.room.route = k
	_show_online()
	_net.failed.connect(func(t: String) -> void: print("ONLINE failed: ", t))
	_net.race_start.connect(func(_s: Dictionary) -> void: print("ONLINE race_start"))
	if role == "quick":   # over the internet service (server=ws://... on one PC): both ask for a quick match
		_net.quick_match("circuit")
		for i in 3000:
			await get_tree().create_timer(0.1).timeout
			if _net.client != null and _net.client.phase == NetClient.Phase.ROOM:
				return
		return
	if role == "host":
		_net.host_room()
		for i in 600:
			await get_tree().create_timer(0.1).timeout
			var r := _net.client.room if _net.client != null else {}
			var seats: Array = r.get("seats", [])
			if seats.size() >= 2 and seats.all(func(x: Dictionary) -> bool: return bool(x.ready)):
				await get_tree().create_timer(0.5).timeout
				_net.client.send_start()
				return
	else:
		_net.join_ip(ip)
		for i in 100:
			await get_tree().create_timer(0.1).timeout
			if _net.client != null and _net.client.phase == NetClient.Phase.ROOM:
				_net.client.send_ready(true)
				return


func _start(mode_id: String, car_id: int, event: Dictionary = {}) -> void:
	_mode = mode_id
	_car = car_id
	_event = event
	var setup := event.duplicate()
	if event.has("track"):
		setup["track"] = EventSelect.track_of(str(event.track))
	var quest := HighwayRules.event_quest(setup.track) if mode_id == "highway" else {}
	_load_race("garage_drive" if mode_id == "testdrive" else "race", _start.bind(mode_id, car_id, event), _race_title(mode_id, event),
		["quest" if mode_id == "highway" else mode_id, car_id, quest, setup])


## SYS-10: builds a race behind the loading screen, a little every frame. `again` is what a restart calls. A restart of the
## same event keeps the built track, so only the cars are made again.
## What the loading sign says about the race about to be built: its road, laps, tier and anything special.
func _describe(screen: LoadingScreen, setup_args: Array) -> void:
	var event: Dictionary = setup_args[3] if setup_args.size() > 3 else {}
	var ctx: Dictionary = event.get("ctx", {})
	var spec := str(event.get("track", ""))
	var map := spec.get_slice(":", 0)
	if MapPack.exists(map):
		var def := MapPack.definition(map)
		var route := MapPack.route_def(def, spec.get_slice(":", 1))
		screen.sub = str(def.name) if route.is_empty() else "%s, %s" % [def.name, route.name]
		if int(event.get("laps", 0)) > 1:
			screen.sub += ". %d laps" % int(event.laps)
	screen.tier = str(event.get("tier", ""))
	if screen.tier == "" and str(ctx.get("kind", "")) == "campaign":
		screen.tier = str(Campaign.chapter(str(ctx.event_id)).get("tier", ""))
	if ctx.get("night", false):
		screen.tags.append(["Night", "light"])
	if ctx.has("police"):
		screen.tags.append(["Police", "cop"])


func _load_race(screen: String, again: Callable, title: String, setup_args: Array, checked := false) -> void:
	if _loading != null:
		return
	if not checked and not _again and _before_race(setup_args, _load_race.bind(screen, again, title, setup_args, true)):
		return
	var fresh := not _again and not OS.get_cmdline_user_args().has("bot=1")
	_again = false
	_loading = LoadingScreen.new()
	_loading.title = title
	_describe(_loading, setup_args)
	add_child(_loading)
	var kept: Track = _director.release_track() if _director else null
	var again_same := kept != null
	_clear()
	_screen = screen
	await _on_screen()   # the loading screen is up before the work starts, and the old race is gone
	var t0 := Time.get_ticks_msec()
	var pacer := LoadPacer.start()
	pacer.progressed.connect(_loading.show_progress)
	var ctx: Dictionary = setup_args[3].get("ctx", {}) if setup_args.size() > 3 else {}
	Config.ranked = bool(ctx.get("ranked", false))   # SYS-08
	Config.reload()   # picks up edited data/*.json (and saved tuning) on every start/retry
	_director = RaceDirector.new()
	if _online_overlays != null:
		_online_overlays.set_racing(true)
		_online_overlays.update_lobby_pill(null)
	_director.bot_enabled = OS.get_cmdline_user_args().has("bot=1")
	_director.net = _net_race
	if _net_race != null:
		_net_race.d = _director
	_net_race = null
	_director.hold = true
	_director.kept_track = kept
	_director.lineup_ready.connect(_loading.show_lineup)
	add_child(_director)
	if setup_args[0] == "quest" and setup_args[2] is String:
		setup_args[2] = Quests.by_id(Config.quests, setup_args[2])
	await _director.setup.callv(setup_args)
	_player_car = _director.player.car_id
	var list: Array[Dictionary] = []
	if fresh:
		list = Cutscenes.steps(_before, bool(Prefs.get_s("cutscenes")))
		if not Cutscenes.has_film(list) and bool(Prefs.get_s("race_intros")) and _director.intro_film() != "":
			list.append({"film": _director.intro_film()})
	_before = []
	var first := {}      # the first film is built behind the loading screen
	if not list.is_empty() and list[0].has("film"):
		first = {"film": list[0].film, "player": CutscenePlayer.new()}
		add_child(first.player)
		await first.player.prepare(first.film, _director.film_ctx())
		_director.film_mode(true)
	LoadPacer.stop()
	_loading.show_progress(1.0, "Ready")
	_director.request_retry.connect(func() -> void:
		if _mode == "trial" and not _director.bot_enabled:
			_director.toggle_pause_off()
			_director.restart_in_place()   # the same run again at once
		else:
			_again = true
			RaceDirector.skip_start_film = true
			again.call_deferred())
	_director.request_menu.connect(func() -> void: call_deferred("_after_drive"))
	_director.warm_up(true)
	for i in 3:   # the first frames compile shaders and upload meshes: still behind the loading screen
		await _on_screen()
	_director.warm_up(false)
	print("Loaded in %d ms, longest stretch without a frame %d ms" % [Time.get_ticks_msec() - t0, pacer.longest_ms])
	if not again_same and not _director.bot_enabled and _director.net == null:
		await _loading.linger()
	_loading.close()
	_loading = null
	if not list.is_empty():
		await _open_race(first, list)
	if _director.net != null:
		_director.net.client.send_loaded()   # the room starts the clock when everybody has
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
	if _mode == "online":
		_go(_show_online)
	elif _mode == "story":
		_after_story()
	elif not GameState.profile.pink_slip.is_empty():
		_go(_show_pink_slip)
	elif _hub_drive:
		_back_to_hub()
	elif _mode == "testdrive":
		_go(_show_garage.bind(_car))
	elif _mode == "trial":
		_go(_show_trials)
	elif _mode == "quest":
		_go(_show_quests)
	elif _mode == "tutorial":
		_after_tutorial()
	else:
		_go(_show_events)


func _start_quest(quest_id: String, loaner: int = -1) -> void:
	_mode = "quest"
	_load_race("race", _start_quest.bind(quest_id, loaner), str(Quests.by_id(Config.quests, quest_id).get("title", "Quest")), ["quest", loaner, quest_id])


## The racing tutorial or a lesson is over. Run to its end, the next lesson follows; left half way, the hub does.
func _after_tutorial() -> void:
	var on := _director != null and _director.lesson_done
	if on and _director.lesson != null and not _lesson_queue.is_empty():
		_lesson_queue.pop_front()
	if on and not _lesson_queue.is_empty():
		_go(_start_lesson.bind(str(_lesson_queue[0])))
	else:
		var tour_again := on and _lessons_again and _director.lesson != null
		_lesson_queue.clear()
		_lessons_again = false
		_go(_show_hub.bind("race"))
		if tour_again:
			_start_tour.call_deferred(true)


## The driving lessons from the first one not yet done (all of them when they are only being taken again).
func _start_course(again: bool = false) -> void:
	_lessons_again = again
	_lesson_queue = LessonRule.ids().filter(func(id: String) -> bool: return again or not Story.seen(GameState.profile, Ftue.lesson_mark(id)))
	if _lesson_queue.is_empty():
		_show_hub("race")
	else:
		_start_lesson(str(_lesson_queue[0]))


func _start_lesson(id: String) -> void:
	_mode = "tutorial"
	var cfg := LessonRule.config()
	var l := LessonRule.by_id(id)
	_load_race("race", _start_lesson.bind(id), str(l.name), ["circuit", int(cfg.car_id), {}, {"track": str(cfg.track), "tier": "F",
		"ctx": {"kind": "lesson", "lesson": id, "rivals": int(l.rivals), "police": int(l.police), "night": bool(l.night), "laps": 99, "loaner": true}}])


## A player from before the lessons hears of them once; nobody is made to take them.
func _offer_lessons() -> void:
	var p := GameState.profile
	if not p.tutorial_done or Story.seen(p, Ftue.COURSE) or Story.seen(p, Ftue.COURSE_OFFERED) or OS.get_cmdline_user_args().has("bot=1"):
		return
	Story.mark(p, Ftue.COURSE_OFFERED)
	GameState.save()
	ConfirmPrompt.ask(self, "New driving lessons", "Gutters, blind attack and the police, in three short lessons. They are also part of the Tutorial in the Events room.",
			"Try them now", "Not now", func() -> void: _go(_start_course.bind(true)))


## Over the hub, on the screen the next step is on.
func _start_tour(again: bool = false) -> void:
	if _tour != null or OS.get_cmdline_user_args().has("bot=1"):
		return
	HubScreen._guide_seen = true   # the tour shows the way; the small guide would sit under it
	if _hub != null:
		_hub.close_guide()
	_tour = ShopTour.new(again)
	add_child(_tour)
	_tour.finished.connect(func() -> void: _tour = null)
	var at := ShopTour.screen_of(_tour.steps, _tour.i)
	if at == "garage" and _hub != null:
		_hub.show_room("garage")
	elif at.begins_with("shop:"):
		_show_shop(at.get_slice(":", 1))


func _start_tutorial() -> void:
	_lessons_again = GameState.profile.tutorial_done
	_lesson_queue = LessonRule.ids()
	_mode = "tutorial"
	var t: Dictionary = Config.tutorial
	_load_race("race", _start_tutorial, "Tutorial", ["quest", -1, {"id": "tutorial", "title": "Tutorial", "mode": "tutorial", "vehicle": "starter",
		"track": t.track, "params": {"steps": t.steps, "time_limit_s": 300.0}}])
