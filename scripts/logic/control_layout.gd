class_name ControlLayout
extends RefCounted
## GDM-03 where the race buttons sit. One object is shared by the HUD (draws them) and RaceInput (reads the fingers), so a
## picture and its touch area can never disagree. All numbers are fractions of the safe area: data/feedback.json -> controls.

enum {NONE, STEER, HANDBRAKE, NITRO, LIGHTS}

var steer := Rect2()          # the pad; its left half is one arrow, its right half the other
var handbrake := Rect2()      # the round buttons are circles inside these squares
var nitro := Rect2()
var lights := Rect2()
var gauge := Rect2()          # the free space between the two button groups
var notes := Rect2()          # the free space above the gauge: SLOWED, slipstream, the steering hint
var nitro_shown := false      # the car has a Turbo part
var lights_shown := false     # the lamps are lit and rivals can lose sight of the player

var _slop := 0.0


## view: screen size; inset: safe-area insets (left, top, right, bottom); swapped: mirrored for left-handed players.
func fit(view: Vector2, inset: Vector4, cfg: Dictionary, swapped: bool) -> void:
	var safe := Rect2(inset.x, inset.y, view.x - inset.x - inset.z, view.y - inset.y - inset.w)
	var w := safe.size.x
	var margin := float(cfg.margin) * w
	var gap := float(cfg.gap) * w
	var floor_y := safe.end.y - margin
	_slop = float(cfg.touch_slop) * w
	var pad := Vector2(float(cfg.steer_width) * w, float(cfg.steer_height) * safe.size.y)
	steer = Rect2(Vector2(safe.position.x + margin, floor_y - pad.y), pad)
	var hb := float(cfg.handbrake) * w
	handbrake = Rect2(safe.end.x - margin - hb, floor_y - hb, hb, hb)
	var ni := float(cfg.nitro) * w
	nitro = Rect2(handbrake.get_center().x - ni * 0.5, handbrake.position.y - gap - ni, ni, ni)
	var li := float(cfg.lights) * w
	lights = Rect2(steer.position.x, steer.position.y - gap - li, li, li)
	gauge = Rect2(steer.end.x, floor_y - hb, handbrake.position.x - steer.end.x, hb)
	var top := nitro.position.y - ni
	notes = Rect2(lights.end.x + gap, top, nitro.position.x - lights.end.x - gap * 2.0, minf(steer.position.y, handbrake.position.y) - gap - top)
	if swapped:
		var axis := safe.get_center().x * 2.0
		steer.position.x = axis - steer.end.x
		handbrake.position.x = axis - handbrake.end.x
		nitro.position.x = axis - nitro.end.x
		lights.position.x = axis - lights.end.x
		gauge.position.x = axis - gauge.end.x
		notes.position.x = axis - notes.end.x


## The button under a point, with a little room around each one for the thumb.
func button_at(p: Vector2) -> int:
	if _on_circle(handbrake, p):
		return HANDBRAKE
	if nitro_shown and _on_circle(nitro, p):
		return NITRO
	if lights_shown and _on_circle(lights, p):
		return LIGHTS
	if steer.grow(_slop).has_point(p):
		return STEER
	return NONE


## -1 left arrow, +1 right arrow. Anywhere on that side counts, so a thumb may slide off the pad without losing it.
func arrow_at(p: Vector2) -> float:
	return -1.0 if p.x < steer.get_center().x else 1.0


func _on_circle(box: Rect2, p: Vector2) -> bool:
	return p.distance_to(box.get_center()) <= box.size.x * 0.5 + _slop
