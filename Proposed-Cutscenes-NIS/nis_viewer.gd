extends Node
## Preview only. Open nis_viewer.tscn in Godot and press F6: a list of all cutscenes, tap one to watch it.
## From a terminal: godot --path . res://Proposed-Cutscenes-NIS/nis_viewer.tscn -- nis=king_dex   (add quit=1 to close at the end)
## It uses its own save file, so your progress and settings stay as they are.

const Player := preload("nis_player.gd")

var _menu: CanvasLayer
var _nis: Node
var _quit := false


func _ready() -> void:
	GameState.save_path = "user://save_nis_preview.json"
	GameState.reset_progress()
	GameState.profile.first_run_measured = true
	Prefs._measuring = false
	Prefs.set_s("quality", "high", false)
	Prefs.set_s("music_vol", 1.0, false)
	Prefs.set_s("sfx_vol", 1.0, false)
	Prefs.set_s("reduced_motion", false, false)
	for a in OS.get_cmdline_user_args():
		if a == "quit=1":
			_quit = true
	for a in OS.get_cmdline_user_args():
		if a.begins_with("nis="):
			_play(a.substr(4))
			return
	_show_menu()


func _show_menu() -> void:
	_menu = CanvasLayer.new()
	add_child(_menu)
	var root := ColorRect.new()
	root.color = UiTheme.BG
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.theme = UiTheme.get_theme()
	_menu.add_child(root)
	var scroll := ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 40)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 16)
	scroll.add_child(box)
	var group := ""
	for s: Dictionary in Player.load_all().scenes:
		if str(s.group) != group:
			group = str(s.group)
			var l := Label.new()
			l.text = group
			l.add_theme_font_size_override("font_size", 48)
			box.add_child(l)
		var b := Button.new()
		b.text = str(s.title)
		b.custom_minimum_size.y = 96
		b.pressed.connect(_play.bind(str(s.id)))
		box.add_child(b)


func _play(id: String) -> void:
	if _menu != null:
		_menu.queue_free()
		_menu = null
	_nis = Player.new()
	add_child(_nis)
	_nis.finished.connect(_done)
	_nis.play(id)


func _done() -> void:
	if _quit:
		get_tree().quit()
		return
	_nis.queue_free()
	_show_menu()
