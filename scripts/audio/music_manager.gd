extends Node
## Autoload as "Music". Race tracks play only while racing; menu/garage tracks play everywhere else.
## Music.play_race()  in race scene _ready();  Music.play_menu()  in menu/garage scenes.

const RACE := ["res://assets/audio/music/race_01_apex_overdrive.ogg", "res://assets/audio/music/race_02_midnight_redline.ogg"]
const MENU := ["res://assets/audio/music/menu_01_garage_sunset.ogg", "res://assets/audio/music/menu_02_backroad_cruise.ogg"]
const FADE := 1.2

@export var bus := &"Music"
var _a: AudioStreamPlayer
var _b: AudioStreamPlayer
var _mode := ""
var _idx: Dictionary = {"race": 0, "menu": 0}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   # keeps playing while the game is paused
	_a = _make()
	_b = _make()

func _make() -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = bus
	p.volume_db = -80.0
	add_child(p)
	return p

func play_race() -> void: _switch("race", RACE)
func play_menu() -> void: _switch("menu", MENU)

func _switch(mode: String, list: Array) -> void:
	if mode == _mode:
		return  # garage -> shop -> map keeps the same song going
	_mode = mode
	var s := load(list[int(_idx[mode]) % list.size()]) as AudioStreamOggVorbis
	_idx[mode] += 1                 # next race / next menu visit gets the other track
	if s == null:
		return
	s.loop = true
	var old := _a
	_a = _b; _b = old
	_a.stream = s
	_a.volume_db = -40.0
	_a.play()
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_a, "volume_db", 0.0, FADE)
	tw.tween_property(_b, "volume_db", -80.0, FADE)
	tw.chain().tween_callback(_b.stop)
