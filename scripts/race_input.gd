class_name RaceInput
extends Node
## GDM-03 race controls: two steering arrows, handbrake, brake, nitro and headlights, all usable at the same time. A finger
## belongs to the button it first touched until it lifts. With both arrows held, the last one steers. Pausing, resuming
## and losing the window's focus release everything. Mouse is emulated as touch in the editor.
## Controls and Parts page 2: instead of the arrows a wheel (the left thumb turns it) or the phone's tilt. Every type ends
## in one `steer` from -1 to 1 in the 127 steps a ghost stores.
## Keyboard, in every type: A/D or arrow keys steer, Space = handbrake, S or Down = brake, Shift = nitro, L = headlights, 1 2 3 = the tools of Police Pursuit.

const FINGERS := 16            # touch indexes above this are ignored

var layout := ControlLayout.new()   # shared with the HUD, which fits it to the screen
var steer := 0.0               # -1 .. 1; the car's own steering rate smooths it
var wheel_full := 70.0         # degrees for full lock (setting 45 to 150)
var wheel_dead := 1.5
var curve := 1.0               # Steering.from_angle
var wheel_spring_s := 0.15
var wheel_angle := 0.0         # where the wheel stands, degrees, + = right
var wheel_centre := Vector2.ZERO
var tilt_full := 16.0          # setting 10 to 35
var tilt_dead := 1.0           # setting 0 to 6
var tilt_reverse := false
var tilt_smooth_s := 0.04
var _wheel_finger := -1
var _wheel_last := 0.0         # direction of the thumb from the wheel's centre at the last event
var _centre_roll := 0.0
var _roll := 0.0               # smoothed, degrees from the centre
var handbrake := false
var brake := false
var blocked_rects: Array[Rect2] = []
var enabled := true:
	set(on):
		enabled = on
		release_all()

var _owner := PackedInt32Array()    # per finger: the ControlLayout button it holds
var _steering := -1                 # the finger that steers: the last one that came down on an arrow
var _nitro_req := false
var _sb_req := false
var _sb_at := -INF             # when a slow-motion button was last tapped, ms
var _sb_together_ms := 0.0     # a second thumb this soon is the same tap
var _lights_req := false
var _tool_req := -1
var _tool_key := -1
var _nitro_key := false
var _sb_key := false
var _lights_key := false


func _init() -> void:
	_owner.resize(FINGERS)


func release_all() -> void:
	_owner.fill(ControlLayout.NONE)
	_steering = -1
	_wheel_finger = -1
	wheel_angle = 0.0
	_roll = 0.0
	_nitro_req = false
	_sb_req = false
	_sb_at = -INF
	_lights_req = false
	_tool_req = -1
	steer = 0.0
	handbrake = false
	brake = false


## The player's settings (SYS-02) for the type in use; `cfg` = data/feedback.json -> controls.
func configure(get_s: Callable, cfg: Dictionary) -> void:
	layout.type = Steering.usable(str(get_s.call("control_type")))
	layout.follow = bool(get_s.call("wheel_follow"))
	wheel_full = float(get_s.call("wheel_angle"))
	tilt_full = float(get_s.call("tilt_angle"))
	tilt_dead = float(get_s.call("tilt_dead"))
	tilt_reverse = bool(get_s.call("tilt_reverse"))
	wheel_dead = float(cfg.get("wheel_dead_deg", wheel_dead))
	wheel_spring_s = float(cfg.get("wheel_spring_s", wheel_spring_s))
	tilt_smooth_s = float(cfg.get("tilt_smooth_s", tilt_smooth_s))
	curve = float(cfg.get("steer_curve", curve))
	_sb_together_ms = float(cfg.get("slow_together_s", 0.0)) * 1000.0


## The way the phone is held now is straight ahead: taken at the countdown, and by "Set centre" in the pause menu.
func set_centre() -> void:
	var r := Steering.roll_of(Steering.gravity())
	_centre_roll = 0.0 if is_nan(r) else r
	_roll = 0.0


func consume_boost() -> bool:
	var r := _nitro_req
	_nitro_req = false
	return r


func consume_speedbreaker() -> bool:
	var r := _sb_req
	_sb_req = false
	return r


func consume_lights() -> bool:
	var r := _lights_req
	_lights_req = false
	return r


## The tool asked for since the last call: 0 spikes, 1 roadblock, 2 chopper, -1 none.
func consume_tool() -> int:
	var r := _tool_req
	_tool_req = -1
	return r


func holds(button: int) -> bool:
	return _owner.has(button)


