class_name UiTheme
extends RefCounted
## One shared look for every screen: neon-on-dark panels, chunky type, tier and category colours (plan section 10).
## get_theme() returns the cached Theme; screens call UiTheme.setup(root) after building their controls.
## Layouts must use containers/anchors; sizes in code go through fs() (text scale) and tap_px() (>= 48 dp).

const BG := Color(0.04, 0.055, 0.10)
const PANEL := Color(0.075, 0.10, 0.17)
const PANEL_LIGHT := Color(0.11, 0.15, 0.26)
const CYAN := Color(0.15, 0.88, 1.0)
const MAGENTA := Color(1.0, 0.25, 0.68)
const GOLD := Color(1.0, 0.84, 0.25)
const WARN := Color(1.0, 0.5, 0.4)
const TEXT := Color(0.94, 0.97, 1.0)
const MUTED := Color(0.55, 0.62, 0.74)

# Tier colours are fixed in the UI (GDM-12): grey, green, blue, purple, orange, gold.
const TIERS := {
	"F": Color(0.66, 0.68, 0.72), "D": Color(0.35, 0.82, 0.42), "C": Color(0.35, 0.62, 1.0),
	"B": Color(0.72, 0.45, 1.0), "A": Color(1.0, 0.62, 0.2), "S": Color(1.0, 0.84, 0.25),
}
# Colour-blind friendly alternative (Okabe-Ito based). Tier letters are always shown next to colours.
const TIERS_CB := {
	"F": Color(0.62, 0.62, 0.62), "D": Color(0.0, 0.62, 0.45), "C": Color(0.0, 0.45, 0.70),
	"B": Color(0.80, 0.47, 0.65), "A": Color(0.84, 0.37, 0.0), "S": Color(0.94, 0.89, 0.26),
}
const CATEGORIES := {
	"Import": Color(0.25, 1.0, 0.7), "Powerhouse": Color(1.0, 0.42, 0.24),
	"Touring": Color(0.45, 0.68, 1.0), "Electric": Color(0.78, 0.45, 1.0), "Special": Color(1.0, 0.84, 0.25),
}
const CATEGORIES_CB := {
	"Import": Color(0.0, 0.62, 0.45), "Powerhouse": Color(0.84, 0.37, 0.0),
	"Touring": Color(0.34, 0.71, 0.91), "Electric": Color(0.80, 0.47, 0.65), "Special": Color(0.94, 0.89, 0.26),
}

static var colorblind := false
static var text_scale := 1.0
static var reduced_motion := false
static var _theme: Theme


static func tier_color(tier: String) -> Color:
	return (TIERS_CB if colorblind else TIERS).get(tier, TEXT)


static func category_color(cat: String) -> Color:
	return (CATEGORIES_CB if colorblind else CATEGORIES).get(cat, TEXT)


## Font size with the player's text-size step applied.
static func fs(size: int) -> int:
	return roundi(size * text_scale)


## Viewport pixels per dp. dpi: screen dpi, window_w / vp_w: window and viewport width in pixels.
static func dp_to_px(dp: float, dpi: float, window_w: float, vp_w: float) -> float:
	return dp * (dpi / 160.0) * (vp_w / maxf(window_w, 1.0))


## Minimum tap target (48 dp) in viewport pixels, clamped to a sane range.
static func tap_px(vp: Viewport) -> float:
	var dpi := float(DisplayServer.screen_get_dpi())
	if dpi <= 0.0:
		dpi = 160.0
	var win_w := float(DisplayServer.window_get_size().x)
	var px := dp_to_px(48.0, dpi, win_w, vp.get_visible_rect().size.x)
	return clampf(px, 56.0, 150.0)


static func get_theme() -> Theme:
	if _theme == null:
		_theme = _build()
	return _theme


## Applies the theme to a screen root and raises every button/slider to the tap-target size.
static func setup(root: Control) -> void:
	root.theme = get_theme()
	finalize(root)


static func finalize(root: Node) -> void:
	var tap := tap_px(root.get_viewport()) if root.is_inside_tree() else 56.0
	_walk(root, tap)


