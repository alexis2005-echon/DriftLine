class_name ControlLayout
extends RefCounted
## GDM-03 where the race buttons sit, landscape. One object is shared by the HUD (draws them) and RaceInput (reads the
## fingers), so a picture and its touch area can never disagree. Sizes are fractions of a unit, the safe area's height on a
## 19.5:9 or wider screen: data/feedback.json -> controls.
## Both arrows are bottom left, under one thumb. The handbrake is bottom right with the brake to its left, the nitro above
## both and the headlights beside it. The pursuit tools are a row above the steering. The speed stands bottom centre.
## Left-handed players get the mirror image; the left arrow stays left of the right one.

enum {NONE, LEFT, RIGHT, HANDBRAKE, NITRO, LIGHTS, SPIKES, BLOCK, CHOPPER, BRAKE, WHEEL}

## What the HUD editor moves (Controls and Parts page 3). "steer" is the arrows or the wheel; tilt has neither.
const ITEMS: Array[String] = ["steer", "handbrake", "brake", "nitro", "lights", "tools", "gauge", "map"]
## The corners and the top and bottom edge middles of the safe area. No side middles: the thumbs' buttons are stacked from
## the bottom, and holding one from the middle would pull the stack apart on another screen shape.
const ANCHORS: Array[Vector2] = [Vector2(0, 0), Vector2(0.5, 0), Vector2(1, 0), Vector2(0, 1), Vector2(0.5, 1), Vector2(1, 1)]

const BASE_ASPECT := 1080.0 / 2340.0   # a narrower screen is taller in canvas units: the buttons do not grow with it

var left := Rect2()           # the two arrows
var right := Rect2()
var handbrake := Rect2()      # the round buttons are circles inside these squares
var brake := Rect2()
var nitro := Rect2()
var lights := Rect2()
var gauge := Rect2()          # bottom centre, for the speed
var tools: Array[Rect2] = [Rect2(), Rect2(), Rect2()]   # GDM-32 spikes, roadblock, chopper
var tools_shown := false      # Police Pursuit
var nitro_shown := false      # the car has a Nitrous part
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


## view: screen size; inset: safe-area insets (left, top, right, bottom); mirrored: the left-handed setting.
func fit(view: Vector2, inset: Vector4, cfg: Dictionary, mirrored: bool = false) -> void:
	safe = Rect2(inset.x, inset.y, view.x - inset.x - inset.z, view.y - inset.y - inset.w)
	var u := minf(safe.size.y, safe.size.x * BASE_ASPECT)
	unit = maxf(u, 1.0)
	var margin := float(cfg.margin) * u
	var gap := float(cfg.gap) * u
	var floor_y := safe.end.y - margin
	_slop = float(cfg.touch_slop) * u
	var arrow := Vector2(float(cfg.arrow_width), float(cfg.arrow_height)) * u
	left = Rect2(Vector2(safe.position.x + margin, floor_y - arrow.y), arrow)
	right = Rect2(Vector2(left.end.x + float(cfg.arrow_gap) * u, left.position.y), arrow)
	var hb := float(cfg.handbrake) * u
	handbrake = Rect2(safe.end.x - margin - hb, floor_y - hb, hb, hb)
	var br := float(cfg.brake) * u
	brake = Rect2(handbrake.position.x - gap - br, floor_y - br, br, br)
	var ni := float(cfg.nitro) * u
	nitro = Rect2((brake.position.x + handbrake.end.x - ni) * 0.5, handbrake.position.y - gap - ni, ni, ni)
	var li := float(cfg.lights) * u
	lights = Rect2(nitro.position.x - gap - li, nitro.get_center().y - li * 0.5, li, li)
	var wd := float(cfg.wheel) * u
	wheel = Rect2(safe.position.x + margin, floor_y - wd, wd, wd)
	if type == "tilt":   # the left thumb is free: the brake moves there
		brake = Rect2(safe.position.x + margin, floor_y - br, br, br)
	var row_y := left.position.y - gap * 2.0 - li
	if type == "wheel":
		row_y = wheel.position.y - gap - li
	elif type == "tilt":
		row_y = brake.position.y - gap - li
	for i in 3:
		tools[i] = Rect2(left.position.x + (li + gap) * i, row_y, li, li)
	# the map's place is under the race bar's right end (RaceHud's margins and map size)
	map = Rect2(safe.end.x - float(cfg.map_right_px) - float(cfg.map_w_px), safe.position.y + float(cfg.map_top_px), float(cfg.map_w_px), float(cfg.map_h_px))
	var gw := float(cfg.gauge_width) * u
	var gh := float(cfg.gauge_height) * u
	gauge = Rect2(safe.get_center().x - gw * 0.5, floor_y - gh, gw, gh)
	if mirrored:
		var axis := safe.position.x * 2.0 + safe.size.x
		var was_left := left
		left = _mirror(right, axis)
		right = _mirror(was_left, axis)
		handbrake = _mirror(handbrake, axis)
		brake = _mirror(brake, axis)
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


func present() -> Array[String]:
	var out := ITEMS.duplicate()
	if type == "tilt":
		out.erase("steer")
	return out


func rect_of(item: String) -> Rect2:
	match item:
		"steer": return wheel if type == "wheel" else left.merge(right)
		"handbrake": return handbrake
		"brake": return brake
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
				left = move.call(left)
				right = move.call(right)
		"handbrake": handbrake = to
		"brake": brake = to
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
	var row := tools.duplicate()
	for i in 3:
		tools[i] = _mirror(row[2 - i], axis)
	for item: String in ["handbrake", "brake", "nitro", "lights", "gauge", "map"]:
		set_rect(item, _mirror(rect_of(item), axis))
	wheel = _mirror(wheel, axis)


## Applied at the end of fit(), so drawing and touch never differ. A layout that overlaps or leaves this screen is not used.
func _apply_custom() -> void:
	using_custom = false
	visibility = {}
	if custom.is_empty():
		return
	var kept := [left, right, wheel, handbrake, brake, nitro, lights, tools.duplicate(), gauge, map]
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
	visibility = {}


## The button under a point, with a little room around each one for the thumb.
func button_at(p: Vector2) -> int:
	if _on_circle(handbrake, p):
		return HANDBRAKE
	if _on_circle(brake, p):
		return BRAKE
	if nitro_shown and _on_circle(nitro, p):
		return NITRO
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
