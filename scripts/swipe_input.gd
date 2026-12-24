class_name SwipeInput
extends Node
## GDM-03 swipe-only steering. First finger steers by horizontal offset from touch-down;
## a second finger touching down fires Boost (GDM-06). Mouse is emulated as touch in the editor.
## With `fixed`, the offset is measured from the ring centre and only a touch near the ring takes hold.
## The headlight button (GDM-15) is handled here by its rectangle: a touch on it never steers or boosts.
## Desktop debug: A/D or arrows steer, Space = handbrake, Shift = nitro, L toggles the headlights.

var steer := 0.0
var handbrake := false
var cfg: Dictionary = {}
var blocked_rects: Array[Rect2] = []
var lights_rect := Rect2()    # the headlight button on screen (empty = no button)
var touch_origin := Vector2.ZERO
var touch_pos := Vector2.ZERO
var touching := false
var enabled := true
var fixed := false      # setting steer_control == "fixed"
var ring: Dictionary = {}   # data/feedback.json -> steering_ring

var _finger := -1
var _release_from := 0.0
var _boost_req := false
var _shift_was := false
var _lights_req := false
var _l_was := false


func reset() -> void:
	steer = 0.0
	_finger = -1
	touching = false
	_boost_req = false
	_lights_req = false


func ring_radius() -> float:
	return SwipeSteer.ring_radius(get_viewport().get_visible_rect().size.x, float(cfg.get("full_lock", 0.28)), float(ring.get("scale", 0.4)))


## Where the fixed ring sits on this screen.
func ring_centre() -> Vector2:
	return SwipeSteer.ring_centre(get_viewport().get_visible_rect().size, SafeArea.insets(get_viewport()).w, float(ring.get("fixed_bottom_px", 460.0)))


func consume_boost() -> bool:
	var r := _boost_req
	_boost_req = false
	return r


func consume_lights() -> bool:
	var r := _lights_req
	_lights_req = false
	return r


func _input(event: InputEvent) -> void:
	if not enabled:
		return
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.pressed:
			if lights_rect.has_area() and lights_rect.has_point(t.position):
				_lights_req = true
				return
			if _blocked(t.position):
				return
			if _finger == -1:
				if fixed and not SwipeSteer.grabs(t.position, ring_centre(), ring_radius(), float(ring.get("grab_scale", 1.75))):
					return
				_finger = t.index
				touch_origin = t.position
				touch_pos = t.position
				touching = true
			elif t.index != _finger:
				_boost_req = true
		elif t.index == _finger:
			_finger = -1
			touching = false
			_release_from = steer
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if d.index == _finger:
			touch_pos = d.position


func _blocked(p: Vector2) -> bool:
	for r in blocked_rects:
		if r.has_point(p):
			return true
	return false


## Called once per physics tick by the car. Returns steer s in [-1, 1].
func poll(dt: float) -> float:
	if not enabled:
		steer = 0.0
		handbrake = false
		return 0.0
	var kb := 0.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		kb -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		kb += 1.0
	handbrake = Input.is_key_pressed(KEY_SPACE)
	var space := Input.is_key_pressed(KEY_SHIFT)
	if space and not _shift_was:
		_boost_req = true
	_shift_was = space
	var l := Input.is_key_pressed(KEY_L)
	if l and not _l_was and lights_rect.has_area():
		_lights_req = true
	_l_was = l

	if _finger != -1:
		var width := maxf(get_viewport().get_visible_rect().size.x, 1.0)
		steer = SwipeSteer.steer_from_offset(
			(touch_pos.x - (ring_centre().x if fixed else touch_origin.x)) / width,
			float(cfg.get("dead_zone", 0.04)), float(cfg.get("full_lock", 0.28)),
			float(cfg.get("curve_exp", 1.35)), float(cfg.get("sensitivity", 1.0)))
		_release_from = steer
	elif kb != 0.0:
		steer = move_toward(steer, kb, float(cfg.get("keyboard_ramp_per_s", 6.0)) * dt)
		_release_from = steer
	else:
		steer = SwipeSteer.ease_release(steer, _release_from, dt, float(cfg.get("release_ease_s", 0.12)))
	return steer
