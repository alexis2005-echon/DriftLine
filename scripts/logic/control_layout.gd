class_name ControlLayout
extends RefCounted
## GDM-03 where the race buttons sit, landscape. One object is shared by the HUD (draws them) and RaceInput (reads the
## fingers), so a picture and its touch area can never disagree. Sizes are fractions of a unit, the safe area's height on a
## 19.5:9 or wider screen: data/feedback.json -> controls.
## The Expressway layout: an arrow in each bottom corner, a Slide button (the handbrake) beside each, a brake above each
## Slide, the nitro over the speed in the middle, the headlights inside the left brake and the pursuit tools above the left
## arrow. Left-handed players get the mirror image; the left arrow stays left of the right one.
## The two slow-motion buttons (left, right) are no HUD-editor items: they are placed last, over whatever steers.

enum {NONE, LEFT, RIGHT, HANDBRAKE, NITRO, LIGHTS, SPIKES, BLOCK, CHOPPER, BRAKE, WHEEL, SPEEDBREAKER}

## What the HUD editor moves (Controls and Parts page 3). "steer" is the left arrow or the wheel, "steer_right" the right
## arrow; tilt has neither. "handbrake" and "brake" are the buttons on the right, "handbrake2" and "brake2" on the left.
const ITEMS: Array[String] = ["steer", "steer_right", "handbrake", "handbrake2", "brake", "brake2", "nitro", "lights", "tools", "gauge", "map"]
## The corners and the top and bottom edge middles of the safe area. No side middles: the thumbs' buttons are stacked from
## the bottom, and holding one from the middle would pull the stack apart on another screen shape.
const ANCHORS: Array[Vector2] = [Vector2(0, 0), Vector2(0.5, 0), Vector2(1, 0), Vector2(0, 1), Vector2(0.5, 1), Vector2(1, 1)]

const BASE_ASPECT := 1080.0 / 2340.0   # a narrower screen is taller in canvas units: the buttons do not grow with it

var left := Rect2()           # the two arrows
var right := Rect2()
var handbrake := Rect2()      # the round buttons are circles inside these squares
var handbrake2 := Rect2()     # the second Slide button, under the other thumb
var brake := Rect2()
var brake2 := Rect2()         # the second brake, under the other thumb
var nitro := Rect2()
var speedbreakers: Array[Rect2] = [Rect2(), Rect2()]   # slow motion, over the left and the right of the screen
var lights := Rect2()
var gauge := Rect2()          # bottom centre, for the speed
var tools: Array[Rect2] = [Rect2(), Rect2(), Rect2()]   # GDM-32 spikes, roadblock, chopper
var tools_shown := false:     # Police Pursuit
	set(on):
		tools_shown = on
		_place_slow()
var nitro_shown := false      # the car has a Nitrous part
var speedbreaker_shown := false   # single-player story mode ONLY
var lights_shown := false     # the lamps are lit and rivals can lose sight of the player

var type := "tap"            # control_type: tap | wheel | tilt
var follow := false          # the wheel appears where the thumb lands
var wheel := Rect2()
var map := Rect2()           # where the HUD's map belongs
var custom: Dictionary = {}  # item -> {a, x, y, s, v}: the player's own layout for this type
var using_custom := false    # false also when the saved one does not fit this screen
var visibility: Dictionary = {}   # item -> 0.3 .. 1
var safe := Rect2()
var unit := 1.0
var defaults: Dictionary = {}     # item -> Rect2 as this screen would place it
var map_default := Rect2()

var _slop := 0.0
var _slow_px := 0.0
var _gap := 0.0
var _slow_up := 0.0


