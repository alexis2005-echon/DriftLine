class_name ScreenAnim
extends RefCounted
## Screen entrance animations: where a menu screen starts before it slides to (0, 0). Pure.
## Styles: slide_right (comes in from the right), slide_left, rise (from below), drop (from above); "" = none.

const FRACTION := 0.12   # of the screen size

static func offset_for(style: String, screen: Vector2) -> Vector2:
	match style:
		"slide_right":
			return Vector2(screen.x * FRACTION, 0.0)
		"slide_left":
			return Vector2(-screen.x * FRACTION, 0.0)
		"rise":
			return Vector2(0.0, screen.y * FRACTION)
		"drop":
			return Vector2(0.0, -screen.y * FRACTION)
	return Vector2.ZERO
