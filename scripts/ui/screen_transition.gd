class_name ScreenTransition
extends RefCounted
## UI-07 screen entrance for every screen and overlay. A CanvasLayer slides in from the style's side over 0.22 s (rise, slide,
## drop, from data/feedback.json screen_anim). With Reduced motion there is no slide: a 0.1 s fade from the backdrop colour.
## Works while the tree is paused (the tween follows the node's process mode).

const SLIDE_S := 0.22
const FADE_S := 0.1


## Seconds the entrance takes for a style: 0 = none. Pure.
static func duration(style: String, reduced_motion: bool) -> float:
	if reduced_motion:
		return FADE_S
	return SLIDE_S if ScreenAnim.offset_for(style, Vector2(1000, 1000)) != Vector2.ZERO else 0.0


## Starts the entrance on a CanvasLayer. style "" with no motion setting does nothing.
static func enter(node: CanvasLayer, style: String, reduced_motion: bool) -> void:
	if node == null or not node.is_inside_tree():
		return
	if reduced_motion:
		var cover := ColorRect.new()
		cover.color = UiTheme.ASPHALT
		cover.set_anchors_preset(Control.PRESET_FULL_RECT)
		cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
		node.add_child(cover)
		var tw := node.create_tween()
		tw.tween_property(cover, "color:a", 0.0, FADE_S)
		tw.tween_callback(cover.queue_free)
		return
	var from := ScreenAnim.offset_for(style, node.get_viewport().get_visible_rect().size)
	if from == Vector2.ZERO:
		return
	node.offset = from
	var tw2 := node.create_tween()
	tw2.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw2.tween_property(node, "offset", Vector2.ZERO, SLIDE_S)
