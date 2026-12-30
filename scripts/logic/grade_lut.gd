class_name GradeLut
extends RefCounted
## ENV-01 colour grade LUT per map (High quality), plus five optional Display color grading styles.
## Builds a small 3D lookup table (16 x 16 x 16: red along x, green along y, blue across the slices)
## read by Environment.adjustment_color_correction in the existing tonemap pass (0 extra render passes).

const SIZE := 16

const STYLES := {
	"warm_sunset": {
		"brightness": 1.02, "contrast": 1.05, "saturation": 1.08,
		"shadow_tint": Vector3(1.04, 0.96, 0.93), "high_tint": Vector3(1.08, 1.01, 0.90),
		"split_amount": 0.85, "lift": 0.008,
	},
	"cool_night": {
		"brightness": 1.00, "contrast": 1.06, "saturation": 1.03,
		"shadow_tint": Vector3(0.90, 0.97, 1.10), "high_tint": Vector3(0.96, 1.01, 1.06),
		"split_amount": 0.85, "lift": 0.0,
	},
	"cinematic": {
		"brightness": 0.99, "contrast": 1.08, "saturation": 0.94,
		"shadow_tint": Vector3(0.90, 1.02, 1.07), "high_tint": Vector3(1.07, 1.01, 0.93),
		"split_amount": 0.90, "lift": 0.005,
	},
	"vibrant": {
		"brightness": 1.02, "contrast": 1.06, "saturation": 1.18,
		"shadow_tint": Vector3(0.98, 0.99, 1.02), "high_tint": Vector3(1.02, 1.01, 0.98),
		"split_amount": 0.50, "lift": 0.0,
	},
	"retro_film": {
		"brightness": 1.01, "contrast": 0.96, "saturation": 0.85,
		"shadow_tint": Vector3(1.02, 1.00, 0.94), "high_tint": Vector3(1.06, 1.02, 0.91),
		"split_amount": 0.85, "lift": 0.032,
	},
}

static var _cache := {}


## One colour through the map's base grade. grade: {brightness, contrast, saturation, tint (hex), tint_amount}.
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


## Applies one of the five optional Display color grading styles on top of a colour ("off" returns c unchanged).
static func style_color(c: Color, style: String) -> Color:
	if style == "" or style == "off" or not STYLES.has(style):
		return c
	var st: Dictionary = STYLES[style]
	var b := float(st.brightness)
	var k := float(st.contrast)
	var s := float(st.saturation)
	var r := c.r * b
	var g := c.g * b
	var bl := c.b * b
	r = (r - 0.5) * k + 0.5
	g = (g - 0.5) * k + 0.5
	bl = (bl - 0.5) * k + 0.5
	var lum := clampf(r * 0.2126 + g * 0.7152 + bl * 0.0722, 0.0, 1.0)
	r = lerpf(lum, r, s)
	g = lerpf(lum, g, s)
	bl = lerpf(lum, bl, s)
	var sh: Vector3 = st.shadow_tint
	var hi: Vector3 = st.high_tint
	var amt := float(st.split_amount)
	var tint := sh.lerp(hi, lum)
	r *= lerpf(1.0, tint.x, amt)
	g *= lerpf(1.0, tint.y, amt)
	bl *= lerpf(1.0, tint.z, amt)
	var lift := float(st.lift)
	if lift > 0.0:
		r = lift + r * (1.0 - lift)
		g = lift + g * (1.0 - lift)
		bl = lift + bl * (1.0 - lift)
	return Color(clampf(r, 0.0, 1.0), clampf(g, 0.0, 1.0), clampf(bl, 0.0, 1.0))


## The 3D LUT for a map grade + optional style (cached by key and style).
static func texture(key: String, g: Dictionary, style: String = "off") -> ImageTexture3D:
	var st := style if STYLES.has(style) else "off"
	var cache_key := key if st == "off" else ("%s:%s" % [key, st])
	if _cache.has(cache_key):
		return _cache[cache_key]
	var slices: Array[Image] = []
	for z in SIZE:
		var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGB8)
		for y in SIZE:
			for x in SIZE:
				var c := grade_color(Color(float(x) / (SIZE - 1), float(y) / (SIZE - 1), float(z) / (SIZE - 1)), g)
				if st != "off":
					c = style_color(c, st)
				img.set_pixel(x, y, c)
		slices.append(img)
	var tex := ImageTexture3D.new()
	tex.create(Image.FORMAT_RGB8, SIZE, SIZE, SIZE, false, slices)
	_cache[cache_key] = tex
	return tex