static func _walk(n: Node, tap: float) -> void:
	if n is BaseButton or n is Slider or n is OptionButton:
		var c := n as Control
		c.custom_minimum_size.y = maxf(c.custom_minimum_size.y, tap)
		if n is CheckButton or n is CheckBox:
			c.custom_minimum_size.x = maxf(c.custom_minimum_size.x, tap * 1.4)
		else:
			c.custom_minimum_size.x = maxf(c.custom_minimum_size.x, tap)
	for ch in n.get_children():
		_walk(ch, tap)


## Pulsing glow used for the single highlighted FTUE button.
static func pulse(b: Control) -> void:
	b.theme_type_variation = &"PrimaryButton"
	if reduced_motion or not b.is_inside_tree():
		return
	var tw := b.create_tween().set_loops()
	tw.tween_property(b, "modulate", Color(1.35, 1.35, 1.35), 0.5)
	tw.tween_property(b, "modulate", Color.WHITE, 0.5)


static func _box(bg: Color, border: Color, border_w: int, radius: int, margin: int = 14) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(border_w)
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(margin)
	return s


static func _build() -> Theme:
	var t := Theme.new()
	var fv := FontVariation.new()
	fv.base_font = ThemeDB.fallback_font
	fv.variation_embolden = 0.55   # chunky type
	t.default_font = fv
	t.default_font_size = 30
	# Buttons, toggles (tabs), primary variation
	t.set_stylebox("normal", "Button", _box(PANEL_LIGHT, CYAN.darkened(0.45), 2, 16))
	t.set_stylebox("hover", "Button", _box(PANEL_LIGHT.lightened(0.1), CYAN, 2, 16))
	t.set_stylebox("pressed", "Button", _box(CYAN.darkened(0.55), CYAN, 3, 16))
	t.set_stylebox("disabled", "Button", _box(Color(0.07, 0.08, 0.12), Color(0.2, 0.23, 0.3), 2, 16))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_color("font_color", "Button", TEXT)
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_pressed_color", "Button", Color.WHITE)
	t.set_color("font_disabled_color", "Button", MUTED.darkened(0.3))
	t.set_type_variation("PrimaryButton", "Button")
	t.set_stylebox("normal", "PrimaryButton", _box(MAGENTA.darkened(0.55), MAGENTA, 3, 16))
	t.set_stylebox("hover", "PrimaryButton", _box(MAGENTA.darkened(0.4), MAGENTA.lightened(0.2), 3, 16))
	t.set_stylebox("pressed", "PrimaryButton", _box(MAGENTA.darkened(0.25), Color.WHITE, 3, 16))
	# Panels / cards
	t.set_stylebox("panel", "PanelContainer", _box(PANEL, CYAN.darkened(0.55), 2, 18))
	t.set_stylebox("panel", "Panel", _box(PANEL, CYAN.darkened(0.55), 2, 18))
	t.set_type_variation("CardPanel", "PanelContainer")
	t.set_stylebox("panel", "CardPanel", _box(PANEL_LIGHT, CYAN.darkened(0.35), 2, 18, 16))
	# Labels
	t.set_color("font_color", "Label", TEXT)
	t.set_type_variation("Heading", "Label")
	t.set_color("font_color", "Heading", CYAN)
	t.set_type_variation("Muted", "Label")
	t.set_color("font_color", "Muted", MUTED)
	# Bars and sliders
	t.set_stylebox("background", "ProgressBar", _box(Color(0.03, 0.04, 0.07), CYAN.darkened(0.6), 2, 10, 2))
	t.set_stylebox("fill", "ProgressBar", _box(CYAN, CYAN, 0, 10, 2))
	t.set_stylebox("slider", "HSlider", _box(Color(0.03, 0.04, 0.07), CYAN.darkened(0.6), 2, 8, 2))
	t.set_stylebox("grabber_area", "HSlider", _box(CYAN.darkened(0.3), CYAN, 0, 8, 2))
	t.set_stylebox("grabber_area_highlight", "HSlider", _box(CYAN, CYAN, 0, 8, 2))
	return t
