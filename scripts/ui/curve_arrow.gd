class_name CurveArrow
extends Control
## UI-22 the corner sign, beside the rear-view mirror: which way the next curve goes, how sharp it is and how far away, on a yellow road
## sign. Its arrow bends more for a sharper curve and the words say it too, so it never relies on colour. Easy curves get
## no sign. The arrow blinks before the curve (at most twice a second) and stays lit in it; Reduced motion never blinks.
## Nothing else on the HUD may cover it. Display only.

const WORDS: Array[String] = ["Easy", "Medium", "Tight", "Hairpin"]
## Right-hand arrows with their dark outline, white so the colour can tint them. A left curve mirrors them.
const ICONS: Array[String] = ["curve_easy", "curve_medium", "curve_tight", "curve_hairpin"]
const WIDTH := 330.0
const HEIGHT := 150.0
const ICON_PX := 112.0

var align := 0.0               # which end of its own box the sign stands at: 0 left, 1 right
var note: Dictionary = {}      # CurveNotes.at(); empty hides it
var _t := 0.0
var _lit := true
var _shown_m := -1
var _shape := Vector2i.ZERO
var _sign := UiTheme.sign_box(UiTheme.YELLOW, UiTheme.INK, 4, 5, 20)


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(WIDTH, HEIGHT)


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


## Where the sign stands on screen now; an empty rect while there is none.
func sign_rect() -> Rect2:
	if note.is_empty():
		return Rect2()
	var w := _width()
	return Rect2(global_position + Vector2((size.x - w) * align, 0.0), Vector2(w, HEIGHT))


func _width() -> float:
	var font := UiTheme.head_font()
	var words_w := maxf(font.get_string_size(WORDS[int(note.severity)], HORIZONTAL_ALIGNMENT_LEFT, -1, UiTheme.fs(42)).x,
		font.get_string_size("000 m", HORIZONTAL_ALIGNMENT_LEFT, -1, UiTheme.fs(34)).x)
	return maxf(WIDTH, ICON_PX + words_w + 62.0)


func show_note(n: Dictionary) -> void:
	if not n.is_empty() and int(n.severity) == 0:
		n = {}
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
	var w := _width()
	var box := Rect2((size.x - w) * align, 0.0, w, HEIGHT)
	draw_style_box(_sign, box)
	var icon := Rect2(box.position + Vector2(20.0, (HEIGHT - ICON_PX) * 0.5), Vector2(ICON_PX, ICON_PX))
	if int(note.side) < 0:
		draw_set_transform(Vector2(icon.position.x * 2.0 + ICON_PX, 0.0), 0.0, Vector2(-1.0, 1.0))
	draw_texture_rect(UiTheme.icon(ICONS[int(note.severity)]), icon, false, UiTheme.faded(UiTheme.INK, 1.0 if _lit else 0.25))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var font := UiTheme.head_font()
	var x := icon.end.x + 18.0
	draw_string(font, Vector2(x, 70.0), WORDS[int(note.severity)], HORIZONTAL_ALIGNMENT_LEFT, -1, UiTheme.fs(42), UiTheme.INK)
	var dist := float(note.dist)
	draw_string(font, Vector2(x, 116.0), "now" if dist <= 0.0 else "%d m" % metres(dist), HORIZONTAL_ALIGNMENT_LEFT, -1, UiTheme.fs(34), UiTheme.INK)