## view: screen size; inset: safe-area insets (left, top, right, bottom); mirrored: the left-handed setting.
func fit(view: Vector2, inset: Vector4, cfg: Dictionary, mirrored: bool = false) -> void:
	safe = Rect2(inset.x, inset.y, view.x - inset.x - inset.z, view.y - inset.y - inset.w)
	var u := minf(safe.size.y, safe.size.x * BASE_ASPECT)
	unit = maxf(u, 1.0)
	var margin := float(cfg.margin) * u
	var gap := float(cfg.gap) * u
	var floor_y := safe.end.y - margin
	var side := float(cfg.side_margin) * u   # further in than the bottom margin: thumbs do not reach into the corners
	var west := safe.position.x + side
	var east := safe.end.x - side
	_slop = float(cfg.touch_slop) * u
	var arrow := Vector2(float(cfg.arrow_width), float(cfg.arrow_height)) * u
	left = Rect2(Vector2(west, floor_y - arrow.y), arrow)
	right = Rect2(Vector2(east - arrow.x, floor_y - arrow.y), arrow)
	var hb := float(cfg.handbrake) * u
	var wd := float(cfg.wheel) * u
	wheel = Rect2(west, floor_y - wd, wd, wd)
	# the two Slide buttons stand inside the arrows, outside the wheel, or in the corners when there is nothing there
	var near_left := float(cfg.handbrake_in) if type == "tap" else (float(cfg.wheel_handbrake_in) if type == "wheel" else 0.0)
	var near_right := float(cfg.handbrake_in) if type == "tap" else 0.0
	handbrake2 = Rect2(west + near_left * u, floor_y - hb, hb, hb)
	handbrake = Rect2(east - near_right * u - hb, floor_y - hb, hb, hb)
	var br := float(cfg.brake) * u
	brake = Rect2(east - float(cfg.brake_in) * u - br, floor_y - float(cfg.brake_up) * u - br, br, br)
	brake2 = Rect2(west + float(cfg.wheel_brake_in if type == "wheel" else cfg.brake_in) * u, brake.position.y, br, br)
	if type == "tilt":   # nothing steers on the screen: the brakes stand beside the Slide buttons
		brake = Rect2(east - float(cfg.tilt_brake_in) * u - br, floor_y - br, br, br)
		brake2 = Rect2(west + float(cfg.tilt_brake_in) * u, floor_y - br, br, br)
	var li := float(cfg.lights) * u
	var li_in := float(cfg.lights_in) if type == "tap" else (float(cfg.wheel_lights_in) if type == "wheel" else float(cfg.tilt_lights_in))
	lights = Rect2(west + li_in * u, floor_y - float(cfg.brake_up) * u - li, li, li)
	var tool := float(cfg.tool) * u
	var row_up := float(cfg.tools_up) if type == "tap" else (float(cfg.wheel_tools_up) if type == "wheel" else float(cfg.brake_up))
	var tools_in := float(cfg.tilt_tools_in) if type == "tilt" else 0.0
	for i in 3:
		tools[i] = Rect2(west + tools_in * u + (tool + gap) * i, floor_y - row_up * u - tool, tool, tool)
	# the map's place is in the top corner (RaceHud's margins and map plate)
	map = Rect2(safe.end.x - float(cfg.map_right_px) - float(cfg.map_w_px), safe.position.y + float(cfg.map_top_px), float(cfg.map_w_px), float(cfg.map_h_px))
	# the speed plate keeps its size in pixels, so its type never shrinks with the buttons
	var gs := Vector2(float(cfg.gauge_w_px), float(cfg.gauge_h_px))
	gauge = Rect2(Vector2(safe.get_center().x - gs.x * 0.5, floor_y - gs.y), gs)
	# the nitro stands over the speed; on a narrow screen the buttons shrink but the plate does not, so it moves up
	var ni := float(cfg.nitro) * u
	nitro = Rect2(safe.get_center().x - ni * 0.5, minf(floor_y - float(cfg.nitro_up) * u, gauge.position.y - gap) - ni, ni, ni)
	_slow_px = float(cfg.speedbreaker) * u
	_gap = gap
	_slow_up = float(cfg.slow_up) * u
	if mirrored:
		var axis := safe.position.x * 2.0 + safe.size.x
		var was_left := left
		left = _mirror(right, axis)
		right = _mirror(was_left, axis)
		var was_hb := handbrake
		handbrake = _mirror(handbrake2, axis)
		handbrake2 = _mirror(was_hb, axis)
		var was_brake := brake
		brake = _mirror(brake2, axis)
		brake2 = _mirror(was_brake, axis)
		nitro = _mirror(nitro, axis)
		lights = _mirror(lights, axis)
		var row := tools.duplicate()
		for i in 3:
			tools[i] = _mirror(row[2 - i], axis)
		wheel = _mirror(wheel, axis)
		map = _mirror(map, axis)
	map_default = map
	defaults = {}
	for item in present():
		defaults[item] = rect_of(item)
	_apply_custom()
	_place_slow()


