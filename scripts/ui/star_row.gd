class_name StarRow
extends Control
## UI-06 star rating: three stars drawn as polygons (no font glyphs), earned ones gold and the rest dark. Stars appear one
## by one (star_gap_s apart) with a small pop (star_pop_s); with Reduced motion they all show at once. Display only.

const POINTS := 5

var earned := 0
var bits := -1               # GDM-22: which stars are gold, when they are not simply the first ones
var reveal_t := 0.0          # seconds since the reveal started
var pop_s := 0.18
var gap_s := 0.22
var instant := false


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(420, 120)


## How many stars are visible at time t (0..3). Pure.
static func shown_at(t: float, gap: float, instant_mode: bool) -> int:
	if instant_mode:
		return 3
	return clampi(int(floor(t / maxf(gap, 0.001))) + 1, 0, 3) if t >= 0.0 else 0


## Pop scale of star i at time t: 0 before it appears, overshoot to 1.25 then settle to 1. Pure.
static func pop_scale(i: int, t: float, gap: float, pop: float, instant_mode: bool) -> float:
	if instant_mode:
		return 1.0
	var local := t - float(i) * gap
	if local < 0.0:
		return 0.0
	var k := clampf(local / maxf(pop, 0.001), 0.0, 1.0)
	return lerpf(0.0, 1.0, k) + sin(k * PI) * 0.25


func _process(dt: float) -> void:
	reveal_t += dt
	queue_redraw()


func _draw() -> void:
	var cell := size.x / 3.0
	var r := minf(cell, size.y) * 0.42
	for i in 3:
		var c := Vector2(cell * (i + 0.5), size.y * 0.5)
		var s := pop_scale(i, reveal_t, gap_s, pop_s, instant)
		if s <= 0.0:
			continue
		var gold := i < earned if bits < 0 else bits & (1 << i) != 0
		var pts := PackedVector2Array()
		for k in POINTS * 2:
			var a := -PI * 0.5 + PI * k / POINTS
			var rr := r * s * (1.0 if k % 2 == 0 else 0.45)
			pts.append(c + Vector2(cos(a), sin(a)) * rr)
		draw_colored_polygon(pts, UiTheme.GOLD if gold else UiTheme.PANEL_LIGHT)
		pts.append(pts[0])
		draw_polyline(pts, UiTheme.INK, 3.0, true)
