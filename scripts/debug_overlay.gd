class_name DebugOverlay
extends CanvasLayer
## Debug HUD: FPS, speed, slip angle, drift score, boost + RESET button.
## Plus the GDM-04 AUTO-BRAKE pill and a boost bar at the bottom (no buttons in the swipe zone).

signal reset_pressed

var car: CarController
var swipe: SwipeInput

var _label: Label
var _pill: Label
var _button: Button
var _bar: ProgressBar
var _acc := 0.0


func _ready() -> void:
	layer = 10
	_label = Label.new()
	_label.position = Vector2(24, 60)
	_style(_label, 30)
	add_child(_label)

	_pill = Label.new()
	_pill.text = "AUTO-BRAKE"
	_pill.anchor_left = 0.5
	_pill.anchor_right = 0.5
	_pill.offset_left = -170
	_pill.offset_right = 170
	_pill.offset_top = 330
	_pill.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style(_pill, 40)
	_pill.add_theme_color_override("font_color", Color(1.0, 0.3, 0.2))
	_pill.visible = false
	add_child(_pill)

	_button = Button.new()
	_button.text = "RESET"
	_button.focus_mode = Control.FOCUS_NONE
	_button.anchor_left = 1.0
	_button.anchor_right = 1.0
	_button.offset_left = -264
	_button.offset_right = -24
	_button.offset_top = 60
	_button.offset_bottom = 160
	_button.add_theme_font_size_override("font_size", 34)
	_button.pressed.connect(func() -> void: reset_pressed.emit())
	add_child(_button)

	_bar = ProgressBar.new()
	_bar.anchor_top = 1.0
	_bar.anchor_bottom = 1.0
	_bar.anchor_right = 1.0
	_bar.offset_left = 40
	_bar.offset_right = -40
	_bar.offset_top = -110
	_bar.offset_bottom = -70
	_bar.max_value = 1.0
	_bar.step = 0.001
	_bar.show_percentage = false
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bar)


func _style(l: Label, size: int) -> void:
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 8)


func _process(dt: float) -> void:
	if car == null:
		return
	if swipe:
		swipe.blocked_rects = [_button.get_global_rect()]
	_pill.visible = car.braking
	_bar.value = car.boost.meter
	var flashing := car.boost.flash_left > 0.0 and int(car.boost.flash_left * 20.0) % 2 == 0
	_bar.modulate = Color(1.0, 0.85, 0.2) if car.boost.is_active() else (Color(1, 0.3, 0.3) if flashing else Color.WHITE)
	_acc += dt
	if _acc < 0.1:
		return
	_acc = 0.0
	var m := car.model
	var s := car.scorer
	var vs := "inf" if is_inf(car.v_safe) else "%.1f" % car.v_safe
	_label.text = "FPS %d\nSPEED %.1f m/s  %d km/h\nSLIP %+.1f deg  %s\nSTEER %+.2f   SURF %s\nV_SAFE %s   BRAKE %.1f\nDRIFT x%d  pending %d  banked %d\nDD bonus %d\nBOOST %d%%  %s" % [
		Engine.get_frames_per_second(), m.speed(), int(m.speed() * 3.6),
		m.slip_deg(), "DRIFT" if m.drifting else "grip",
		car.steer, car.surface_name, vs, car.brake_decel,
		s.combo, int(s.pending), int(s.banked), int(s.dd_bonus()),
		int(car.boost.meter * 100.0), ("ACTIVE %.1fs" % car.boost.active_left) if car.boost.is_active() else "",
	]