## Each stands slow_up over what steers on its side: the arrow, the wheel (the other one mirrors it) or, with
## tilt, the outermost button. Whatever is in the way moves it up; with no room above, inward.
func _place_slow() -> void:
	if _slow_px <= 0.0:
		return
	var axis := safe.position.x * 2.0 + safe.size.x
	for i in 2:
		var under: Rect2 = left if i == 0 else right
		if type == "wheel":
			under = wheel
			if (wheel.get_center().x < axis * 0.5) != (i == 0):
				under = _mirror(wheel, axis)
		elif type == "tilt":
			under = handbrake2 if i == 0 else handbrake
			for r: Rect2 in [brake, brake2, handbrake, handbrake2]:
				if (r.position.x < under.position.x) if i == 0 else (r.end.x > under.end.x):
					under = r
		speedbreakers[i] = _free_spot(Rect2(under.get_center().x - _slow_px * 0.5, under.position.y - _slow_up - _slow_px, _slow_px, _slow_px), 1.0 if i == 0 else -1.0)


func _free_spot(from: Rect2, inward: float) -> Rect2:
	var taken: Array[Rect2] = [handbrake, handbrake2, brake, brake2, nitro, lights, gauge, map]
	if type == "tap":
		taken.append_array([left, right])
	elif type == "wheel":
		taken.append(wheel)
	if tools_shown:
		taken.append_array(tools)
	var at := from
	while at.position.y >= safe.position.y:
		var hit: Array[Rect2] = taken.filter(func(r: Rect2) -> bool: return r.intersects(at))
		if hit.is_empty():
			return at
		var top := at.position.y
		for r in hit:
			top = minf(top, r.position.y - _gap - at.size.y)
		at.position.y = top
	at = from
	at.position.y = clampf(at.position.y, safe.position.y, safe.end.y - at.size.y)
	for step in 200:
		if not taken.any(func(r: Rect2) -> bool: return r.intersects(at)):
			return at
		at.position.x += inward * maxf(_gap, 1.0)
	return at


func present() -> Array[String]:
	var out := ITEMS.duplicate()
	if type == "tilt":
		out.erase("steer")
	if type != "tap":
		out.erase("steer_right")
	return out


func rect_of(item: String) -> Rect2:
	match item:
		"steer": return wheel if type == "wheel" else left
		"steer_right": return right
		"handbrake": return handbrake
		"handbrake2": return handbrake2
		"brake": return brake
		"brake2": return brake2
		"nitro": return nitro
		"lights": return lights
		"tools": return tools[0].merge(tools[2]) if tools[0].position.x < tools[2].position.x else tools[2].merge(tools[0])
		"gauge": return gauge
		"map": return map
	return Rect2()


## Moves and scales an item's whole bounding box; the two arrows and the three tools keep their places inside it.
func set_rect(item: String, to: Rect2) -> void:
	var from := rect_of(item)
	if from.size.x <= 0.0 or from.size.y <= 0.0:
		return
	var move := func(r: Rect2) -> Rect2:
		var k := to.size / from.size
		return Rect2(to.position + (r.position - from.position) * k, r.size * k)
	match item:
		"steer":
			if type == "wheel":
				wheel = to
			else:
				left = to
		"steer_right": right = to
		"handbrake": handbrake = to
		"handbrake2": handbrake2 = to
		"brake": brake = to
		"brake2": brake2 = to
		"nitro": nitro = to
		"lights": lights = to
		"tools":
			for i in 3:
				tools[i] = move.call(tools[i])
		"gauge": gauge = to
		"map": map = to


## The corner or edge middle that holds a rect: the nearer side or the middle across, the top only for the upper 40 %.
func anchor_of(r: Rect2) -> int:
	var at := (r.get_center() - safe.position) / safe.size.max(Vector2.ONE)
	var across := 0 if at.x < 0.25 else (2 if at.x > 0.75 else 1)
	return across + (0 if at.y < 0.4 else 3)


## The layout as it stands now, ready to save. x, y: from the anchor to the same point of the item, in units.
func encode() -> Dictionary:
	var out := {}
	for item in present():
		var r := rect_of(item)
		var a := anchor_of(r)
		var off := (r.position + r.size * ANCHORS[a] - safe.position - safe.size * ANCHORS[a]) / unit
		out[item] = {"a": a, "x": off.x, "y": off.y, "s": r.size.x / maxf((defaults[item] as Rect2).size.x, 1.0), "v": float(visibility.get(item, 1.0))}
	return out


