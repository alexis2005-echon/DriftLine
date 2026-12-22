class_name GradeLut
extends RefCounted
## ENV-01 colour grade LUT per map (High quality). Builds a small 3D lookup table (16 x 16 x 16: red along x, green along
## y, blue across the slices) from the map's grade: brightness, contrast, saturation and a warm / cool tint. Godot reads it
## through Environment.adjustment_color_correction. No texture files: the LUT is generated, one per map, and cached.

const SIZE := 16

static var _cache := {}


## One colour through the grade. grade: {brightness, contrast, saturation, tint (hex), tint_amount}.
static func grade_color(c: Color, g: Dictionary) -> Color:
	var b := float(g.get("brightness", 1.0))
	var k := float(g.get("contrast", 1.0))
	var s := float(g.get("saturation", 1.0))
	var r := Color(c.r * b, c.g * b, c.b * b)
	r = Color((r.r - 0.5) * k + 0.5, (r.g - 0.5) * k + 0.5, (r.b - 0.5) * k + 0.5)
	var grey := r.r * 0.2126 + r.g * 0.7152 + r.b * 0.0722
	r = Color(lerpf(grey, r.r, s), lerpf(grey, r.g, s), lerpf(grey, r.b, s))
	var amt := float(g.get("tint_amount", 0.0))
	if amt > 0.0 and g.has("tint"):
		var t: Color = g.tint if g.tint is Color else Color.html(str(g.tint))
		r = Color(r.r * lerpf(1.0, t.r, amt), r.g * lerpf(1.0, t.g, amt), r.b * lerpf(1.0, t.b, amt))
	return Color(clampf(r.r, 0.0, 1.0), clampf(r.g, 0.0, 1.0), clampf(r.b, 0.0, 1.0))


## The 3D LUT for a grade (cached by key, e.g. the map id).
static func texture(key: String, g: Dictionary) -> ImageTexture3D:
	if _cache.has(key):
		return _cache[key]
	var slices: Array[Image] = []
	for z in SIZE:
		var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGB8)
		for y in SIZE:
			for x in SIZE:
				var c := grade_color(Color(float(x) / (SIZE - 1), float(y) / (SIZE - 1), float(z) / (SIZE - 1)), g)
				img.set_pixel(x, y, c)
		slices.append(img)
	var tex := ImageTexture3D.new()
	tex.create(Image.FORMAT_RGB8, SIZE, SIZE, SIZE, false, slices)
	_cache[key] = tex
	return tex
