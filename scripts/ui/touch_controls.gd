class_name TouchControls
extends Control
## GDM-03 / UI-02 the race buttons: arrows, handbrake, nitro with its boost ring, headlights. Only the picture: the fingers
## are read by RaceInput through the same ControlLayout. Redraws only when something on it changes.

var layout := ControlLayout.new()
var input: RaceInput               # what is pressed right now (null in a preview)
var lights_on := true

var _meter := 0.0                  # 0..1 boost meter
var _ready_to_fire := false
var _firing := false
var _empty_flash := false          # nitro tapped with too little in the meter
var _steer := 0.0
var _handbrake := false
var _nitro := false
var _cfg: Dictionary = {}
var _swapped := false
var _boxes := {}                   # "colour|edge" -> StyleBoxFlat


## Part of the nitro ring that is filled; always 0 without a Turbo.
static func ring_fraction(turbo: bool, meter: float) -> float:
	return clampf(meter, 0.0, 1.0) if turbo else 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	set_anchors_preset(Control.PRESET_FULL_RECT)


func _ready() -> void:
	_cfg = Config.feedback.get("controls", {})
	resized.connect(fit)


## Places every button for this screen. Called on a resize and when the "swap controls" setting changes.
func fit(swapped: bool = _swapped) -> void:
	_swapped = swapped
	layout.fit(size, SafeArea.insets(get_viewport()), _cfg, swapped)
	queue_redraw()


func set_boost(turbo: bool, meter: float, ready_to_fire: bool, firing: bool, empty_flash: bool) -> void:
	if turbo == layout.nitro_shown and meter == _meter and ready_to_fire == _ready_to_fire and firing == _firing and empty_flash == _empty_flash:
		return
	layout.nitro_shown = turbo
	_meter = meter
	_ready_to_fire = ready_to_fire
	_firing = firing
	_empty_flash = empty_flash
	queue_redraw()


func set_headlights(shown: bool, on: bool) -> void:
	if shown == layout.lights_shown and on == lights_on:
		return
	layout.lights_shown = shown
	lights_on = on
	queue_redraw()


func _process(_dt: float) -> void:
	if input == null:
		return
	var nitro := input.holds(ControlLayout.NITRO)
	if input.steer != _steer or input.handbrake != _handbrake or nitro != _nitro:
		_steer = input.steer
		_handbrake = input.handbrake
		_nitro = nitro
		queue_redraw()


func _draw() -> void:
	var edge := float(_cfg.get("edge_px", 5.0))
	# arrows: one dark pad with a line down the middle; the held half lights up
	var pad := layout.steer
	draw_style_box(_box(UiTheme.MAP_BG, UiTheme.HUD_EDGE, UiTheme.RADIUS_CARD), pad)
	var half := Vector2(pad.size.x * 0.5, pad.size.y)
	for side: int in [0, 1]:
		var r := Rect2(pad.position + Vector2(half.x * side, 0.0), half)
		var held := _steer < 0.0 if side == 0 else _steer > 0.0
		if held:
			draw_style_box(_box(UiTheme.CYAN, UiTheme.CYAN_TEXT, UiTheme.RADIUS_CARD), r)
		_icon("arrow_left" if side == 0 else "arrow_right", r, float(_cfg.get("arrow_icon", 0.55)), UiTheme.INK if held else UiTheme.TEXT)
	if _steer == 0.0:
		draw_line(pad.position + Vector2(half.x, edge * 4.0), pad.position + Vector2(half.x, half.y - edge * 4.0), UiTheme.LINE, edge)

	# handbrake
	var c := layout.handbrake.get_center()
	var radius := layout.handbrake.size.x * 0.5
	draw_circle(c, radius, UiTheme.ORANGE_LIP, true, -1.0, true)
	draw_circle(c, radius - edge * 2.0, UiTheme.GOLD if _handbrake else UiTheme.ORANGE, true, -1.0, true)
	var icon_box := Rect2(layout.handbrake.position - Vector2(0.0, radius * 0.24), layout.handbrake.size)
	_icon("handbrake", icon_box, float(_cfg.get("handbrake_icon", 0.42)), UiTheme.INK)
	var font := UiTheme.head_font()
	var fsz := UiTheme.fs(32)
	var tw := font.get_string_size("HANDBRAKE", HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x
	draw_string(font, c + Vector2(-tw * 0.5, radius * 0.48), "HANDBRAKE", HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, UiTheme.INK)

	if layout.nitro_shown:
		var n := layout.nitro.get_center()
		var ring := float(_cfg.get("ring_px", 16.0))
		var nr := layout.nitro.size.x * 0.5
		var hot := _ready_to_fire or _firing
		draw_circle(n, nr, UiTheme.MAP_BG, true, -1.0, true)
		if hot or _nitro:
			draw_circle(n, nr - ring - edge, UiTheme.GOLD if hot else UiTheme.PANEL_LIGHT, true, -1.0, true)
		draw_arc(n, nr - ring * 0.5, 0.0, TAU, 64, UiTheme.WARN if _empty_flash else UiTheme.BOOST_TRACK, ring, true)
		var f := 1.0 if hot else ring_fraction(true, _meter)
		if f > 0.001:
			draw_arc(n, nr - ring * 0.5, -PI * 0.5, -PI * 0.5 + TAU * f, 64, UiTheme.GOLD if hot else UiTheme.CYAN, ring, true)
		_icon("nitro", layout.nitro, float(_cfg.get("nitro_icon", 0.5)), UiTheme.INK if hot else UiTheme.CYAN_TEXT)

	if layout.lights_shown:   # gold with a lit lamp when on; dark with a struck-through lamp when off
		var l := layout.lights.get_center()
		var lr := layout.lights.size.x * 0.5
		draw_circle(l, lr, UiTheme.GOLD_LIP if lights_on else UiTheme.CYAN_TEXT, true, -1.0, true)
		draw_circle(l, lr - edge, UiTheme.GOLD if lights_on else UiTheme.INK, true, -1.0, true)
		_icon("headlight" if lights_on else "headlight_off", layout.lights, float(_cfg.get("lights_icon", 0.6)), UiTheme.INK if lights_on else UiTheme.CYAN_TEXT)


func _icon(icon_name: String, box: Rect2, share: float, color: Color) -> void:
	var px := minf(box.size.x, box.size.y) * share
	draw_texture_rect(UiTheme.icon(icon_name), Rect2(box.get_center() - Vector2(px, px) * 0.5, Vector2(px, px)), false, color)


func _box(fill: Color, edge: Color, radius: int) -> StyleBoxFlat:
	var key := "%s|%s" % [fill.to_html(), edge.to_html()]
	if not _boxes.has(key):
		var sb := StyleBoxFlat.new()
		sb.bg_color = fill
		sb.border_color = edge
		sb.set_border_width_all(int(_cfg.get("edge_px", 5.0)))
		sb.set_corner_radius_all(radius)
		_boxes[key] = sb
	return _boxes[key]
