class_name TouchControls
extends Control
## GDM-03 / UI-02 the race buttons: two steering arrows, two Slide buttons (the handbrake) and two brakes, the nitro button
## with its ring of shots, headlights, the pursuit tools. Only the picture: the fingers are read by RaceInput through the same
## ControlLayout. Redraws only when something on it changes.

var layout := ControlLayout.new()
var input: RaceInput               # what is pressed right now (null in a preview)
var lights_on := true

var _shots := 0                    # the Nitrous part's shots, one piece of the ring each
var _left := 0
var _firing := false
var _empty_flash := false          # nitro tapped with no shot left
var _sb_meter := 1.0
var _sb_active := false
var _steer := 0.0
var _handbrake := false
var _brake := false
var _cfg: Dictionary = {}
var _mirrored := false
var _tools: Array = []             # GDM-32 per tool: how many are left
var _tool_wait := 0.0              # 0..1 of the pause between two calls
var _tool_busy := -1               # the tool that is out now
var _boxes := {}                   # [face, ring] -> StyleBoxFlat
var _wheel_angle := 0.0
var _wheel_at := Vector2.ZERO
var _a := 1.0                      # how clear the item being drawn is (the HUD editor's visibility)


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	set_anchors_preset(Control.PRESET_FULL_RECT)


func _ready() -> void:
	_cfg = Config.feedback.get("controls", {})
	resized.connect(fit)


## Places every button for this screen. Called on a resize and when the left-handed setting changes.
func fit(mirrored: bool = _mirrored) -> void:
	_mirrored = mirrored
	_wheel_at = Vector2.ZERO
	layout.fit(size, SafeArea.insets(get_viewport()), _cfg, mirrored)
	queue_redraw()


func set_boost(shown: bool, shots: int, left: int, firing: bool, empty_flash: bool) -> void:
	if shown == layout.nitro_shown and shots == _shots and left == _left and firing == _firing and empty_flash == _empty_flash:
		return
	layout.nitro_shown = shown
	_shots = shots
	_left = left
	_firing = firing
	_empty_flash = empty_flash
	queue_redraw()


func set_speedbreaker(shown: bool, meter: float, active: bool) -> void:
	meter = snappedf(meter, 0.01)
	if shown == layout.speedbreaker_shown and is_equal_approx(meter, _sb_meter) and active == _sb_active:
		return
	layout.speedbreaker_shown = shown
	_sb_meter = meter
	_sb_active = active
	queue_redraw()


func set_headlights(shown: bool, on: bool) -> void:
	if shown == layout.lights_shown and on == lights_on:
		return
	layout.lights_shown = shown
	lights_on = on
	queue_redraw()


## left: calls left per tool; wait 0..1: the pause that still runs; busy: the tool that is out now, -1 none.
func set_tools(left: Array, wait: float, busy: int) -> void:
	wait = snappedf(wait, 0.02)
	if left == _tools and wait == _tool_wait and busy == _tool_busy:
		return
	layout.tools_shown = not left.is_empty()
	_tools = left.duplicate()
	_tool_wait = wait
	_tool_busy = busy
	queue_redraw()


func _process(_dt: float) -> void:
	if input == null:
		return
	var at := input.wheel_centre if layout.follow and input.wheel_angle != 0.0 else Vector2.ZERO
	if input.wheel_angle != _wheel_angle or at != _wheel_at:
		_wheel_angle = input.wheel_angle
		_wheel_at = at
		queue_redraw()
	if input.steer != _steer or input.handbrake != _handbrake or input.brake != _brake:
		_steer = input.steer
		_handbrake = input.handbrake
		_brake = input.brake
		queue_redraw()


## Discs first, then icons, then words: the same picture drawn in a row costs one draw call.
var _ring_mesh := HudMesh.new()


