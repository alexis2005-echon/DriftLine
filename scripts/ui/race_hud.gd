class_name RaceHud
extends CanvasLayer
## Mode HUD: position/lap/timers (Circuit, Sprint), bust + escape bars and timer (Pursuit),
## big centre text for the countdown and banners. Placeholder layout, no art.

var _info: Label
var _big: Label
var _bust: ProgressBar
var _escape: ProgressBar
var _bust_label: Label
var _banner_left := 0.0
var _banner_text := ""
var _pursuit := false


func _ready() -> void:
	layer = 9
	var inset := SafeArea.insets(get_viewport())
	_info = Label.new()
	_info.anchor_left = 1.0
	_info.anchor_right = 1.0
	_info.offset_left = -480
	_info.offset_right = -24 - inset.z
	_info.offset_top = 170 + inset.y
	_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_style(_info, 34)
	add_child(_info)

	_big = Label.new()
	_big.anchor_left = 0.0
	_big.anchor_right = 1.0
	_big.offset_top = 560
	_big.offset_bottom = 760
	_big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style(_big, 120)
	add_child(_big)

	_bust_label = Label.new()
	_bust_label.text = "BUST"
	_bust_label.anchor_top = 1.0
	_bust_label.anchor_bottom = 1.0
	_bust_label.offset_left = 40
	_bust_label.offset_top = -232 - inset.w
	_style(_bust_label, 26)
	_bust_label.visible = false
	add_child(_bust_label)
	_bust = _bar(-200 - inset.w, -166 - inset.w, Color(1.0, 0.25, 0.2))
	_escape = _bar(-158 - inset.w, -140 - inset.w, Color(0.3, 0.6, 1.0))


func _bar(top: float, bottom: float, col: Color) -> ProgressBar:
	var b := ProgressBar.new()
	b.anchor_top = 1.0
	b.anchor_bottom = 1.0
	b.anchor_right = 1.0
	b.offset_left = 40
	b.offset_right = -40
	b.offset_top = top
	b.offset_bottom = bottom
	b.max_value = 1.0
	b.step = 0.001
	b.show_percentage = false
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.modulate = col
	b.visible = false
	add_child(b)
	return b


func _style(l: Label, size: int) -> void:
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 10)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(dt: float) -> void:
	if _banner_left > 0.0:
		_banner_left -= dt
		if _banner_left <= 0.0:
			_big.text = ""


func set_text(t: String) -> void:
	_info.text = t


func set_pursuit(on: bool) -> void:
	_pursuit = on
	_bust.visible = on
	_escape.visible = on
	_bust_label.visible = on


## Persistent big text (countdown). Empty string clears it unless a banner is showing.
func show_big(text: String) -> void:
	if _banner_left <= 0.0:
		_big.text = text


func banner(text: String, seconds: float = 1.2) -> void:
	_big.text = text
	_banner_left = seconds


func update_race(place: int, total: int, lap: int, laps: int, time_s: float, best_s: float, penalty_s: float) -> void:
	var t := "P %d/%d\n" % [place, total]
	if laps > 0:
		t += "LAP %d/%d\n" % [mini(lap, laps), laps]
	t += "TIME %s\n" % fmt_time(time_s + penalty_s)
	if penalty_s > 0.0:
		t += "(+%d s penalty)\n" % int(penalty_s)
	if best_s < INF:
		t += "BEST %s" % fmt_time(best_s)
	_info.text = t


func update_pursuit(time_left: float, bust: float, escape: float, dist: float) -> void:
	_info.text = "TIME %s\nGAP %d m" % [fmt_time(time_left), int(dist)]
	_bust.value = bust
	_escape.value = escape


static func fmt_time(s: float) -> String:
	var m := int(s / 60.0)
	return "%d:%04.1f" % [m, s - m * 60.0]
