class_name NetBlend
extends RefCounted
## NET-03 how another player's car is drawn: its last state is moved on along its speed and turn by the age of the message
## (at most extrap_ms), and the car glides to that spot instead of jumping. A gap over snap_m snaps. No news for fade_ms
## fades the car, after drop_ms it is gone. Pure: no node, no clock of its own.

var extrap_ms := 250.0
var blend_ms := 150.0
var snap_m := 8.0
var fade_ms := 400.0
var drop_ms := 15000.0

var last: Dictionary = {}          # the newest state (by its race time)
var _prev: Dictionary = {}
var _rate := 0.0                   # heading change, rad/s, between the last two states
var _heard_ms := 0.0               # race time (local) when the last state arrived
var pos := Vector2.ZERO            # what is shown
var heading := 0.0
var vel := Vector2.ZERO
var shown := false
var snapped := false               # the last step jumped
var _err := Vector2.ZERO           # shown minus target, fading out: a glide that does not lag behind a moving car
var _err_h := 0.0
var _fresh := false
var _rate_was := 0.0
var _prev_rate := 0.0


func configure(c: Dictionary) -> void:
	extrap_ms = float(c.get("extrap_ms", extrap_ms))
	blend_ms = float(c.get("blend_ms", blend_ms))
	snap_m = float(c.get("snap_m", snap_m))
	fade_ms = float(c.get("fade_ms", fade_ms))
	drop_ms = float(c.get("drop_ms", drop_ms))


## A state arrived. Old and repeated states are ignored. now_ms: the local race clock in the same unit as state.t.
func feed(s: Dictionary, now_ms: float) -> bool:
	if not last.is_empty() and int(s.t) <= int(last.t):
		return false
	if not last.is_empty():
		var dt := (int(s.t) - int(last.t)) / 1000.0
		if dt > 0.0 and dt < 1.0:
			_rate = angle_difference(float(last.h), float(s.h)) / dt
		else:
			_rate = 0.0
	_prev = last
	_prev_rate = _rate_was
	_rate_was = _rate
	last = s
	_heard_ms = now_ms
	_fresh = true
	return true


## Where the last state would be by now_ms.
func target(now_ms: float) -> Dictionary:
	return _extrap(last, _rate, now_ms)


func _extrap(st: Dictionary, rate: float, now_ms: float) -> Dictionary:
	if st.is_empty():
		return {}
	var age := clampf(now_ms - float(st.t), 0.0, extrap_ms) / 1000.0
	var v := Vector2(float(st.vx), float(st.vy))
	var h := float(st.h) + clampf(rate, -4.0, 4.0) * age
	return {"pos": Vector2(float(st.x), float(st.y)) + v * age, "h": h, "vel": v}


## One frame. Returns {show, fade, gone}: fade = the car has been quiet for fade_ms.
func step(now_ms: float, dt: float) -> Dictionary:
	snapped = false
	if last.is_empty():
		return {"show": false, "fade": false, "gone": false}
	var quiet := now_ms - _heard_ms
	var t := target(now_ms)
	var jump := not shown or pos.distance_to(t.pos) > snap_m
	if jump or int(last.flags) & NetCodec.F_RESPAWN != 0 and pos.distance_to(t.pos) > 2.0:
		_err = Vector2.ZERO
		_err_h = 0.0
		shown = true
		snapped = true
	elif _fresh:   # a new state moved the target: keep the car where the old state had it and let the difference fade
		var was := _extrap(_prev, _prev_rate, now_ms)
		if was.is_empty():
			was = {"pos": pos, "h": heading}
		_err = was.pos + _err - t.pos
		_err_h = angle_difference(t.h, was.h + _err_h)
	_fresh = false
	var k := exp(-dt * 1000.0 / maxf(blend_ms, 1.0))
	_err *= k
	_err_h *= k
	pos = t.pos + _err
	heading = t.h + _err_h
	vel = t.vel
	return {"show": true, "fade": quiet > fade_ms, "gone": quiet > drop_ms}
