class_name SafeArea
extends RefCounted
## GDM-01: HUD must stay inside the OS safe area (notch, rounded corners, gesture bar).

## Insets in viewport units: x = left, y = top, z = right, w = bottom.
static func insets(vp: Viewport) -> Vector4:
	var win := Vector2(DisplayServer.window_get_size())
	var safe := Rect2(DisplayServer.get_display_safe_area())
	if win.x <= 0.0 or win.y <= 0.0 or safe.size.x <= 0.0:
		return Vector4.ZERO
	var vs := vp.get_visible_rect().size
	var k := Vector2(vs.x / win.x, vs.y / win.y)
	var left := maxf(safe.position.x, 0.0) * k.x
	var top := maxf(safe.position.y, 0.0) * k.y
	var right := maxf(win.x - (safe.position.x + safe.size.x), 0.0) * k.x
	var bottom := maxf(win.y - (safe.position.y + safe.size.y), 0.0) * k.y
	# Desktop windows report the whole screen as safe; the window itself may be smaller.
	if left > vs.x * 0.2 or top > vs.y * 0.2 or right > vs.x * 0.2 or bottom > vs.y * 0.2:
		return Vector4.ZERO
	return Vector4(left, top, right, bottom)
