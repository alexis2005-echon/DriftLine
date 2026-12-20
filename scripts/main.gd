extends Node
## Flow: menu -> (Events | Garage | Shop | Quest board | Settings) -> RaceDirector -> results.
## Short fade transitions (<= 220 ms) between screens; Android back button handled per screen.
## Launch directly for testing:
##   godot --path . -- mode=circuit|sprint|pursuit [car=<id>] [bot=1] | garage=1 | shop=1 | quests=1 | quest=<id> | settings=1 | events=1

var _menu: ModeMenu
var _garage: CarSelect
var _shop: ShopScreen
var _quests: QuestBoard
var _events: EventSelect
var _settings: SettingsScreen
var _director: RaceDirector
var _screen := ""
var _mode := ""
var _car := -1
var _quest_id := ""
var _event: Dictionary = {}
var _fade: ColorRect
var _busy := false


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
	if args.has("bot=1"):
		GameState.save_path = "user://save_bot.json"   # headless bot runs never touch the real save
		GameState.reset_progress()
		for a in args:
			if a.begins_with("quality="):
				Prefs.set_s("quality", a.substr(8))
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
		_show_menu()


## Fade out, swap the screen, fade in (about 200 ms in total).
func _go(action: Callable) -> void:
	if _busy:
		return
	if UiTheme.reduced_motion:
		action.call()
		return
	_busy = true
	get_tree().paused = false
	AudioManager.engine_stop()
	AudioManager.music("music_menu")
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
	match _screen:
		"menu":
			get_tree().quit()
		"race":
			if _director:
				_director.toggle_pause()
		"garage_drive":
			_go(_show_garage)
		"events":
			if _events == null or not _events.step_back():
				_go(_show_menu)
		_:
			_go(_show_menu)


func _clear() -> void:
	for n in [_menu, _garage, _shop, _quests, _events, _settings, _director]:
		if n:
			n.queue_free()
	_menu = null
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
	if bool(Prefs.get_s("reduced_motion")):
		return
	var nodes := {"menu": _menu, "garage": _garage, "shop": _shop, "quests": _quests, "events": _events, "settings": _settings}
	var node: CanvasLayer = nodes.get(_screen)
	if node == null:
		return
	var from := ScreenAnim.offset_for(str(Config.feedback.get("screen_anim", {}).get(_screen, "")), get_viewport().get_visible_rect().size)
	if from == Vector2.ZERO:
		return
	node.offset = from
	var tw := create_tween()
	tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(node, "offset", Vector2.ZERO, 0.22)


func _show_menu() -> void:
	AudioManager.music_for("menu")
	_clear()
	_screen = "menu"
	_menu = ModeMenu.new()
	add_child(_menu)
	_menu.events.connect(func() -> void: _go(_show_events))
	_menu.garage.connect(func() -> void: _go(_show_garage))
	_menu.shop.connect(func() -> void: _go(_show_shop))
	_menu.quests.connect(func() -> void: _go(_show_quests))
	_menu.settings.connect(func() -> void: _go(_show_settings))
	_menu.tutorial.connect(func() -> void: _go(_start_tutorial))


func _show_events() -> void:
	AudioManager.music_for("events")
	_clear()
	_screen = "events"
	_events = EventSelect.new()
	add_child(_events)
	_events.back.connect(func() -> void: _go(_show_menu))
	_events.chosen.connect(func(id: String, spec: String, tier: String) -> void: _go(func() -> void: _start(id, -1, {"track": spec, "tier": tier})))


func _show_garage() -> void:
	AudioManager.music_for("garage")
	_clear()
	_screen = "garage"
	_garage = CarSelect.new()
	add_child(_garage)
	_garage.back.connect(func() -> void: _go(_show_menu))
	_garage.test_drive.connect(func(id: int) -> void: _go(func() -> void: _start("testdrive", id)))


func _show_shop() -> void:
	AudioManager.music_for("shop")
	_clear()
	_screen = "shop"
	_shop = ShopScreen.new()
	add_child(_shop)
	_shop.back.connect(func() -> void: _go(_show_menu))


func _show_quests() -> void:
	AudioManager.music_for("quests")
	_clear()
	_screen = "quests"
	_quests = QuestBoard.new()
	add_child(_quests)
	_quests.back.connect(func() -> void: _go(_show_menu))
	_quests.start_quest.connect(func(id: String) -> void: _go(func() -> void: _start_quest(id)))


func _show_settings() -> void:
	AudioManager.music_for("settings")
	_clear()
	_screen = "settings"
	_settings = SettingsScreen.new()
	add_child(_settings)
	_settings.back.connect(func() -> void: _go(_show_menu))


func _start(mode_id: String, car_id: int, event: Dictionary = {}) -> void:
	_clear()
	_screen = "garage_drive" if mode_id == "testdrive" else "race"
	_mode = mode_id
	_car = car_id
	_event = event
	Config.reload()   # picks up edited data/*.json (and saved tuning) on every start/retry
	_director = RaceDirector.new()
	_director.bot_enabled = OS.get_cmdline_user_args().has("bot=1")
	add_child(_director)
	_director.setup(mode_id, car_id, {}, event)
	_director.request_retry.connect(func() -> void: call_deferred("_start", _mode, _car, _event))
	_director.request_menu.connect(func() -> void: call_deferred("_after_drive"))


func _after_drive() -> void:
	if _mode == "testdrive":
		_go(_show_garage)
	elif _mode == "quest":
		_go(_show_quests)
	elif _mode == "tutorial":
		_go(_show_menu)
	else:
		_go(_show_events)


func _start_quest(quest_id: String) -> void:
	_clear()
	_screen = "race"
	_mode = "quest"
	_quest_id = quest_id
	Config.reload()
	_director = RaceDirector.new()
	_director.bot_enabled = OS.get_cmdline_user_args().has("bot=1")
	add_child(_director)
	_director.setup("quest", -1, Quests.by_id(Config.quests, quest_id))
	_director.request_retry.connect(func() -> void: call_deferred("_start_quest", _quest_id))
	_director.request_menu.connect(func() -> void: call_deferred("_after_drive"))


func _start_tutorial() -> void:
	_clear()
	_screen = "race"
	_mode = "tutorial"
	Config.reload()
	_director = RaceDirector.new()
	_director.bot_enabled = OS.get_cmdline_user_args().has("bot=1")
	add_child(_director)
	var t: Dictionary = Config.tutorial
	_director.setup("quest", -1, {"id": "tutorial", "title": "Tutorial", "mode": "tutorial", "vehicle": "starter", "track": t.track,
		"params": {"steps": t.steps, "time_limit_s": 300.0}})
	_director.request_retry.connect(func() -> void: call_deferred("_start_tutorial"))
	_director.request_menu.connect(func() -> void: call_deferred("_after_drive"))
