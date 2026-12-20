class_name RaceHud
extends CanvasLayer
## Race HUD (plan section 10): speed, drift score + combo, boost bar, position / lap / timer by mode,
## bust + escape meters in Pursuit, mini-map, pause button, tutorial hints. Built from containers and
## anchors inside the OS safe area. Nothing interactive in the bottom 35% (that is the swipe zone);
## only the pause button (top right / top left for left-handed) is a button.

signal pause_pressed
signal skip_pressed

var left_handed := false

var _root: Control
var _top: HBoxContainer
var _map: MiniMap
var _centre: VBoxContainer
var _right: VBoxContainer
var _score: Label
var _combo: Label
var _word: Label
var _info: Label
var _pause: Button
var _pursuit_box: VBoxContainer
var _bust: ProgressBar
var _escape: ProgressBar
var _hint_panel: PanelContainer
var _hint: Label
var _skip: Button
var _big: Label
var _speed: Label
var _boost: ProgressBar
var _banner_left := 0.0
var _word_left := 0.0
var _acc := 0.0
var _car: CarController
var _last_combo := 0
var _combo_words := ["SIDEWAYS!", "SMOKE SHOW!", "PENDULUM!", "KING OF DRIFT!", "LEGEND!"]
var _pursuit := false


func _ready() -> void:
	layer = 9
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	var inset := SafeArea.insets(get_viewport())
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 20 + int(inset.x))
	margin.add_theme_constant_override("margin_right", 20 + int(inset.z))
	margin.add_theme_constant_override("margin_top", 16 + int(inset.y))
	margin.add_theme_constant_override("margin_bottom", 16 + int(inset.w))
	_root.add_child(margin)
	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", 10)
	margin.add_child(col)

	# --- top row (about the top 15%): mini-map | score + combo | position, lap, time, pause
	_top = HBoxContainer.new()
	_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top.add_theme_constant_override("separation", 14)
	col.add_child(_top)
	_map = MiniMap.new()
	_map.custom_minimum_size = Vector2(230, 230)
	_map.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_top.add_child(_map)
	_centre = VBoxContainer.new()
	_centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_centre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_top.add_child(_centre)
	_score = _label(_centre, 64, HORIZONTAL_ALIGNMENT_CENTER)
	_combo = _label(_centre, 38, HORIZONTAL_ALIGNMENT_CENTER)
	_combo.add_theme_color_override("font_color", UiTheme.GOLD)
	_word = _label(_centre, 42, HORIZONTAL_ALIGNMENT_CENTER)
	_word.add_theme_color_override("font_color", UiTheme.MAGENTA)
	_right = VBoxContainer.new()
	_right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top.add_child(_right)
	_pause = Button.new()
	_pause.text = "II"
	_pause.focus_mode = Control.FOCUS_NONE
	_pause.custom_minimum_size = Vector2(120, 100)
	_pause.add_theme_font_size_override("font_size", UiTheme.fs(40))
	_pause.pressed.connect(func() -> void: pause_pressed.emit())
	_right.add_child(_pause)
	_info = _label(_right, 32, HORIZONTAL_ALIGNMENT_RIGHT)
	_info.custom_minimum_size = Vector2(250, 0)

	# --- pursuit meters + tutorial hint, under the top row
	_pursuit_box = VBoxContainer.new()
	_pursuit_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pursuit_box.visible = false
	col.add_child(_pursuit_box)
	var bl := _label(_pursuit_box, 26, HORIZONTAL_ALIGNMENT_LEFT)
	bl.text = "BUST"
	_bust = _bar(_pursuit_box, Color(1.0, 0.25, 0.2), 30)
	_escape = _bar(_pursuit_box, Color(0.3, 0.6, 1.0), 16)
	_hint_panel = PanelContainer.new()
	_hint_panel.visible = false
	col.add_child(_hint_panel)
	var hrow := HBoxContainer.new()
	_hint_panel.add_child(hrow)
	_hint = Label.new()
	_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.add_theme_font_size_override("font_size", UiTheme.fs(34))
	hrow.add_child(_hint)
	_skip = Button.new()
	_skip.text = "SKIP"
	_skip.focus_mode = Control.FOCUS_NONE
	_skip.add_theme_font_size_override("font_size", UiTheme.fs(30))
	_skip.pressed.connect(func() -> void: skip_pressed.emit())
	hrow.add_child(_skip)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(spacer)

	# --- bottom: speed + boost bar (non-interactive; the bottom 35% is the swipe zone)
	_speed = _label(col, 44, HORIZONTAL_ALIGNMENT_CENTER)
	_boost = _bar(col, UiTheme.GOLD, 36)
	var bc := _label(col, 24, HORIZONTAL_ALIGNMENT_CENTER)
	bc.text = "BOOST  -  two-finger tap"
	bc.add_theme_color_override("font_color", UiTheme.MUTED)

	_big = Label.new()
	_big.set_anchors_preset(Control.PRESET_CENTER)
	_big.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_big.grow_vertical = Control.GROW_DIRECTION_BOTH
	_big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_big.add_theme_font_size_override("font_size", UiTheme.fs(120))
	_outline(_big)
	_big.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_big)
	apply_handedness(left_handed)
	_root.theme = UiTheme.get_theme()


