class_name CurveArrow
extends Control
## UI-22 the rally arrow over the road: which way the next curve goes, how sharp it is and how far away. Its shape bends more
## for a sharper curve and the words say it too, so it never relies on colour. It blinks before the curve (at most twice a
## second) and stays lit in it; Reduced motion never blinks. Display only.

const WORDS: Array[String] = ["Easy", "Medium", "Tight", "Hairpin"]
## Right-hand arrows with their dark outline, white so the colour can tint them. A left curve mirrors them.
const ICONS: Array[String] = ["curve_easy", "curve_medium", "curve_tight", "curve_hairpin"]
const SIZE_PX := 232.0

var note: Dictionary = {}      # CurveNotes.at(); empty hides it
var _t := 0.0
var _lit := true
var _shown_m := -1
var _shape := Vector2i.ZERO
var _pill := StyleBoxFlat.new()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(SIZE_PX, SIZE_PX)
	_pill.bg_color = UiTheme.MAP_BG
	_pill.set_corner_radius_all(UiTheme.RADIUS_CARD)


static func color_of(severity: int) -> Color:
	return [UiTheme.CURVE_EASY, UiTheme.CURVE_MEDIUM, UiTheme.CURVE_TIGHT, UiTheme.CURVE_HAIRPIN][severity]


static func words(n: Dictionary) -> String:
	var way := "right" if int(n.side) > 0 else "left"
	return "%s %s, %s" % [WORDS[int(n.severity)], way, "now" if float(n.dist) <= 0.0 else "%d m" % metres(float(n.dist))]


## Whole tens, so the number does not flicker.
static func metres(dist: float) -> int:
	return maxi(ceili(dist / 10.0) * 10, 10)


## Is the arrow lit at time t? In the curve it always is.
static func lit(t: float, dist: float, cfg: Dictionary, still: bool) -> bool:
	if still or dist <= 0.0:
		return true
	var period := float(cfg.get("blink_s", 1.0)) * (0.5 if dist <= float(cfg.get("near_m", 70.0)) else 1.0)
	return fmod(t, period) < period * 0.6


func show_note(n: Dictionary) -> void:
	var shape := Vector2i(int(n.side), int(n.severity)) if not n.is_empty() else Vector2i.ZERO
	var m := metres(float(n.dist)) if not n.is_empty() and float(n.dist) > 0.0 else 0
	if n.is_empty() != note.is_empty() or shape != _shape or m != _shown_m:
		if shape != _shape:
			_t = 0.0   # a new curve starts lit
		_shape = shape
		_shown_m = m
		queue_redraw()
	note = n


func _process(dt: float) -> void:
	if note.is_empty():
		return
	_t += dt
	var now := lit(_t, float(note.dist), Config.feedback.get("curve_arrow", {}), UiTheme.reduced_motion)
	if now != _lit:
		_lit = now
		queue_redraw()


func _draw() -> void:
	if note.is_empty():
		return
	var sev := int(note.severity)
	var x := (size.x - SIZE_PX) * 0.5
	if int(note.side) < 0:
		draw_set_transform(Vector2(size.x, 0.0), 0.0, Vector2(-1.0, 1.0))
	draw_texture_rect(UiTheme.icon(ICONS[sev]), Rect2(x, 0.0, SIZE_PX, SIZE_PX), false, UiTheme.faded(color_of(sev), 1.0 if _lit else 0.2))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var font := UiTheme.head_font()
	var fsz := UiTheme.fs(48)
	var text := words(note)
	var tw := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz)
	var box := Rect2((size.x - tw.x) * 0.5 - 28.0, SIZE_PX + 6.0, tw.x + 56.0, tw.y + 12.0)
	draw_style_box(_pill, box)
	draw_string(font, Vector2(box.position.x + 28.0, box.position.y + 6.0 + font.get_ascent(fsz)), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, UiTheme.TEXT)
