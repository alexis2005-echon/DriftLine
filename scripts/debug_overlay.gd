class_name DebugOverlay
extends CanvasLayer
## Debug HUD: FPS / draw calls, speed, slip angle, drift score, boost + MENU / TUNE / RESET buttons,
## the tuning panel, the AUTO-BRAKE pill and a boost bar (bottom, no buttons in the swipe zone).

signal reset_pressed
signal menu_pressed
signal tuning_changed

var car: CarController
var swipe: SwipeInput

var _label: Label
var _pill: Label
var _bar: ProgressBar
var _reset: Button
var _tune: Button
var _menu: Button
var _panel: TuningPanel
var _rects: Array[Rect2] = [Rect2(), Rect2(), Rect2(), Rect2()]
var _acc := 0.0


func _ready() -> void:
	layer = 10
	var inset := SafeArea.insets(get_viewport())
	var top := 50.0 + inset.y
	_label = Label.new()
	_label.position = Vector2(24 + inset.x, top)
	_style(_label, 26)
	add_child(_label)

	_pill = Label.new()
	_pill.text = "AUTO-BRAKE"
	_pill.anchor_left = 0.5
	_pill.anchor_right = 0.5
	_pill.offset_left = -170
	_pill.offset_right = 170
	_pill.offset_top = 420
	_pill.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style(_pill, 40)
	_pill.add_theme_color_override("font_color", Color(1.0, 0.3, 0.2))
	_pill.visible = false
	add_child(_pill)

	_reset = _top_button("RESET", 0, top, inset.z)
	_reset.pressed.connect(func() -> void: reset_pressed.emit())
	_tune = _top_button("TUNE", 1, top, inset.z)
	_tune.pressed.connect(func() -> void: _panel.visible = not _panel.visible)
	_menu = _top_button("MENU", 2, top, inset.z)
	_menu.pressed.connect(func() -> void: menu_pressed.emit())

	_panel = TuningPanel.new()
	_panel.offset_top = top + 120.0
	_panel.changed.connect(func() -> void: tuning_changed.emit())
	_panel.visible = OS.get_cmdline_user_args().has("tune=1")
	add_child(_panel)

	_bar = ProgressBar.new()
	_bar.anchor_top = 1.0
	_bar.anchor_bottom = 1.0
	_bar.anchor_right = 1.0
	_bar.offset_left = 40
	_bar.offset_right = -40
	_bar.offset_top = -110 - inset.w
	_bar.offset_bottom = -70 - inset.w
	_bar.max_value = 1.0
	_bar.step = 0.001
	_bar.show_percentage = false
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bar)


## index 0 = rightmost.
func _top_button(text: String, index: int, top: float, inset_right: float) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.anchor_left = 1.0
	b.anchor_right = 1.0
	b.offset_right = -24 - inset_right - index * 172
	b.offset_left = b.offset_right - 160
	b.offset_top = top
	b.offset_bottom = top + 100
	b.add_theme_font_size_override("font_size", 30)
	add_child(b)
	return b


func _style(l: Label, size: int) -> void:
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 8)


func _process(dt: float) -> void:
	if car == null:
		return
	if swipe:
		_rects[0] = _reset.get_global_rect()
		_rects[1] = _tune.get_global_rect()
		_rects[2] = _menu.get_global_rect()
		_rects[3] = _panel.get_global_rect() if _panel.visible else Rect2()
		swipe.blocked_rects = _rects
	var sim := car.sim
	_pill.visible = sim.braking and car.is_player
	_bar.visible = sim.boost.equipped()
	_bar.value = sim.boost.meter
	var flashing := sim.boost.flash_left > 0.0 and int(sim.boost.flash_left * 20.0) % 2 == 0
	_bar.modulate = Color(1.0, 0.85, 0.2) if sim.boost.is_active() else (Color(1, 0.3, 0.3) if flashing else Color.WHITE)
	_acc += dt
	if _acc < 0.1:
		return
	_acc = 0.0
	var m := sim.model
	var s := sim.scorer
	var vs := "inf" if is_inf(sim.v_safe) else "%.1f" % sim.v_safe
	_label.text = "FPS %d  calls %d\nSPEED %.1f m/s  %d km/h\nSLIP %+.1f deg  %s\nSTEER %+.2f  SURF %s\nV_SAFE %s  BRAKE %.1f\nDRIFT x%d  pend %d  bank %d\nDD bonus %d\nBOOST %d%%  %s" % [
		Engine.get_frames_per_second(), int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		m.speed(), int(m.speed() * 3.6),
		m.slip_deg(), "DRIFT" if m.drifting else "grip",
		sim.steer, sim.surface_name, vs, sim.brake_decel,
		s.combo, int(s.pending), int(s.banked), int(s.dd_bonus()),
		int(sim.boost.meter * 100.0), ("ACTIVE %.1fs" % sim.boost.active_left) if sim.boost.is_active() else "",
	]
