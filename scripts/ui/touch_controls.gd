class_name TouchControls
extends Control
## GDM-03 / UI-02 the race buttons: two steering arrows, the handbrake and the brake, the see-through nitro button with
## its ring of shots, headlights, the pursuit tools. Only the picture: the fingers are read by RaceInput through the same
## ControlLayout. Redraws only when something on it changes.

var layout := ControlLayout.new()
var input: RaceInput               # what is pressed right now (null in a preview)
var lights_on := true

var _shots := 0                    # the Nitrous part's shots, one piece of the ring each
var _left := 0
var _firing := false
var _empty_flash := false          # nitro tapped with no shot left
var _steer := 0.0
var _handbrake := false
var _brake := false
var _cfg: Dictionary = {}
var _mirrored := false
var _tools: Array = []             # GDM-32 per tool: how many are left
var _tool_wait := 0.0              # 0..1 of the pause between two calls
var _tool_busy := -1               # the tool that is out now
var _boxes := {}                   # colour -> StyleBoxFlat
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
		_arrow(layout.left, _steer < 0.0)
		_arrow(layout.right, _steer > 0.0)
	elif layout.type == "wheel":
		_see("steer")
		_wheel_picture()
	_see("handbrake")
	_disc(layout.handbrake, 0.0, UiTheme.TEXT if _handbrake else UiTheme.ORANGE_LIP)
	_disc(layout.handbrake, _edge() * 2.0, UiTheme.GOLD if _handbrake else UiTheme.ORANGE)
	_see("brake")
	_disc(layout.brake, 0.0, UiTheme.TEXT if _brake else UiTheme.WARN_DEEP)
	_disc(layout.brake, _edge() * 2.0, UiTheme.GOLD if _brake else UiTheme.WARN)
	if layout.lights_shown:   # gold with a lit lamp when on; dark with a struck-through lamp when off
		_see("lights")
		_disc(layout.lights, 0.0, UiTheme.GOLD_LIP if lights_on else UiTheme.CYAN_TEXT)
		_disc(layout.lights, _edge(), UiTheme.GOLD if lights_on else UiTheme.INK)
	_see("tools")
	for i in _tools.size():
		var ok := int(_tools[i]) > 0 and _tool_wait <= 0.0
		_disc(layout.tools[i], 0.0, UiTheme.TEXT if ok or i == _tool_busy else UiTheme.HUD_EDGE)
		_disc(layout.tools[i], _edge(), UiTheme.ALERT_BLUE if ok else (UiTheme.GOLD if i == _tool_busy else UiTheme.INK))
	if layout.nitro_shown:
		_see("nitro")
		_nitro_ring()
	if layout.type == "tap":
		_see("steer")
		_icon("arrow_left", layout.left, float(_cfg.get("arrow_icon", 0.6)), UiTheme.INK if _steer < 0.0 else UiTheme.TEXT)
		_icon("arrow_right", layout.right, float(_cfg.get("arrow_icon", 0.6)), UiTheme.INK if _steer > 0.0 else UiTheme.TEXT)
	_see("handbrake")
	_icon("handbrake", Rect2(layout.handbrake.position - Vector2(0.0, layout.handbrake.size.x * 0.12), layout.handbrake.size), float(_cfg.get("handbrake_icon", 0.42)), UiTheme.INK)
	if layout.nitro_shown:
		_see("nitro")
		var share := float(_cfg.get("nitro_icon", 0.5))
		for off: Vector2 in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1)]:
			_icon("nitro", Rect2(layout.nitro.position + off * _edge(), layout.nitro.size), share, UiTheme.INK)
		_icon("nitro", layout.nitro, share, UiTheme.GOLD if _left > 0 or _firing else UiTheme.TEXT)
	if layout.lights_shown:
		_see("lights")
		_icon("headlight" if lights_on else "headlight_off", layout.lights, float(_cfg.get("lights_icon", 0.6)), UiTheme.INK if lights_on else UiTheme.CYAN_TEXT)
	_see("tools")
	for i in _tools.size():
		var gone := int(_tools[i]) <= 0 and i != _tool_busy
		_icon(["tool_spikes", "tool_block", "tool_chopper"][i], layout.tools[i], 0.58, UiTheme.HUD_EDGE if gone else (UiTheme.INK if i == _tool_busy else UiTheme.TEXT))
	for i in _tools.size():
		_tool_count(layout.tools[i], int(_tools[i]))
	_see("handbrake")
	_word(layout.handbrake, "HANDBRAKE", 0.24)
	_see("brake")
	_word(layout.brake, "BRAKE", 0.08)
	_a = 1.0


func _see(item: String) -> void:
	_a = float(layout.visibility.get(item, 1.0))


