class_name TouchGuide
extends Control
## Touch circle and steer dot (GDM-03): a faint ring where the finger went down and a dot that moves with the steering
## input, so players see how far they are from full lock. Floating: only while a finger is down. Fixed: always.
## Reads SwipeInput.

var swipe: SwipeInput
var _was_touching := false


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(_dt: float) -> void:
	var t := swipe != null and swipe.enabled and (swipe.touching or swipe.fixed)
	if t or _was_touching:
		queue_redraw()
	_was_touching = t


func _draw() -> void:
	if swipe == null or not swipe.enabled or not (swipe.touching or swipe.fixed):
		return
	var r := swipe.ring_radius()
	var c := swipe.ring_centre() if swipe.fixed else swipe.touch_origin
	draw_arc(c, r, 0.0, TAU, 48, UiTheme.GUIDE_RING, 3.0, true)
	draw_circle(c, 10.0, UiTheme.GUIDE_DOT)
	var dot := c + Vector2(swipe.steer * r, 0.0)
	var hot := absf(swipe.steer) > 0.95
	draw_circle(dot, 26.0, UiTheme.GUIDE_HOT if hot else UiTheme.GUIDE_COOL)