func _label(parent: Control, size: int, align: int) -> Label:
	var l := Label.new()
	l.horizontal_alignment = align as HorizontalAlignment
	l.add_theme_font_size_override("font_size", UiTheme.fs(size))
	_outline(l)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


func _outline(l: Label) -> void:
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 10)


func _bar(parent: Control, col: Color, height: int) -> ProgressBar:
	var b := ProgressBar.new()
	b.max_value = 1.0
	b.step = 0.001
	b.show_percentage = false
	b.custom_minimum_size = Vector2(0, height)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.modulate = col
	parent.add_child(b)
	return b


## Left-handed layout: the mini-map and pause button swap sides.
func apply_handedness(left: bool) -> void:
	left_handed = left
	if _top == null:
		return
	if left:
		_top.move_child(_right, 0)
		_top.move_child(_map, _top.get_child_count() - 1)
		_right.alignment = BoxContainer.ALIGNMENT_BEGIN
	else:
		_top.move_child(_map, 0)
		_top.move_child(_right, _top.get_child_count() - 1)


## Wire the HUD to the player car, the track (mini-map) and the other cars.
func bind(car: CarController, track: Track, rivals: Array[CarController], suspects: bool) -> void:
	_car = car
	_map.suspect_color = Color(1.0, 0.25, 0.2) if suspects else Color(1.0, 0.8, 0.2)
	_map.bind(track, car, rivals)


func _process(dt: float) -> void:
	if _banner_left > 0.0:
		_banner_left -= dt
		if _banner_left <= 0.0:
			_big.text = ""
	if _word_left > 0.0:
		_word_left -= dt
		_word.modulate.a = clampf(_word_left / 0.4, 0.0, 1.0)
		if _word_left <= 0.0:
			_word.text = ""
	if _car == null:
		return
	var sim := _car.sim
	_boost.value = sim.boost.meter
	var flashing := sim.boost.flash_left > 0.0 and int(sim.boost.flash_left * 20.0) % 2 == 0
	_boost.modulate = UiTheme.GOLD if sim.boost.is_active() else (UiTheme.WARN if flashing else UiTheme.CYAN)
	_acc += dt
	if _acc < 0.1:
		return
	_acc = 0.0
	_speed.text = "%d km/h" % int(sim.model.speed() * 3.6)
	var sc := sim.scorer
	_score.text = "%d" % int(sc.pending + sc.banked)
	_combo.text = ("x%d COMBO" % sc.combo) if sc.combo > 0 else ""
	if sc.combo > _last_combo and sc.combo > 0:
		_word.text = _combo_words[mini(sc.combo - 1, _combo_words.size() - 1)]
		_word_left = 1.1
		_word.modulate.a = 1.0
	_last_combo = sc.combo
	_map.queue_redraw()


func set_text(t: String) -> void:
	_info.text = t


func set_pursuit(on: bool) -> void:
	_pursuit = on
	_pursuit_box.visible = on


## Persistent big text (countdown). Empty string clears it unless a banner is showing.
func show_big(text: String) -> void:
	if _banner_left <= 0.0:
		_big.text = text


func banner(text: String, seconds: float = 1.2) -> void:
	_big.text = text
	_banner_left = seconds


## Tutorial hint strip (one short hint at a time) with a SKIP button.
func show_hint(text: String) -> void:
	_hint_panel.visible = text != ""
	_hint.text = text


func update_race(place: int, total: int, lap: int, laps: int, time_s: float, best_s: float, penalty_s: float) -> void:
	var t := "P %d/%d\n" % [place, total]
	if laps > 0:
		t += "LAP %d/%d\n" % [mini(lap, laps), laps]
	t += fmt_time(time_s + penalty_s)
	if penalty_s > 0.0:
		t += "\n+%d s" % int(penalty_s)
	if best_s < INF:
		t += "\nBEST %s" % fmt_time(best_s)
	_info.text = t


func update_pursuit(time_left: float, bust: float, escape: float, dist: float) -> void:
	_info.text = "%s\nGAP %d m" % [fmt_time(time_left), int(dist)]
	_bust.value = bust
	_escape.value = escape


static func fmt_time(s: float) -> String:
	var m := int(s / 60.0)
	return "%d:%04.1f" % [m, s - m * 60.0]


var _lines: SpeedLines


func set_speed_lines(on: bool) -> void:
	if _lines == null:
		_lines = SpeedLines.new()
		_root.add_child(_lines)
		_root.move_child(_lines, 0)
	_lines.active = on
