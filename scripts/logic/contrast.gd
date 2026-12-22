class_name Contrast
extends RefCounted
## WCAG relative luminance and contrast ratio (UI-01 text >= 4.5:1, ENV-01 road against terrain >= 3:1). Pure logic.


static func _lin(c: float) -> float:
	return c / 12.92 if c <= 0.03928 else pow((c + 0.055) / 1.055, 2.4)


## Relative luminance of an sRGB colour, 0 (black) to 1 (white).
static func luminance(c: Color) -> float:
	return 0.2126 * _lin(c.r) + 0.7152 * _lin(c.g) + 0.0722 * _lin(c.b)


## Contrast ratio between two colours, 1 (same) to 21 (black on white). Order does not matter.
static func ratio(a: Color, b: Color) -> float:
	var la := luminance(a)
	var lb := luminance(b)
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)