func _notification(what: int) -> void:
	if what in [NOTIFICATION_PAUSED, NOTIFICATION_UNPAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
		release_all()


func _input(event: InputEvent) -> void:
	if not enabled:
		return
	if event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if d.index == _wheel_finger:
			_turn_to(d.position)
	elif event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.index >= FINGERS:
			return
		if t.pressed and not t.canceled:
			_press(t.index, t.position)
		else:
			_lift(t.index)


func _press(finger: int, at: Vector2) -> void:
	for r in blocked_rects:
		if r.has_point(at):
			return
	var b := layout.button_at(at)
	_owner[finger] = b
	match b:
		ControlLayout.LEFT, ControlLayout.RIGHT:
			_steering = finger
		ControlLayout.WHEEL:
			_wheel_finger = finger
			# Follow the thumb: the wheel appears with the thumb on its top, so moving right turns right.
			wheel_centre = at + Vector2(0.0, layout.wheel.size.y * 0.4) if layout.follow else layout.wheel.get_center()
			_wheel_last = (at - wheel_centre).angle()
		ControlLayout.NITRO:
			_nitro_req = true
		ControlLayout.SPEEDBREAKER:
			if Time.get_ticks_msec() - _sb_at > _sb_together_ms:
				_sb_req = true
				_sb_at = Time.get_ticks_msec()
		ControlLayout.LIGHTS:
			_lights_req = true
		ControlLayout.SPIKES, ControlLayout.BLOCK, ControlLayout.CHOPPER:
			_tool_req = b - ControlLayout.SPIKES


func _lift(finger: int) -> void:
	_owner[finger] = ControlLayout.NONE
	if finger == _wheel_finger:
		_wheel_finger = -1
	if finger == _steering:
		_steering = maxi(_owner.find(ControlLayout.LEFT), _owner.find(ControlLayout.RIGHT))   # the other thumb may still hold its arrow


## The thumb turns the wheel by its angle around the centre; past full lock the wheel stops.
func _turn_to(at: Vector2) -> void:
	if at.distance_to(wheel_centre) < layout.wheel.size.x * 0.08:
		return   # too near the middle to have a direction
	var now := (at - wheel_centre).angle()
	wheel_angle = clampf(wheel_angle + rad_to_deg(angle_difference(_wheel_last, now)), -wheel_full, wheel_full)
	_wheel_last = now


## Called once per physics tick, before the car moves. Returns the steering.
func poll(dt: float = 1.0 / 60.0) -> float:
	if not enabled:
		return 0.0
	match layout.type:
		"wheel":
			if _wheel_finger < 0:
				wheel_angle = move_toward(wheel_angle, 0.0, wheel_full / maxf(wheel_spring_s, 0.01) * dt)
			steer = Steering.from_angle(wheel_angle, wheel_full, wheel_dead, curve)
		"tilt":
			var r := Steering.roll_of(Steering.gravity())
			if not is_nan(r):
				_roll = lerpf(_roll, Steering.tilt_delta(r, _centre_roll), 1.0 - exp(-dt / maxf(tilt_smooth_s, 0.001)))
			steer = Steering.from_angle(_roll, tilt_full, tilt_dead, curve) * (-1.0 if tilt_reverse else 1.0)
		_:
			steer = 0.0 if _steering < 0 else (-1.0 if _owner[_steering] == ControlLayout.LEFT else 1.0)
	if layout.type != "tap" or _steering < 0:
		var keys := 0.0
		if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
			keys -= 1.0
		if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
			keys += 1.0
		if keys != 0.0:
			steer = keys
	steer = Steering.quantise(steer)
	handbrake = holds(ControlLayout.HANDBRAKE) or Input.is_key_pressed(KEY_SPACE)
	brake = holds(ControlLayout.BRAKE) or Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN)
	var shift := Input.is_key_pressed(KEY_SHIFT)
	if shift and not _nitro_key and layout.nitro_shown:
		_nitro_req = true
	_nitro_key = shift
	var sb_key := Input.is_key_pressed(KEY_X)
	if sb_key and not _sb_key and layout.speedbreaker_shown:
		_sb_req = true
	_sb_key = sb_key
	var l := Input.is_key_pressed(KEY_L)
	if l and not _lights_key and layout.lights_shown:
		_lights_req = true
	_lights_key = l
	var t := -1
	for i in 3:
		if Input.is_key_pressed(KEY_1 + i):
			t = i
	if t >= 0 and t != _tool_key and layout.tools_shown:
		_tool_req = t
	_tool_key = t
	return steer
