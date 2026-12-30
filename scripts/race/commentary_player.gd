class_name CommentaryPlayer
extends CanvasLayer
## Says the replay commentator's cues: one voice, its subtitle, and music and engine turned down while it speaks.
## ReplayPlayer drives it with its own clock. Settings: replay_commentary.

const DIR := "res://assets/audio/commentary/"

var logic := Commentary.new()
var _voice: AudioStreamPlayer
var _box: PanelContainer
var _text: Label
var _left := 0.0       # real seconds of the line still to run
var _prio := -1


func setup(cues: Array[Dictionary]) -> void:
	logic.setup(cues)
	layer = 30   # under the replay's buttons
	_voice = AudioStreamPlayer.new()
	_voice.bus = "Radio"
	add_child(_voice)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UiTheme.get_theme()
	add_child(root)
	var row := HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_TOP_WIDE)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.offset_top = 150.0 + SafeArea.insets(get_viewport()).y   # below the Replay and Close buttons
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(row)
	_box = UiWidgets.panel()
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.visible = false
	row.add_child(_box)
	_text = UiWidgets.label("", 36, &"Bold")
	_text.name = "Subtitle"
	_box.add_child(_text)


func subtitle() -> String:
	return _text.text if _box.visible else ""


func tick(t: float, dt: float, paused: bool, speed: float) -> void:
	if not bool(Prefs.get_s("replay_commentary")):
		if _left > 0.0:
			hush()
		logic.seek(t)
		return
	_voice.stream_paused = paused
	if paused:
		return
	if _left > 0.0:
		_left -= dt
		if _left <= 0.0:
			hush()
	var cue := logic.tick(t, speed, _prio)
	if not cue.is_empty():
		_say(cue)


func _say(cue: Dictionary) -> void:
	var clip := logic.pick(str(cue.key))
	if clip.is_empty():
		return
	_voice.stop()
	var path := DIR + str(clip.file)
	if ResourceLoader.exists(path):   # without the voice the subtitle still tells it
		_voice.stream = load(path)
		_voice.play()
	_text.text = str(clip.text)
	_box.visible = true
	_left = float(clip.get("duration", 2.5)) + 0.25
	_prio = int(cue.prio)
	AudioManager.duck_music(-7.0, 0.2)
	AudioManager.duck_sfx(-6.0, 0.2)


## Stops the line: a seek, the end of the line, or the replay closing.
func hush() -> void:
	_left = 0.0
	_prio = -1
	_voice.stop()
	_box.visible = false
	AudioManager.duck_music(0.0, 0.4)
	AudioManager.duck_sfx(0.0, 0.4)


func seek(t: float) -> void:
	hush()
	logic.seek(t)


func _exit_tree() -> void:
	AudioManager.duck_music(0.0, 0.1)
	AudioManager.duck_sfx(0.0, 0.1)