func _faint(c: Color) -> Color:
	return UiTheme.faded(c, c.a * _a)


## A ring with three spokes, turned as far as the thumb has turned it.
func _wheel_picture() -> void:
	var box := layout.wheel
	if _wheel_at != Vector2.ZERO:
		box.position = _wheel_at - box.size * 0.5
	var c := box.get_center()
	var r := box.size.x * 0.5
	draw_arc(c, r * 0.86, 0.0, TAU, 64, _faint(UiTheme.HUD_GLASS), r * 0.28, true)
	draw_arc(c, r - _edge() * 0.5, 0.0, TAU, 64, _faint(UiTheme.CYAN), _edge(), true)
	var turn := deg_to_rad(_wheel_angle)
	for a: float in [0.0, PI * 0.5, PI]:
		draw_line(c, c + Vector2.from_angle(a + turn) * r * 0.74, _faint(UiTheme.TEXT), _edge() * 2.0, true)
	draw_circle(c, r * 0.18, _faint(UiTheme.CYAN))
	draw_circle(c + Vector2.from_angle(turn - PI * 0.5) * r * 0.86, _edge() * 2.0, _faint(UiTheme.GOLD))   # where "up" is


func _edge() -> float:
	return float(_cfg.get("edge_px", 5.0))


func _arrow(box: Rect2, held: bool) -> void:
	draw_style_box(_box(_faint(UiTheme.CYAN if held else UiTheme.HUD_GLASS)), box)


func _disc(box: Rect2, inset: float, color: Color) -> void:
	draw_texture_rect(UiTheme.icon("disc"), box.grow(-inset), false, _faint(color))


## drop: how far under the middle the word stands, as a share of the button.
func _word(box: Rect2, word: String, drop: float) -> void:
	var font := UiTheme.head_font()
	var fsz := UiTheme.fs(32)
	var want := box.size.x * 0.8   # large text: the word stays inside the button
	fsz = mini(fsz, int(fsz * want / font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x))
	var tw := font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x
	draw_string(font, box.get_center() + Vector2(-tw * 0.5, box.size.x * drop), word, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, _faint(UiTheme.INK))


## How many are left, and the pause as a ring that runs out.
func _tool_count(box: Rect2, left: int) -> void:
	if _tool_wait > 0.0 and left > 0:
		draw_arc(box.get_center(), box.size.x * 0.5 - _edge(), -PI * 0.5, -PI * 0.5 + TAU * _tool_wait, 48, _faint(UiTheme.GOLD), _edge() * 1.6, true)
	var font := UiTheme.head_font()
	var fsz := UiTheme.fs(32)
	var at := box.position + Vector2(box.size.x * 0.84, box.size.y * 0.98)
	draw_string_outline(font, at, str(left), HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, 12, _faint(UiTheme.INK))
	draw_string(font, at, str(left), HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, _faint(UiTheme.TEXT if left > 0 else UiTheme.CYAN_TEXT))


## No disc behind it: a ring with a dark edge, so the road shows through and it still reads on any road. One piece per
## shot, clockwise from the top; a fired piece goes dark.
func _nitro_ring() -> void:
	var n := layout.nitro.get_center()
	var ring := float(_cfg.get("ring_px", 18.0))
	var r := layout.nitro.size.x * 0.5 - ring * 0.5 - _edge()
	if _firing:
		_disc(layout.nitro, ring, UiTheme.faded(UiTheme.GOLD, 0.35))
	_ring_mesh.arc(n, r, 0.0, TAU, 64, _faint(UiTheme.faded(UiTheme.INK, 0.55)), ring + _edge() * 2.0)
	var piece := TAU / maxi(_shots, 1)
	var gap := 0.0 if _shots < 2 else float(_cfg.get("ring_gap_rad", 0.14))
	for i in _shots:
		var from := -PI * 0.5 + piece * i + gap * 0.5
		var color := UiTheme.WARN if _empty_flash else (UiTheme.CYAN if i < _left else UiTheme.HUD_TRACK)
		_ring_mesh.arc(n, r, from, from + piece - gap, 24, _faint(color), ring)
	_ring_mesh.flush(self)   # the whole ring in one draw call


func _icon(icon_name: String, box: Rect2, share: float, color: Color) -> void:
	var px := minf(box.size.x, box.size.y) * share
	draw_texture_rect(UiTheme.icon(icon_name), Rect2(box.get_center() - Vector2(px, px) * 0.5, Vector2(px, px)), false, _faint(color))


func _box(fill: Color) -> StyleBoxFlat:
	if not _boxes.has(fill):
		var sb := StyleBoxFlat.new()
		sb.bg_color = fill
		sb.set_corner_radius_all(UiTheme.RADIUS_CARD * 2)
		_boxes[fill] = sb
	return _boxes[fill]
