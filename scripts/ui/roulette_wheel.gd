class_name RouletteWheel
extends Control
## UI-05 roulette wheel: one wedge per outcome, a pointer at the top. spin_to() turns it with a tick for every wedge that
## passes the pointer and lands on the outcome the roulette already decided. Reduced motion: no spin, it just jumps to the
## result. Display only. The maths (target angle, wedge under the pointer) is pure so it can be tested.

signal tick
signal finished

const SPIN_S := 1.6
const EXTRA_TURNS := 3

var outcomes: Array = []      # data/roulette.json outcomes
var rotation_rad := 0.0
var _spinning := false
var _last_seg := -1
var _tween: Tween


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(440, 440)


## Index of the wedge under the pointer (top) for a wheel rotation. Pure. Wedge i is centred (i + 0.5) segments clockwise
## from the top when the rotation is 0.
static func segment_at(rotation: float, n: int) -> int:
	var seg := TAU / maxf(n, 1)
	var a := fposmod(-rotation, TAU)
	return int(floor(a / seg)) % maxi(n, 1)


## Rotation that parks wedge `index` centred under the pointer after `turns` full turns. Pure.
static func target_rotation(index: int, n: int, turns: int) -> float:
	var seg := TAU / maxf(n, 1)
	return -(float(index) + 0.5) * seg + float(turns) * TAU


func is_spinning() -> bool:
	return _spinning


func index_of(outcome_id: String) -> int:
	for i in outcomes.size():
		if str(outcomes[i].id) == outcome_id:
			return i
	return 0


## Spins to an outcome id. Emits tick per wedge crossed and finished at the end.
func spin_to(outcome_id: String) -> void:
	var idx := index_of(outcome_id)
	var final := target_rotation(idx, outcomes.size(), EXTRA_TURNS)
	if UiTheme.reduced_motion or outcomes.is_empty():
		rotation_rad = final
		queue_redraw()
		finished.emit()
		return
	_spinning = true
	_last_seg = segment_at(rotation_rad, outcomes.size())
	var start := fposmod(rotation_rad, TAU)
	rotation_rad = start
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	_tween.tween_method(_set_rotation, start, final - TAU * 0.0, SPIN_S)
	_tween.tween_callback(func() -> void:
		_spinning = false
		finished.emit())


func _set_rotation(r: float) -> void:
	rotation_rad = r
	var seg := segment_at(r, outcomes.size())
	if seg != _last_seg:
		_last_seg = seg
		tick.emit()
	queue_redraw()


## Short wedge text: every wedge has a word, so colour is never the only carrier.
static func short_label(id: String) -> String:
	match id:
		"dd_small":
			return "500 DD"
		"dd_large":
			return "BIG DD"
		"sport_part":
			return "SPORT"
		"pro_part":
			return "PRO"
		"gold_refund":
			return "GOLD"
		"kit":
			return "KIT"
		"xp_booster":
			return "XP x2"
		"wizard":
			return "WIZARD"
	return id.to_upper()


func _wedge_color(o: Dictionary, _i: int) -> Color:
	match str(o.id):
		"wizard":
			return UiTheme.WHITE
		"pro_part":
			return UiTheme.TIERS["B"]
		"sport_part":
			return UiTheme.BOOST_TEXT
		"dd_small":
			return UiTheme.YELLOW
		"dd_large":
			return UiTheme.TIERS["A"]
		"gold_refund":
			return UiTheme.YELLOW
		"kit":
			return UiTheme.TIERS["D"]
	return UiTheme.TIERS["F"]


func _draw() -> void:
	var n := outcomes.size()
	if n == 0:
		return
	var c := size * 0.5
	var r := minf(size.x, size.y) * 0.46
	var seg := TAU / n
	for i in n:
		var a0 := -PI * 0.5 + rotation_rad + seg * i
		var pts := PackedVector2Array([c])
		for k in 13:
			var a := a0 + seg * k / 12.0
			pts.append(c + Vector2(cos(a), sin(a)) * r)
		draw_colored_polygon(pts, _wedge_color(outcomes[i], i))
		draw_polyline(pts, UiTheme.INK, 2.0)
		var mid := a0 + seg * 0.5
		var label := short_label(str(outcomes[i].id))
		var fsz := UiTheme.fs(28)
		var font := UiTheme.head_font()
		var w := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x
		draw_set_transform(c, mid)   # along the radius, so a long word fits a small wheel
		draw_string(font, Vector2(r * 0.58 - w * 0.5, fsz * 0.35), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, UiTheme.INK)
		draw_set_transform(Vector2.ZERO)
	draw_circle(c, r * 0.12, UiTheme.INK)
	draw_arc(c, r, 0.0, TAU, 64, UiTheme.INK, 12.0, true)
	draw_arc(c, r + 10.0, 0.0, TAU, 64, UiTheme.YELLOW, 6.0, true)
	var tip := c + Vector2(0, -r + 40.0)                                   # the pointer at the top, pointing down onto the wheel
	draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-44, -80), tip + Vector2(44, -80)]), UiTheme.YELLOW)
