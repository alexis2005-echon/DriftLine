extends Node
## Flow: menu -> (Garage | RaceDirector: Circuit / Sprint / Pursuit / Test drive) -> results -> retry or menu.
## Launch directly for testing: godot --path . -- mode=circuit|sprint|pursuit [car=<id>] [bot=1] | garage=1

var _menu: ModeMenu
var _garage: CarSelect
var _shop: ShopScreen
var _quests: QuestBoard
var _quest_id := ""
var _director: RaceDirector
var _mode := ""
var _car := -1


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.has("bot=1"):
		GameState.save_path = "user://save_bot.json"   # headless bot runs never touch the real save
		GameState.reset_progress()
	var car := -1
	for a in args:
		if a.begins_with("car="):
			car = int(a.substr(4))
	for a in args:
		if a.begins_with("mode="):
			_start(a.substr(5), car)
			return
	for a in args:
		if a.begins_with("quest="):
			_start_quest(a.substr(6))
			return
	if args.has("quests=1"):
		_show_quests()
		return
	if args.has("shop=1"):
		_show_shop()
		return
	if args.has("garage=1"):
		_show_garage()
		return
	_show_menu()


func _clear() -> void:
	for n in [_menu, _garage, _shop, _quests, _director]:
		if n:
			n.queue_free()
	_menu = null
	_garage = null
	_shop = null
	_quests = null
	_director = null


func _show_menu() -> void:
	_clear()
	_menu = ModeMenu.new()
	add_child(_menu)
	_menu.mode_chosen.connect(func(id: String) -> void: _start(id, -1))
	_menu.garage.connect(_show_garage)
	_menu.shop.connect(_show_shop)
	_menu.quests.connect(_show_quests)


func _show_garage() -> void:
	_clear()
	_garage = CarSelect.new()
	add_child(_garage)
	_garage.back.connect(_show_menu)
	_garage.test_drive.connect(func(id: int) -> void: _start("testdrive", id))


func _start(mode_id: String, car_id: int) -> void:
	_clear()
	_mode = mode_id
	_car = car_id
	Config.reload()   # picks up edited data/*.json (and saved tuning) on every start/retry
	_director = RaceDirector.new()
	_director.bot_enabled = OS.get_cmdline_user_args().has("bot=1")
	add_child(_director)
	_director.setup(mode_id, car_id)
	_director.request_retry.connect(func() -> void: call_deferred("_start", _mode, _car))
	_director.request_menu.connect(func() -> void: call_deferred("_after_drive"))


func _after_drive() -> void:
	if _mode == "testdrive":
		_show_garage()
	else:
		_show_menu()


func _show_shop() -> void:
	_clear()
	_shop = ShopScreen.new()
	add_child(_shop)
	_shop.back.connect(_show_menu)


func _show_quests() -> void:
	_clear()
	_quests = QuestBoard.new()
	add_child(_quests)
	_quests.back.connect(_show_menu)
	_quests.start_quest.connect(_start_quest)


func _start_quest(quest_id: String) -> void:
	_clear()
	_mode = "quest"
	_quest_id = quest_id
	Config.reload()
	_director = RaceDirector.new()
	_director.bot_enabled = OS.get_cmdline_user_args().has("bot=1")
	add_child(_director)
	_director.setup("quest", -1, Quests.by_id(Config.quests, quest_id))
	_director.request_retry.connect(func() -> void: call_deferred("_start_quest", _quest_id))
	_director.request_menu.connect(func() -> void: call_deferred("_show_quests"))