func _draw() -> void:
	if layout.handbrake.size.x <= 0.0:
		return   # not fitted to a screen yet
	if layout.type == "tap":
		_see("steer")
		_square(layout.left, _steer < 0.0, UiTheme.HUD_PLATE)
		_see("steer_right")
		_square(layout.right, _steer > 0.0, UiTheme.HUD_PLATE)
	elif layout.type == "wheel":
		_see("steer")
		_wheel_picture()
	_see("tools")
	for i in _tools.size():
		var ok := int(_tools[i]) > 0 and _tool_wait <= 0.0
		_square(layout.tools[i], i == _tool_busy, UiTheme.BLUE if ok else UiTheme.HUD_PLATE)
	for pair: Array in _slides():
		_see(pair[0])
		_disc(pair[1], 0.0, UiTheme.WHITE if _handbrake else UiTheme.YELLOW)
		_disc(pair[1], _edge(), UiTheme.INK)
		_disc(pair[1], _edge() * 2.0, UiTheme.WHITE if _handbrake else UiTheme.YELLOW)
	for pair: Array in _brakes():
		_see(pair[0])
		_disc(pair[1], 0.0, UiTheme.RED)
		_disc(pair[1], _edge(), UiTheme.WHITE)
		_disc(pair[1], _edge() * 2.0, UiTheme.RED.lerp(UiTheme.WHITE, 0.45 if _brake else 0.0))
	if layout.lights_shown:   # a white button with the lamp when on; a dark one with a struck-through lamp when off
		_see("lights")
		_disc(layout.lights, 0.0, UiTheme.WHITE)
		if not lights_on:
			_disc(layout.lights, _edge(), UiTheme.HUD_PLATE)
	if layout.nitro_shown:
		_see("nitro")
		_nitro_ring()
	if layout.speedbreaker_shown:
		_a = 1.0
		for box: Rect2 in layout.speedbreakers:
			_speedbreaker_ring(box)
	if layout.type == "tap":
		var share := float(_cfg.get("arrow_icon", 0.42))
		_see("steer")
		_icon("left", layout.left, share, UiTheme.INK if _steer < 0.0 else UiTheme.WHITE)
		_see("steer_right")
		_icon("right", layout.right, share, UiTheme.INK if _steer > 0.0 else UiTheme.WHITE)
	for pair: Array in _slides():
		_see(pair[0])
		_icon("hb", _lifted(pair[1]), float(_cfg.get("handbrake_icon", 0.4)), UiTheme.INK)
	if layout.nitro_shown:
		_see("nitro")
		_icon("nos", layout.nitro, float(_cfg.get("nitro_icon", 0.44)), UiTheme.YELLOW if _left > 0 or _firing else UiTheme.WHITE)
	if layout.speedbreaker_shown:
		_a = 1.0
		for box: Rect2 in layout.speedbreakers:
			_word(box, "Slow", 0.14, Color("#6ef2ff") if _sb_active else UiTheme.WHITE)
	if layout.lights_shown:
		_see("lights")
		_icon("light" if lights_on else "loff", layout.lights, float(_cfg.get("lights_icon", 0.56)), UiTheme.INK if lights_on else UiTheme.WHITE)
	_see("tools")
	for i in _tools.size():
		var gone := int(_tools[i]) <= 0 and i != _tool_busy
		_icon(["spike", "block", "heli"][i], layout.tools[i], 0.55, UiTheme.MUTED if gone else (UiTheme.INK if i == _tool_busy else UiTheme.WHITE))
	for i in _tools.size():
		_tool_count(layout.tools[i], int(_tools[i]))
	for pair: Array in _slides():
		_see(pair[0])
		_word(pair[1], "Slide", 0.3, UiTheme.INK)
	for pair: Array in _brakes():
		_see(pair[0])
		_word(pair[1], "Brake", 0.08, UiTheme.WHITE)
	_a = 1.0


func _slides() -> Array:
	return [["handbrake", layout.handbrake], ["handbrake2", layout.handbrake2]]


func _brakes() -> Array:
	return [["brake", layout.brake], ["brake2", layout.brake2]]


## The Slide icon stands a little above the middle, over its word.
func _lifted(box: Rect2) -> Rect2:
	return Rect2(box.position - Vector2(0.0, box.size.x * 0.13), box.size)


func _see(item: String) -> void:
	_a = float(layout.visibility.get(item, 1.0))


func _faint(c: Color) -> Color:
	return UiTheme.faded(c, c.a * _a)


## A dark disc with a white ring and three spokes, turned as far as the thumb has turned it.
func _wheel_picture() -> void:
	var box := layout.wheel
	if _wheel_at != Vector2.ZERO:
		box.position = _wheel_at - box.size * 0.5
	var c := box.get_center()
	var r := box.size.x * 0.5
	_disc(box, 0.0, UiTheme.HUD_PLATE)
	draw_arc(c, r * 0.82, 0.0, TAU, 64, _faint(UiTheme.WHITE), r * 0.2, true)
	var turn := deg_to_rad(_wheel_angle)
	for a: float in [0.0, PI * 0.5, PI]:
		draw_line(c, c + Vector2.from_angle(a + turn) * r * 0.74, _faint(UiTheme.WHITE), r * 0.18, true)
	draw_circle(c, r * 0.18, _faint(UiTheme.WHITE))
	draw_circle(c + Vector2.from_angle(turn - PI * 0.5) * r * 0.82, _edge() * 1.6, _faint(UiTheme.YELLOW))   # where "up" is


