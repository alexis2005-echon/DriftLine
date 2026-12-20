class_name SpeedLines
extends Control
## SYS-05 boost speed lines: a fixed set of radial streaks drawn in _draw (no nodes created while racing).
## Off with reduced motion and on the Low preset (perf.speed_lines).

var active := false
var _t := 0.0
var _n := 14


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_n = int(Config.feedback.vfx.get("speed_lines", 14))


func _process(dt: float) -> void:
	var allowed := active and bool(Config.physics.get("perf", {}).get("speed_lines", true)) and not UiTheme.reduced_motion
	if not allowed:
		if visible:
			visible = false
		return
	visible = true
	_t += dt
	queue_redraw()


func _draw() -> void:
	var c := size * 0.5
	var r_max := size.length() * 0.5
	for i in _n:
		var a := TAU * i / _n + sin(i * 12.9898) * 0.2
		var ph := fposmod(_t * 2.2 + i * 0.37, 1.0)
		var r0 := lerpf(r_max * 0.45, r_max * 0.95, ph)
		var r1 := r0 + r_max * 0.18
		var dir := Vector2(cos(a), sin(a))
		draw_line(c + dir * r0, c + dir * r1, Color(1, 1, 1, 0.35 * (1.0 - ph)), 4.0)
