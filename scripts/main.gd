extends Node
## Flow: mode menu -> RaceDirector (Circuit / Sprint / Pursuit) -> results -> retry or menu.
## Launch a mode directly for testing: godot --path . -- mode=circuit|sprint|pursuit

var _menu: ModeMenu
var _director: RaceDirector
var _mode := ""


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("mode="):
			_start(a.substr(5))
			return
	_show_menu()


func _clear() -> void:
	if _menu:
		_menu.queue_free()
		_menu = null
	if _director:
		_director.queue_free()
		_director = null


func _show_menu() -> void:
	_clear()
	_menu = ModeMenu.new()
	add_child(_menu)
	_menu.mode_chosen.connect(_start)


func _start(mode_id: String) -> void:
	_clear()
	_mode = mode_id
	Config.reload()   # picks up edited data/*.json (and saved tuning) on every start/retry
	_director = RaceDirector.new()
	_director.bot_enabled = OS.get_cmdline_user_args().has("bot=1")
	add_child(_director)
	_director.setup(mode_id)
	_director.request_retry.connect(func() -> void: call_deferred("_start", _mode))
	_director.request_menu.connect(func() -> void: call_deferred("_show_menu"))
