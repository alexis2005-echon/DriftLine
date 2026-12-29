class_name SpeedGauge
extends Control
## UI-02 the speed plate at the bottom centre, between the thumbs: rev strip, gear, speed, turbo strip, then two labelled
## readouts side by side: Car (health, lost in crashes) and Tyres (percent left, lost by drifting). It is drawn as a
## 430 x 206 plate and scaled to the size it is given. Display only.

const BLOCKS := 20
const PLATE := Vector2(430, 206)
const YELLOW_FROM := 14   # counted from 1
const RED_FROM := 18
const FLASH_MS := 220

var speed_kmh := 0
var health := -1.0        # share left, under the speed; below 0 = damage is off
var tyres := -1           # tyre percent left; below 0 = no wear in this mode
var lit := 0              # rev blocks lit
var gear := 1             # as shown: 1 = first
var turbo := -1.0         # spool 0..1; below 0 = no Turbo, no bar
var shifting := false     # the gear box is flashing
var _plate := UiTheme.sign_box(UiTheme.HUD_PLATE, UiTheme.HUD_LINE, 3, 0, 18)
var _upshifts := 0
var _flash_until := 0
var _lag := Lag.new()


## The number lags on the way up: it gains only a share of what the car gains, then creeps to the real figure. It drops
## with the car at once, and never reads more than the car does. The car itself is not touched (data/feedback.json "gauge").
## Shared by this gauge and the dash of the cockpit view.
class Lag:
	var real := 0.0    # km/h the car really does
	var shown := 0.0   # km/h the number has climbed to

	func follow(real_kmh: float, dt: float) -> float:
		var rules: Dictionary = Config.feedback.gauge
		if real_kmh < real:
			shown *= real_kmh / real
		else:
			shown += maxf((real_kmh - real) * float(rules.climb_share), float(rules.creep_kmh_s) * dt)
		shown = minf(shown, real_kmh)
		real = real_kmh
		return shown


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE


func set_speed(kmh: float) -> void:
	if int(kmh) != speed_kmh:
		speed_kmh = int(kmh)
		queue_redraw()


func follow(real_kmh: float, dt: float) -> void:
	set_speed(_lag.follow(real_kmh, dt) + 0.001)


## Colour of rev block i (0 = first).
static func block_color(i: int) -> Color:
	return UiTheme.RED if i >= RED_FROM - 1 else (UiTheme.YELLOW if i >= YELLOW_FROM - 1 else UiTheme.WHITE)


## revs 0..1 in the gear; upshifts counts up (a change flashes the gear); spool < 0 = no Turbo.
func set_drive(revs: float, gear_index: int, upshifts: int, spool: float) -> void:
	var now := Time.get_ticks_msec()
	if upshifts > _upshifts:
		_flash_until = now + FLASH_MS
	_upshifts = upshifts
	var n := clampi(ceili(revs * BLOCKS), 0, BLOCKS)
	var flash := now < _flash_until
	var bar := -1.0 if spool < 0.0 else snappedf(spool, 0.05)
	if n != lit or gear_index + 1 != gear or flash != shifting or bar != turbo:
		lit = n
		gear = gear_index + 1
		shifting = flash
		turbo = bar
		queue_redraw()


## Largest type size, up to the wanted one, at which three digits still fit between the gear box and the unit.
static func number_size(width: float) -> int:
	var want := UiTheme.fs(96)
	var needs := UiTheme.head_font().get_string_size("888", HORIZONTAL_ALIGNMENT_LEFT, -1, want).x + UiTheme.OUTLINE * 4
	return mini(want, int(want * width / maxf(needs, 1.0)))


func set_car_state(health_share: float, tyre_left: int) -> void:
	if health_share != health or tyre_left != tyres:
		health = health_share
		tyres = tyre_left
		queue_redraw()


func _draw() -> void:
	var k := minf(size.x / PLATE.x, size.y / PLATE.y)
	if k <= 0.0:
		return
	draw_set_transform((size - PLATE * k) * Vector2(0.5, 1.0), 0.0, Vector2(k, k))
	var head := UiTheme.head_font()
	draw_style_box(_plate, Rect2(Vector2.ZERO, PLATE))
	var revs := Rect2(20.0, 8.0, PLATE.x - 40.0, 8.0)
	var step := revs.size.x / BLOCKS
	for i in BLOCKS:
		draw_rect(Rect2(revs.position.x + step * i + 1.0, revs.position.y, step - 2.0, revs.size.y), block_color(i) if i < lit else UiTheme.HUD_TRACK)
	var box := Rect2(20.0, 24.0, 74.0, 92.0)
	draw_rect(box, UiTheme.YELLOW if shifting else UiTheme.WHITE)

	var words: Array[Callable] = []   # drawn after the last rectangle
	var gsz := UiTheme.fs(56)
	var g := str(gear)
	words.append(draw_string.bind(head, Vector2(box.get_center().x - head.get_string_size(g, HORIZONTAL_ALIGNMENT_LEFT, -1, gsz).x * 0.5, box.get_center().y + head.get_ascent(gsz) * 0.36),
		g, HORIZONTAL_ALIGNMENT_LEFT, -1, gsz, UiTheme.INK))
	var fsz := number_size(PLATE.x - 220.0)
	var num := str(speed_kmh)
	words.append(draw_string.bind(head, Vector2((PLATE.x - head.get_string_size(num, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x) * 0.5, 106.0), num, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, UiTheme.WHITE))
	words.append(draw_string.bind(head, Vector2(PLATE.x - 94.0, 100.0), "km/h", HORIZONTAL_ALIGNMENT_LEFT, -1, UiTheme.fs(30), UiTheme.WHITE))
	if turbo >= 0.0:
		var t_bar := Rect2(110.0, 116.0, PLATE.x - 220.0, 6.0)
		draw_rect(t_bar, UiTheme.HUD_TRACK)
		draw_rect(Rect2(t_bar.position, Vector2(t_bar.size.x * turbo, t_bar.size.y)), UiTheme.OK)
	if health >= 0.0:
		_readout(20.0, 130.0, 185.0, "Car", "%d%%" % ceili(clampf(health, 0.0, 1.0) * 100.0), health, words)
	if tyres >= 0:
		_readout(225.0, 130.0, 185.0, "Tyres", "%d%%" % tyres, tyres / 100.0, words)
	for w in words:
		w.call()


func _readout(x: float, y: float, width: float, title: String, value: String, share: float, words: Array[Callable]) -> void:
	var bold := UiTheme.bold_font()
	var sz := UiTheme.fs(30)
	var base := y + bold.get_ascent(sz) * 0.8
	words.append(draw_string.bind(bold, Vector2(x, base), title, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, UiTheme.WHITE))
	words.append(draw_string.bind(bold, Vector2(x + width - bold.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x, base), value, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, UiTheme.WHITE))
	var bar := Rect2(x, y + 42.0, width, 18.0)
	draw_rect(bar, UiTheme.SLOT)
	var tint := UiTheme.OK if share > 0.5 else (UiTheme.YELLOW if share > 0.3 else UiTheme.RED_TEXT)
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * clampf(share, 0.0, 1.0), bar.size.y)), tint)
