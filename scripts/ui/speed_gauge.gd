class_name SpeedGauge
extends Control
## UI-02 speed readout at the bottom centre, between the thumbs: rev bar, gear, speed, turbo bar, then two labelled
## readouts side by side: CAR (health, lost in crashes) and TYRES (percent left, lost by drifting). Display only.

const BLOCKS := 20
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
	return UiTheme.WARN if i >= RED_FROM - 1 else (UiTheme.GOLD if i >= YELLOW_FROM - 1 else UiTheme.GREEN_TEXT)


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


## Largest type size, up to the wanted one, at which three digits still fit between the buttons.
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
	var head := UiTheme.head_font()
	var bold := UiTheme.bold_font()
	var revs := Rect2(size.x * 0.02, 4.0, size.x * 0.96, 16.0)
	draw_rect(revs.grow(4.0), UiTheme.INK)
	var step := revs.size.x / BLOCKS
	for i in BLOCKS:
		draw_rect(Rect2(revs.position.x + step * i + 1.0, revs.position.y, step - 2.0, revs.size.y), block_color(i) if i < lit else UiTheme.HUD_TRACK)

	var side := size.x * 0.2
	var fsz := number_size(size.x - side * 2.0)
	var usz := UiTheme.fs(32)
	var num := str(speed_kmh)
	var base := revs.end.y + 8.0 + head.get_ascent(fsz) * 0.92
	var at := Vector2((size.x - head.get_string_size(num, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x) * 0.5, base)
	var words: Array[Callable] = []   # drawn after the last rectangle
	words.append(draw_string_outline.bind(head, at, num, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, UiTheme.OUTLINE * 4, UiTheme.INK))
	words.append(draw_string.bind(head, at, num, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, UiTheme.TEXT))
	var box := Rect2(size.x * 0.02, base - side * 0.8, side * 0.82, side * 0.82)
	draw_rect(box.grow(4.0), UiTheme.INK)
	draw_rect(box, UiTheme.GOLD if shifting else UiTheme.HUD_GLASS)
	var gsz := UiTheme.fs(48)
	var g := str(gear)
	var g_at := Vector2(box.get_center().x - head.get_string_size(g, HORIZONTAL_ALIGNMENT_LEFT, -1, gsz).x * 0.5, box.get_center().y + head.get_ascent(gsz) * 0.36)
	words.append(draw_string.bind(head, g_at, g, HORIZONTAL_ALIGNMENT_LEFT, -1, gsz, UiTheme.INK if shifting else UiTheme.TEXT))
	var unit_at := Vector2(size.x - bold.get_string_size("KM/H", HORIZONTAL_ALIGNMENT_LEFT, -1, usz).x - 4.0, base)
	words.append(draw_string_outline.bind(bold, unit_at, "KM/H", HORIZONTAL_ALIGNMENT_LEFT, -1, usz, UiTheme.OUTLINE * 4, UiTheme.INK))
	words.append(draw_string.bind(bold, unit_at, "KM/H", HORIZONTAL_ALIGNMENT_LEFT, -1, usz, UiTheme.TEXT))

	var y := base + 12.0
	if turbo >= 0.0:
		var t_bar := Rect2(size.x * 0.28, y, size.x * 0.44, 8.0)
		draw_rect(t_bar.grow(3.0), UiTheme.INK)
		draw_rect(Rect2(t_bar.position, Vector2(t_bar.size.x * turbo, t_bar.size.y)), UiTheme.CYAN)
		y = t_bar.end.y + 10.0
	if health >= 0.0:
		_readout(size.x * 0.04, y, size.x * 0.44, "CAR %d%%" % ceili(clampf(health, 0.0, 1.0) * 100.0), health, words)
	if tyres >= 0:
		_readout(size.x * 0.52, y, size.x * 0.44, "TYRES %d%%" % tyres, tyres / 100.0, words)
	for w in words:
		w.call()


func _readout(x: float, y: float, width: float, text: String, share: float, words: Array[Callable]) -> void:
	var bold := UiTheme.bold_font()
	var sz := UiTheme.fs(24)
	var at := Vector2(x + (width - bold.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x) * 0.5, y + bold.get_ascent(sz) * 0.8)
	words.append(draw_string_outline.bind(bold, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, UiTheme.OUTLINE * 4, UiTheme.INK))
	words.append(draw_string.bind(bold, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, UiTheme.TEXT))
	var bar := Rect2(x, y + sz + 4.0, width, 14.0)
	draw_rect(bar.grow(4.0), UiTheme.INK)
	var tint := UiTheme.GREEN_TEXT if share > 0.5 else (UiTheme.GOLD if share > 0.3 else UiTheme.WARN)
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * clampf(share, 0.0, 1.0), bar.size.y)), tint)
