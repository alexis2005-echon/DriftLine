class_name RaceInput
extends Node
## GDM-03 race controls: two arrows, handbrake, nitro and headlights, all usable at the same time. A finger belongs to the
## button it first touched until it lifts, so a thumb can slide between the arrows but never onto another button. Pausing,
## resuming and losing the window's focus release everything. Mouse is emulated as touch in the editor.
## Keyboard: A/D or arrow keys steer, Space = handbrake, Shift = nitro, L = headlights.

const FINGERS := 16            # touch indexes above this are ignored

var layout := ControlLayout.new()   # shared with the HUD, which fits it to the screen
var steer := 0.0               # -1, 0 or +1; the car's own steering rate smooths it
var handbrake := false
var blocked_rects: Array[Rect2] = []
var enabled := true:
	set(on):
		enabled = on
		release_all()

var _owner := PackedInt32Array()    # per finger: the ControlLayout button it holds
var _side := PackedFloat32Array()   # per finger on the pad: which arrow
var _steering := -1                 # the finger that steers: the last one that came down on the pad
var _nitro_req := false
var _lights_req := false
var _nitro_key := false
var _lights_key := false


func _init() -> void:
	_owner.resize(FINGERS)
	_side.resize(FINGERS)


func release_all() -> void:
	_owner.fill(ControlLayout.NONE)
	_steering = -1
	_nitro_req = false
	_lights_req = false
	steer = 0.0
	handbrake = false


func consume_boost() -> bool:
	var r := _nitro_req
	_nitro_req = false
	return r


func consume_lights() -> bool:
	var r := _lights_req
	_lights_req = false
	return r


func holds(button: int) -> bool:
	return _owner.has(button)


func _notification(what: int) -> void:
	if what in [NOTIFICATION_PAUSED, NOTIFICATION_UNPAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
		release_all()


func _input(event: InputEvent) -> void:
	if not enabled:
		return
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.index >= FINGERS:
			return
		if t.pressed and not t.canceled:
			_press(t.index, t.position)
		else:
			_lift(t.index)
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if d.index < FINGERS and _owner[d.index] == ControlLayout.STEER:
			_side[d.index] = layout.arrow_at(d.position)


func _press(finger: int, at: Vector2) -> void:
	for r in blocked_rects:
		if r.has_point(at):
			return
	var b := layout.button_at(at)
	_owner[finger] = b
	match b:
		ControlLayout.STEER:
			_side[finger] = layout.arrow_at(at)
			_steering = finger
		ControlLayout.NITRO:
			_nitro_req = true
		ControlLayout.LIGHTS:
			_lights_req = true


func _lift(finger: int) -> void:
	_owner[finger] = ControlLayout.NONE
	if finger == _steering:
		_steering = _owner.find(ControlLayout.STEER)   # another thumb may still rest on the pad


## Called once per physics tick, before the car moves. Returns the steering.
func poll() -> float:
	if not enabled:
		return 0.0
	steer = _side[_steering] if _steering >= 0 else 0.0
	if _steering < 0:
		if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
			steer -= 1.0
		if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
			steer += 1.0
	handbrake = holds(ControlLayout.HANDBRAKE) or Input.is_key_pressed(KEY_SPACE)
	var shift := Input.is_key_pressed(KEY_SHIFT)
	if shift and not _nitro_key and layout.nitro_shown:
		_nitro_req = true
	_nitro_key = shift
	var l := Input.is_key_pressed(KEY_L)
	if l and not _lights_key and layout.lights_shown:
		_lights_req = true
	_lights_key = l
	return steer
