class_name SpeedGauge
extends Control
## UI-02 curved speed gauge (UI mockup, race HUD), bottom centre. A dark half-ring with a white speed fill and the speed in
## km/h inside it. A cyan boost arc sits outside it, with a BOOST label and a bolt, and it exists ONLY when the car has a
## Turbo part (no Turbo = no arc, no meter). The red SLOWED tag (a triangle and the word) sits above the arcs, to the right,
## clear of the BOOST label on the left. Display only:
## mouse_filter ignores input, so nothing here is tappable in the swipe zone. Geometry is plain fractions so tests can check
## it without drawing.

const W := 600.0
const H := 420.0
const CENTRE := Vector2(300.0, 380.0)      # centre of the half-ring
const R_SPEED := 240.0
const R_BOOST := 276.0

var speed_kmh := 0.0
var top_kmh := 200.0
var has_turbo := false
var boost := 0.0                          # 0..1 meter
var boost_active := false
var slowed_left := 0.0                    # seconds of the red SLOWED tag still to show
var tag_beside := 0.0                     # > 0: the tag starts this far right of centre (the fixed ring is above)


## Fraction 0..1 of the speed arc that is filled.
static func speed_fraction(kmh: float, top: float) -> float:
	return clampf(kmh / maxf(top, 1.0), 0.0, 1.0)


## Fraction 0..1 of the boost arc; always 0 without a Turbo, so there is nothing to draw.
static func boost_fraction(turbo: bool, meter: float) -> float:
	return clampf(meter, 0.0, 1.0) if turbo else 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size = Vector2(W, H)


func set_state(kmh: float, top: float, turbo: bool, meter: float, active: bool) -> void:
	speed_kmh = kmh
	top_kmh = top
	has_turbo = turbo
	boost = meter
	boost_active = active
	queue_redraw()


func _centre() -> Vector2:
	return CENTRE + Vector2((size.x - W) * 0.5, size.y - H)


## Where the bolt and the word BOOST are drawn, in this control's space.
func boost_label_rect() -> Rect2:
	var c := _centre()
	var word := UiTheme.bold_font().get_string_size("BOOST", HORIZONTAL_ALIGNMENT_LEFT, -1, UiTheme.fs(32)).x
	return Rect2(c + Vector2(-W * 0.5 + 18.0, -R_BOOST - 44.0), Vector2(48.0 + word, 40.0))


## Where the SLOWED tag is drawn, in this control's space.
func slowed_rect() -> Rect2:
	var tw := UiTheme.head_font().get_string_size("SLOWED", HORIZONTAL_ALIGNMENT_LEFT, -1, UiTheme.fs(48)).x
	var left := _centre().x + (tag_beside if tag_beside > 0.0 else 24.0)
	return Rect2(Vector2(left, 0.0), Vector2(tw + 108.0, 76.0))


func _draw() -> void:
	var c := _centre()
	draw_arc(c, R_SPEED, PI, TAU, 48, UiTheme.HUD_TRACK, 56.0, true)                              # dark back arc
	var f := speed_fraction(speed_kmh, top_kmh)
	if f > 0.001:
		draw_arc(c, R_SPEED, PI, PI + PI * f, 48, UiTheme.TEXT, 36.0, true)                       # white speed fill
	var head := UiTheme.head_font()
	var bold := UiTheme.bold_font()
	if has_turbo:                                                                                # boost arc only with a Turbo
		draw_arc(c, R_BOOST, PI, TAU, 48, UiTheme.BOOST_TRACK, 14.0, true)
		var bf := boost_fraction(has_turbo, boost)
		if bf > 0.001:
			draw_arc(c, R_BOOST, PI, PI + PI * bf, 48, UiTheme.GOLD if boost_active else UiTheme.CYAN, 14.0, true)
		var bolt := UiTheme.icon("bolt")
		draw_texture_rect(bolt, Rect2(boost_label_rect().position, Vector2(40, 40)), false, UiTheme.CYAN_TEXT)
		draw_string(bold, c + Vector2(-W * 0.5 + 66.0, -R_BOOST - 12.0), "BOOST", HORIZONTAL_ALIGNMENT_LEFT, -1, UiTheme.fs(32), UiTheme.CYAN_TEXT)
	var num := str(int(speed_kmh))
	var fsz := UiTheme.fs(96)
	var nw := head.get_string_size(num, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x
	var np := c + Vector2(-nw * 0.5, -40.0)
	draw_string_outline(head, np, num, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, UiTheme.OUTLINE * 4, UiTheme.INK)
	draw_string(head, np, num, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, UiTheme.TEXT)
	var unit := "KM/H"
	var usz := UiTheme.fs(32)
	var uw := bold.get_string_size(unit, HORIZONTAL_ALIGNMENT_LEFT, -1, usz).x
	draw_string(bold, c + Vector2(-uw * 0.5, 6.0), unit, HORIZONTAL_ALIGNMENT_LEFT, -1, usz, UiTheme.MUTED)
	if slowed_left > 0.0:                                                                        # SLOWED: a triangle and the word
		var tag := "SLOWED"
		var tsz := UiTheme.fs(48)
		var box := slowed_rect()
		var sb := StyleBoxFlat.new()
		sb.bg_color = UiTheme.INK
		sb.border_color = UiTheme.WARN
		sb.set_border_width_all(4)
		sb.set_corner_radius_all(UiTheme.RADIUS)
		draw_style_box(sb, box)
		draw_texture_rect(UiTheme.icon("tri"), Rect2(box.position + Vector2(20, 16), Vector2(44, 44)), false, UiTheme.penalty_color())
		draw_string(head, box.position + Vector2(76, 56), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, tsz, UiTheme.penalty_color())
