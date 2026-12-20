class_name TouchGuide
extends Control
## Touch circle and steer dot (GDM-03): a faint ring where the finger went down and a dot that moves with the steering
## input, so players see how far they are from full lock. Only drawn while a finger is down. Reads SwipeInput.

var swipe: SwipeInput
var _was_touching := false


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(_dt: float) -> void:
	var t := swipe != null and swipe.enabled and swipe.touching
	if t or _was_touching:
		queue_redraw()
	_was_touching = t


func _draw() -> void:
	if swipe == null or not swipe.touching or not swipe.enabled:
		return
	var width := get_viewport_rect().size.x
	var cfg: Dictionary = swipe.cfg
	var r := float(cfg.get("full_lock", 0.28)) * width
	var c := swipe.touch_origin
	draw_arc(c, r, 0.0, TAU, 48, Color(1, 1, 1, 0.22), 3.0, true)
	draw_circle(c, 10.0, Color(1, 1, 1, 0.25))
	var dot := c + Vector2(swipe.steer * r, 0.0)
	var hot := absf(swipe.steer) > 0.95
	draw_circle(dot, 26.0, Color(1.0, 0.4, 0.75, 0.75) if hot else Color(0.35, 0.95, 1.0, 0.7))