func _edge() -> float:
	return float(_cfg.get("edge_px", 5.0))


## A square button: a dark face with a white ring, white while it is held.
func _square(box: Rect2, held: bool, face: Color) -> void:
	draw_style_box(_box(_faint(UiTheme.WHITE if held else face), _faint(UiTheme.WHITE)), box)


func _disc(box: Rect2, inset: float, color: Color) -> void:
	draw_texture_rect(UiTheme.icon("disc"), box.grow(-inset), false, _faint(color))


## drop: how far under the middle the word stands, as a share of the button.
func _word(box: Rect2, word: String, drop: float, color: Color) -> void:
	var font := UiTheme.head_font()
	var fsz := UiTheme.fs(34)
	var want := box.size.x * 0.8   # large text: the word stays inside the button
	fsz = mini(fsz, int(fsz * want / font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x))
	var tw := font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x
	draw_string(font, box.get_center() + Vector2(-tw * 0.5, box.size.x * drop), word, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, _faint(color))


## How many are left, and the pause as a ring that runs out.
func _tool_count(box: Rect2, left: int) -> void:
	if _tool_wait > 0.0 and left > 0:
		draw_arc(box.get_center(), box.size.x * 0.5 - _edge() * 2.0, -PI * 0.5, -PI * 0.5 + TAU * _tool_wait, 48, _faint(UiTheme.YELLOW), _edge() * 1.6, true)
	var font := UiTheme.head_font()
	var fsz := UiTheme.fs(30)
	var at := box.position + Vector2(box.size.x * 0.78, box.size.y * 0.2)
	draw_string_outline(font, at, str(left), HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, 14, _faint(UiTheme.INK))
	draw_string(font, at, str(left), HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, _faint(UiTheme.WHITE if left > 0 else UiTheme.MUTED))


## A dark disc, and round it one piece of ring per shot, clockwise from the top; a fired piece goes grey.
func _nitro_ring() -> void:
	var n := layout.nitro.get_center()
	var ring := float(_cfg.get("ring_px", 18.0))
	var r := layout.nitro.size.x * 0.5 - ring * 0.5
	_disc(layout.nitro, ring, UiTheme.faded(UiTheme.YELLOW, 0.5) if _firing else UiTheme.HUD_PLATE)
	var piece := TAU / maxi(_shots, 1)
	var gap := 0.0 if _shots < 2 else float(_cfg.get("ring_gap_rad", 0.14))
	for i in _shots:
		var from := -PI * 0.5 + piece * i + gap * 0.5
		var color := UiTheme.RED if _empty_flash else (UiTheme.YELLOW if i < _left else UiTheme.LINE)
		_ring_mesh.arc(n, r, from, from + piece - gap, 24, _faint(color), ring)
	_ring_mesh.flush(self)   # the whole ring in one draw call


## Speedbreaker button: dark disc with radial meter arc (electric cyan when active, gold/cyan when ready).
func _speedbreaker_ring(box: Rect2) -> void:
	var c := box.get_center()
	var ring := maxf(float(_cfg.get("ring_px", 18.0)) * 0.72, 8.0)
	var r := box.size.x * 0.5 - ring * 0.5
	var active_fill := Color(0.15, 0.72, 0.92, 0.55) if _sb_active else UiTheme.HUD_PLATE
	_disc(box, ring, active_fill)
	var bg_col := Color(0.25, 0.28, 0.34, 0.7)
	draw_arc(c, r, 0.0, TAU, 36, bg_col, ring, true)
	if _sb_meter > 0.01:
		var col := Color("#4cebff") if _sb_active else (Color("#7ce8ff") if _sb_meter >= 0.15 else UiTheme.MUTED)
		draw_arc(c, r, -PI * 0.5, -PI * 0.5 + TAU * clampf(_sb_meter, 0.0, 1.0), 36, col, ring, true)


func _icon(icon_name: String, box: Rect2, share: float, color: Color) -> void:
	var px := minf(box.size.x, box.size.y) * share
	draw_texture_rect(UiTheme.icon(icon_name), Rect2(box.get_center() - Vector2(px, px) * 0.5, Vector2(px, px)), false, _faint(color))


func _box(fill: Color, ring: Color) -> StyleBoxFlat:
	var key := [fill, ring]
	if not _boxes.has(key):
		var sb := StyleBoxFlat.new()
		sb.bg_color = fill
		sb.border_color = ring
		sb.set_border_width_all(int(_edge()))
		sb.set_corner_radius_all(26)
		_boxes[key] = sb
	return _boxes[key]