## Items that overlap another one or leave the safe area. Empty = the layout may be saved.
func problems() -> Array[String]:
	var bad := {}
	var items := present()
	for i in items.size():
		var a := rect_of(items[i])
		if not safe.grow(0.5).encloses(a):
			bad[items[i]] = true
		for j in range(i + 1, items.size()):
			if a.grow(-0.5).intersects(rect_of(items[j])):
				bad[items[i]] = true
				bad[items[j]] = true
	var out: Array[String] = []
	out.assign(bad.keys())
	return out


## The mirror image of everything as it stands (the editor's Mirror button).
func mirror_all() -> void:
	var axis := safe.position.x * 2.0 + safe.size.x
	var was_left := left
	left = _mirror(right, axis)
	right = _mirror(was_left, axis)
	var was_hb := handbrake
	handbrake = _mirror(handbrake2, axis)
	handbrake2 = _mirror(was_hb, axis)
	var was_brake := brake
	brake = _mirror(brake2, axis)
	brake2 = _mirror(was_brake, axis)
	var row := tools.duplicate()
	for i in 3:
		tools[i] = _mirror(row[2 - i], axis)
	for item: String in ["nitro", "lights", "gauge", "map"]:
		set_rect(item, _mirror(rect_of(item), axis))
	wheel = _mirror(wheel, axis)


## Applied at the end of fit(), so drawing and touch never differ. A layout that overlaps or leaves this screen is not used.
func _apply_custom() -> void:
	using_custom = false
	visibility = {}
	if custom.is_empty():
		return
	var kept := [left, right, wheel, handbrake, brake, nitro, lights, tools.duplicate(), gauge, map, handbrake2, brake2]
	for item in present():
		var c: Variant = custom.get(item)
		if not (c is Dictionary and c.has_all(["a", "x", "y", "s"])):
			continue
		var size: Vector2 = (defaults[item] as Rect2).size * clampf(float(c.s), 0.7, 1.4)
		var k: Vector2 = ANCHORS[clampi(int(c.a), 0, ANCHORS.size() - 1)]
		set_rect(item, Rect2(safe.position + safe.size * k + Vector2(float(c.x), float(c.y)) * unit - size * k, size))
		visibility[item] = clampf(float(c.get("v", 1.0)), 0.3, 1.0)
	if problems().is_empty():
		using_custom = true
		return
	left = kept[0]
	right = kept[1]
	wheel = kept[2]
	handbrake = kept[3]
	brake = kept[4]
	nitro = kept[5]
	lights = kept[6]
	tools.assign(kept[7])
	gauge = kept[8]
	map = kept[9]
	handbrake2 = kept[10]
	brake2 = kept[11]
	visibility = {}


## The button under a point, with a little room around each one for the thumb.
func button_at(p: Vector2) -> int:
	if _on_circle(handbrake, p) or _on_circle(handbrake2, p):
		return HANDBRAKE
	if _on_circle(brake, p) or _on_circle(brake2, p):
		return BRAKE
	if nitro_shown and _on_circle(nitro, p):
		return NITRO
	if speedbreaker_shown and (_on_circle(speedbreakers[0], p) or _on_circle(speedbreakers[1], p)):
		return SPEEDBREAKER
	if lights_shown and _on_circle(lights, p):
		return LIGHTS
	if tools_shown:
		for i in 3:
			if _on_circle(tools[i], p):
				return SPIKES + i
	match type:
		"tap":
			if left.grow(_slop).has_point(p):
				return LEFT
			if right.grow(_slop).has_point(p):
				return RIGHT
		"wheel":
			if _on_circle(wheel, p) or follow and _follow_zone(p):
				return WHEEL
	return NONE


## "Wheel follows the thumb": the lower part of the screen's half that holds the wheel.
func _follow_zone(p: Vector2) -> bool:
	var mid := safe.get_center()
	return p.y > safe.position.y + safe.size.y * 0.35 and (p.x < mid.x - safe.size.x * 0.1) == (wheel.get_center().x < mid.x)


func _on_circle(box: Rect2, p: Vector2) -> bool:
	return p.distance_to(box.get_center()) <= box.size.x * 0.5 + _slop


static func _mirror(box: Rect2, axis: float) -> Rect2:
	return Rect2(axis - box.end.x, box.position.y, box.size.x, box.size.y)
