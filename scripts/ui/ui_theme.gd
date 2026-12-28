class_name UiTheme
extends RefCounted
## One shared look for every screen (UI mockup, ui-reference/DriftLine-UI-Mockup.html): Lilita One headings and buttons, Rubik
## body, an 8 px grid, 14 px corners, chunky buttons with a "lip" that compresses on press, the shared palette and the type
## scale below. Every size and colour a screen needs is a token here (tests/test_ui_theme.gd scans scripts/ui for literals).
## get_theme() returns the cached Theme; screens call UiTheme.setup(root) after building their controls.
## Sizes in the mockup are real 1080-wide px: primary button 144, secondary 128, icon button 128, tappable chip 128.

# --- palette -----------------------------------------------------------------------------------------
const INK := Color("#14202E")        # UI base, outlines, bars
const ORANGE := Color("#FF7A1A")     # drift orange: primary buttons, score
const ORANGE_LIP := Color("#B9520C") # the underside of a primary button
const CYAN := Color("#1FA7D6")       # turbo cyan: boost, bars (fills and arcs only)
const CYAN_TEXT := Color("#55C8F0")  # cyan for text
const GOLD := Color("#FFD23F")       # rewards, active boost
const GOLD_LIP := Color("#B38E12")
const WARN := Color("#D8453A")       # warn red (fills and borders only)
const WARN_TEXT := Color("#FF8A7E")  # warn red for text
const WARN_DEEP := Color("#C0392B")  # badge red: white text on it is 5.4:1
const GREEN := Color("#2E9E5B")      # go green (fills and borders only)
const GREEN_DEEP := Color("#247A47")   # toggle ON: white text on it is 5.3:1
const GREEN_TEXT := Color("#6FD69A") # green for text
const TEXT := Color("#F4F7FB")
const MUTED := Color("#A9B7C6")      # TEXT_MUTED: 7.6:1 on PANEL

const BG := Color("#0E1722")         # BACKDROP
const PANEL := Color("#1C2B3D")
const PANEL_LIGHT := Color("#243649")  # PANEL_RAISED
const LINE := Color("#34495F")       # borders and dividers
const LIP := Color("#0A111A")        # the underside of a secondary button
const CHROME := Color("#E8EDF5")     # bright chrome: the name letters on a car's trunk

# Screen and overlay tokens (so no screen needs a literal colour)
const SCREEN_BG := BG
const PREVIEW_BG := Color("#18293C")         # 3D preview backdrop (garage, shop)
const PREVIEW_AMBIENT := Color("#CCD9F2")
const DIM := Color(0.04, 0.067, 0.102, 0.78) # modal scrim (pause, results)
const SHADE_SOFT := Color(0.0, 0.0, 0.0, 0.25)
const MAP_BG := Color(0.078, 0.125, 0.18, 0.86)   # HUD chips and mini-map backing
const MAP_DIM := Color(0.55, 0.55, 0.6)   # the whole map behind a bright route (MAP-06)
const HUD_GLASS := Color(0.078, 0.125, 0.18, 0.62)   # race HUD bar, message slot and arrows: the road shows through
const HUD_TRACK := Color(0.957, 0.969, 0.984, 0.3)     # the empty part of a HUD bar or ring
const HUD_EDGE := Color(1.0, 1.0, 1.0, 0.12)
const PANEL_DARK := Color(0.05, 0.06, 0.09, 0.88)
const FLASH := Color(1.0, 1.0, 1.0, 0.85)
const LOCKED := Color(0.6, 0.6, 0.65)
const LOCKED_CAR := Color(0.5, 0.5, 0.55)
const LOCK_DIM := Color(0.055, 0.09, 0.133, 0.72)   # dim over a locked card
const NOTE := Color("#FFD966")
const ROUTE_LINE := Color("#FF7A1A")
const ROUTE_START := Color("#6FD69A")
const ROUTE_END := Color("#55C8F0")
const BAR_BUST := Color("#FF4033")
const POLICE_RED := Color("#FF4336")    # GDM-31: the light bar, on the map and in the heat lamps
const POLICE_BLUE := Color("#4F9BFF")
const BLOCK_RED := Color("#E2362B")
const ALERT_RED := Color("#B3241C")     # message plates: white text on them
const ALERT_GOLD := Color("#5A430A")
const ALERT_BLUE := Color("#1D4FA3")
const BAR_ESCAPE := Color("#4D99FF")
const SUSPECT := Color("#FF8A7E")
const PURSUER := Color("#FFD23F")
const SWATCH_NONE := Color(0.3, 0.32, 0.38)
const SWATCH_EDGE := Color(0.0, 0.0, 0.0, 0.5)
# Curve arrow (UI-22): the shape, the word and the distance carry the meaning, the colour repeats it
const CURVE_EASY := Color("#6FD69A")
const CURVE_MEDIUM := Color("#FFD23F")
const CURVE_TIGHT := Color("#FF9A4D")
const CURVE_HAIRPIN := Color("#FF6B5E")
# Pink slip (GDM-24)
const SLIP_PAPER := Color("#F9C3D2")
const SLIP_ROAD := Color("#EFA0B7")
const SLIP_FADED := Color("#C98A9D")
const SLIP_INK := Color("#8E2347")

# Hub (UI-13): room backgrounds (top, bottom), card fills and the Race room stage
const STORY_MAP := Color(0.42, 0.45, 0.5)            # the home map behind a story chapter
const STORY_INK := Color("#14202E")                    # eyes and glasses of the portraits
const TROPHY := {"bronze": Color("#E0A070"), "silver": Color("#D5DEE8"), "gold": Color("#FFD23F"), "platinum": Color("#9BE4E0")}
const ROOM_GARAGE: Array[Color] = [Color("#127079"), Color("#0A3340")]
const ROOM_SHOP: Array[Color] = [Color("#5B3FA6"), Color("#281A52")]
const ROOM_EVENTS: Array[Color] = [Color("#B8432B"), Color("#4A1824")]
const ROOM_DRIVER: Array[Color] = [Color("#1C7550"), Color("#0B322D")]
const ROOM_SETTINGS: Array[Color] = [Color("#40566D"), Color("#17212D")]
const CUE_BACKDROP := Color("#4A5563")        # settings: the race-cue preview panel
const ROOM_STREAK := Color(1.0, 1.0, 1.0, 0.055)
const KERB_LIGHT := Color("#F4F1EA")
const CARD_BLUE := Color("#1B3B8C")
const CARD_RUST := Color("#E8622C")           # ink text on it
const CARD_AMBER := Color("#9A5A0C")
const STAGE_SKY := Color("#2B4F6E")
const STAGE_GRASS := Color("#1F5B45")
const STAGE_ASPHALT := Color("#2A3444")
const STAGE_MARK := Color("#141A24")
const STAGE_SMOKE := Color(0.86, 0.9, 0.95, 0.42)

# Tier colours (UI mockup): F grey, D green, C cyan, B violet, A orange, S gold. Tier letters always sit next to them.
const TIERS := {
	"F": Color("#9AA8B6"), "D": Color("#6FD69A"), "C": Color("#55C8F0"),
	"B": Color("#B99BFF"), "A": Color("#FF9A4D"), "S": Color("#FFD23F"),
}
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
# UI-08 colour-blind cue palettes (combo, penalty, checkpoint, popup tiers). The words and shapes always come with them.
const CB_PALETTES := {
	"deuteranopia": {"combo": Color("#FFD23F"), "penalty": Color("#F29BFF"), "checkpoint": Color("#55C8F0"), "perfect": Color("#FFD23F"), "great": Color("#FFFFFF")},
	"protanopia": {"combo": Color("#FFD23F"), "penalty": Color("#F29BFF"), "checkpoint": Color("#55C8F0"), "perfect": Color("#FFD23F"), "great": Color("#FFFFFF")},
	"tritanopia": {"combo": Color("#FF9EC4"), "penalty": Color("#FF6B5E"), "checkpoint": Color("#4FD8C4"), "perfect": Color("#FF9EC4"), "great": Color("#FFFFFF")},
}

# --- type, spacing, shape ------------------------------------------------------------------------------
const SCALE: Array[int] = [12, 16, 28, 32, 48, 96]   # type scale at 1080 px wide
const MIN_TEXT := 12
const HERO_PX := 170                                 # the place readout on the results screen (outside the scale on purpose)
const GRID := 8
const RADIUS := 14
const RADIUS_CARD := 28                              # hub cards and dock tabs
const DOCK_H := 192                                  # dock height, plus the bottom safe inset
const OUTLINE := 2
const LIP_PX := 12                                   # button underside
const BTN_PRIMARY := 144
const BTN_SECONDARY := 128
const BTN_ICON := 128
const CHIP_H := 64
const CHIP_TAP_H := 128
const PILL_H := 72
const PRESS_DROP := 10.0                             # button press: drop 10 px over 0.08 s, back over 0.12 s
const PRESS_DOWN_S := 0.08
const PRESS_UP_S := 0.12

const FONT_HEAD := "res://assets/fonts/LilitaOne-Regular.ttf"
const FONT_BODY := "res://assets/fonts/Rubik-Variable.ttf"
const WGHT := 2003265652                              # OpenType 'wght' axis tag
const ICON_NAMES: Array[String] = ["gear", "car", "cart", "flag", "star", "lock", "pause", "bolt", "back", "check", "diamond", "tri", "burst",
	"shop_tab", "garage_tab", "race_tab", "events_tab", "driver_tab", "engine", "drivetrain", "suspension", "tire", "package", "road", "muscle", "crown",
	"driving_tab", "sound_tab", "display_tab", "access_tab", "more_tab", "side_left", "side_right",
	"arrow_left", "arrow_right", "handbrake", "nitro",
	"curve_easy", "curve_medium", "curve_tight", "curve_hairpin", "disc", "map_pin"]

static var colorblind := false
static var colorblind_type := "deuteranopia"   # deuteranopia | protanopia | tritanopia (UI-08)
static var text_scale := 1.0
static var reduced_motion := false
static var _theme: Theme
static var _icons := {}
static var _knobs := {}


## Palette for the current colour-blind type.
static func cb_palette() -> Dictionary:
	return CB_PALETTES.get(colorblind_type, CB_PALETTES.deuteranopia)


## Cue colours that change with the colour-blind setting.
static func combo_color() -> Color:
	return cb_palette().combo if colorblind else GOLD


static func penalty_color() -> Color:
	return cb_palette().penalty if colorblind else WARN_TEXT


static func checkpoint_color() -> Color:
	return cb_palette().checkpoint if colorblind else GREEN_TEXT


## A text colour lightened until it reads at 4.5:1 on every panel colour (UI-08). Fills and borders keep the original.
static func readable(c: Color) -> Color:
	var out := c
	for i in 12:
		var ok := true
		for bg in [BG, PANEL, PANEL_LIGHT]:
			if Contrast.ratio(out, bg) < 4.5:
				ok = false
		if ok:
			break
		out = out.lerp(Color.WHITE, 0.12)
	return out


static func tier_color(tier: String) -> Color:
	return readable((TIERS_CB if colorblind else TIERS).get(tier, TEXT))


## The tier fill colour for badges (dark text sits on it).
static func tier_fill(tier: String) -> Color:
	return (TIERS_CB if colorblind else TIERS).get(tier, MUTED)


static func category_color(cat: String) -> Color:
	return (CATEGORIES_CB if colorblind else CATEGORIES).get(cat, TEXT)


## Nearest step of the type scale (ties go to the smaller step).
static func snap(size: int) -> int:
	var best: int = SCALE[0]
	for s in SCALE:
		if absi(s - size) < absi(best - size):
			best = s
	return best


## Font size: snapped to the type scale, then the player's text-size step applied. Never below 12 px.
static func fs(size: int) -> int:
	return maxi(roundi(snap(size) * text_scale), MIN_TEXT)


## The results place readout (1ST, 2ND): 220 px at 1080 wide, with the text-size step applied.
static func fs_hero() -> int:
	return roundi(HERO_PX * text_scale)


## A token with less opacity.
static func faded(token: Color, alpha: float) -> Color:
	return Color(token, alpha)


## Multiple of the 8 px grid.
static func sp(units: int) -> int:
	return units * GRID


## One of the shared icons (see ICON_NAMES). White; tint with modulate.
static func icon(icon_name: String) -> Texture2D:
	if not _icons.has(icon_name):
		var path := "res://assets/ui/icons/%s.svg" % icon_name
		_icons[icon_name] = load(path) if ResourceLoader.exists(path) else null
	return _icons[icon_name]


## The top-down car silhouette (white; tint with modulate).
static func car_top() -> Texture2D:
	if not _icons.has("_car_top"):
		_icons["_car_top"] = load("res://assets/ui/car_top.svg") if ResourceLoader.exists("res://assets/ui/car_top.svg") else null
	return _icons["_car_top"]


## Slider knob: a white disc with an orange ring, 72 px by default (the settings sliders use 84).
static func knob(d: int = 72) -> Texture2D:
	if not _knobs.has(d):
		var img := Image.create(d, d, false, Image.FORMAT_RGBA8)
		var c := Vector2(d * 0.5 - 0.5, d * 0.5 - 0.5)
		var edge := d * 0.5 - 0.5
		var ring := 6.5 if d <= 72 else 10.0
		for y in d:
			for x in d:
				var r := Vector2(x, y).distance_to(c)
				var col := Color(0, 0, 0, 0)
				if r <= edge:
					col = ORANGE if r > edge - ring else TEXT
					if r > edge - 1.0:
						col.a = 0.6
				img.set_pixel(x, y, col)
		_knobs[d] = ImageTexture.create_from_image(img)
	return _knobs[d]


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
		if n is BaseButton:
			_wire_press(n as BaseButton)
	for ch in n.get_children():
		_walk(ch, tap)


## Press animation: the button drops 10 px in 0.08 s and comes back in 0.12 s (its lip shrinks with it). Uses the visual-only
## offset transform so containers and hit tests ignore it. Skipped with Reduced motion.
static func _wire_press(b: BaseButton) -> void:
	if b.has_meta("press_wired"):
		return
	b.set_meta("press_wired", true)
	b.offset_transform_enabled = true
	b.offset_transform_visual_only = true
	b.button_down.connect(_press.bind(b, PRESS_DROP, PRESS_DOWN_S))
	b.button_up.connect(_press.bind(b, 0.0, PRESS_UP_S))


static func _press(b: BaseButton, drop: float, secs: float) -> void:
	if reduced_motion or not b.is_inside_tree():
		b.offset_transform_position = Vector2.ZERO
		return
	var tw := b.create_tween()
	tw.tween_property(b, "offset_transform_position", Vector2(0.0, drop), secs)


## Pulsing glow used for the single highlighted FTUE button.
static func pulse(b: Control, restyle: bool = true) -> void:
	if restyle:
		b.theme_type_variation = &"PrimaryButton"
	if reduced_motion or not b.is_inside_tree():
		return
	var tw := b.create_tween().set_loops()
	tw.tween_property(b, "modulate", Color(1.2, 1.2, 1.2), 0.5)
	tw.tween_property(b, "modulate", Color.WHITE, 0.5)


# --- theme building -------------------------------------------------------------------------------------

## A rounded box. lip > 0 draws a hard coloured underside of that many px (the button "lip").
static func _box(bg: Color, border: Color, border_w: int, radius: int = RADIUS, margin: int = 14, lip_color: Color = Color(0, 0, 0, 0), lip: int = 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(border_w)
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(margin)
	if lip > 0:
		s.shadow_color = lip_color
		s.shadow_size = 1
		s.shadow_offset = Vector2(0, lip)
	return s


static func _load_font(path: String) -> Font:
	if ResourceLoader.exists(path):
		var f := load(path) as Font
		if f != null:
			return f
	return ThemeDB.fallback_font


static func _body_weight(w: int) -> Font:
	var fv := FontVariation.new()
	fv.base_font = _load_font(FONT_BODY)
	fv.variation_opentype = {WGHT: w}
	return fv


static func body_font() -> Font:
	return _body_weight(500)


static func bold_font() -> Font:
	return _body_weight(700)


static func head_font() -> Font:
	return _load_font(FONT_HEAD)


## 2 px dark outline plus a soft drop shadow, for text drawn over art (hero text, HUD numbers).
static func _style_text(t: Theme, type: String) -> void:
	t.set_constant("outline_size", type, OUTLINE * 2)
	t.set_color("font_outline_color", type, INK)
	t.set_color("font_shadow_color", type, Color(0, 0, 0, 0.35))
	t.set_constant("shadow_offset_x", type, 0)
	t.set_constant("shadow_offset_y", type, 6)
	t.set_constant("shadow_outline_size", type, OUTLINE * 2)


## A button type: face colour, edge, lip colour, text colour.
static func _button(t: Theme, type: String, face: Color, edge: Color, edge_w: int, lip_c: Color, text_c: Color, margin_h: int = 32) -> void:
	var normal := _box(face, edge, edge_w, RADIUS, margin_h, lip_c, LIP_PX)
	var hover := _box(face.lightened(0.06), edge, edge_w, RADIUS, margin_h, lip_c, LIP_PX)
	var pressed := _box(face.darkened(0.04), edge, edge_w, RADIUS, margin_h, lip_c, 2)   # the lip shrinks while the face drops
	var disabled := _box(face.darkened(0.45).lerp(PANEL, 0.4), LINE, edge_w, RADIUS, margin_h)
	for st in [normal, hover, pressed, disabled]:
		st.content_margin_top = 8
		st.content_margin_bottom = 8
	t.set_stylebox("normal", type, normal)
	t.set_stylebox("hover", type, hover)
	t.set_stylebox("pressed", type, pressed)
	t.set_stylebox("hover_pressed", type, pressed)
	t.set_stylebox("disabled", type, disabled)
	t.set_stylebox("focus", type, StyleBoxEmpty.new())
	t.set_color("font_color", type, text_c)
	t.set_color("font_hover_color", type, text_c)
	t.set_color("font_pressed_color", type, text_c)
	t.set_color("font_hover_pressed_color", type, text_c)
	t.set_color("font_disabled_color", type, MUTED.darkened(0.25))
	t.set_color("icon_normal_color", type, text_c)
	t.set_color("icon_hover_color", type, text_c)
	t.set_color("icon_pressed_color", type, text_c)
	t.set_color("icon_disabled_color", type, MUTED.darkened(0.25))
	t.set_font("font", type, head_font())
	t.set_font_size("font_size", type, 32)


## A flat toggle (chip or segment): off = plain, on = filled.
static func _toggle_button(t: Theme, type: String, radius: int, off_bg: Color, on_bg: Color, off_text: Color, on_text: Color, underline: bool) -> void:
	var off := _box(off_bg, LINE, 2 if radius > 30 else 0, radius, 24)
	var on := _box(on_bg, ORANGE if radius > 30 else on_bg, 2 if radius > 30 else 0, radius, 24)
	if underline:
		on.border_color = ORANGE
		on.border_width_bottom = 6
	for st in [off, on]:
		st.content_margin_top = 4
		st.content_margin_bottom = 4
	t.set_stylebox("normal", type, off)
	t.set_stylebox("hover", type, off)
	t.set_stylebox("pressed", type, on)
	t.set_stylebox("hover_pressed", type, on)
	t.set_stylebox("disabled", type, off)
	t.set_stylebox("focus", type, StyleBoxEmpty.new())
	t.set_color("font_color", type, off_text)
	t.set_color("font_hover_color", type, off_text)
	t.set_color("font_pressed_color", type, on_text)
	t.set_color("font_hover_pressed_color", type, on_text)
	t.set_color("font_disabled_color", type, MUTED.darkened(0.25))
	t.set_font("font", type, bold_font())
	t.set_font_size("font_size", type, 32)


static func _build() -> Theme:
	var t := Theme.new()
	var head := head_font()
	t.default_font = body_font()
	t.default_font_size = 32
	# Buttons. The base type is the secondary button (raised panel colour, line edge, dark lip).
	_button(t, "Button", PANEL_LIGHT, LINE, 3, LIP, TEXT)
	t.set_type_variation("SecondaryButton", "Button")
	t.set_type_variation("PrimaryButton", "Button")
	_button(t, "PrimaryButton", ORANGE, ORANGE, 0, ORANGE_LIP, INK)
	t.set_type_variation("GoldButton", "Button")
	_button(t, "GoldButton", GOLD, GOLD, 0, GOLD_LIP, INK)
	t.set_type_variation("IconButton", "Button")
	_button(t, "IconButton", PANEL_LIGHT, LINE, 3, LIP, TEXT, 8)
	t.set_type_variation("TileButton", "Button")
	_button(t, "TileButton", PANEL, LINE, 3, LIP, TEXT, 28)
	t.set_type_variation("ChipButton", "Button")
	_toggle_button(t, "ChipButton", 64, PANEL_LIGHT, ORANGE, TEXT, INK, false)
	t.set_type_variation("SegButton", "Button")
	_toggle_button(t, "SegButton", 10, Color(0, 0, 0, 0), PANEL_LIGHT, MUTED, TEXT, true)
	t.set_type_variation("OptButton", "Button")
	_toggle_button(t, "OptButton", RADIUS, INK, ORANGE, TEXT, INK, false)
	# Labels
	t.set_color("font_color", "Label", TEXT)
	t.set_font_size("font_size", "Label", 32)
	t.set_type_variation("Heading", "Label")
	t.set_font("font", "Heading", head)
	t.set_color("font_color", "Heading", TEXT)
	t.set_type_variation("Hero", "Heading")
	_style_text(t, "Hero")
	t.set_type_variation("Muted", "Label")
	t.set_color("font_color", "Muted", MUTED)
	t.set_type_variation("Bold", "Label")
	t.set_font("font", "Bold", bold_font())
	t.set_color("font_color", "RichTextLabel", TEXT)
	t.set_color("default_color", "RichTextLabel", TEXT)
	# Panels: PANEL with a line edge; CardPanel and Tile are the raised variants
	t.set_stylebox("panel", "PanelContainer", _box(PANEL, LINE, 3, RADIUS, 24))
	t.set_stylebox("panel", "Panel", _box(PANEL, LINE, 3, RADIUS, 24))
	t.set_type_variation("CardPanel", "PanelContainer")
	t.set_stylebox("panel", "CardPanel", _box(PANEL_LIGHT, LINE, 3, RADIUS, 20))
	t.set_type_variation("Tile", "PanelContainer")
	t.set_stylebox("panel", "Tile", _box(PANEL, LINE, 3, RADIUS, 28, LIP, 10))
	t.set_type_variation("InkPanel", "PanelContainer")
	t.set_stylebox("panel", "InkPanel", _box(INK, LINE, 3, RADIUS, 8))
	# Bars and sliders (track = INK with a line edge)
	t.set_stylebox("background", "ProgressBar", _box(INK, LINE, 2, 12, 2))
	t.set_stylebox("fill", "ProgressBar", _box(CYAN, CYAN, 0, 10, 2))
	# the track height comes from the stylebox minimum size, so give it vertical content margin (about 28 px)
	var trk := _box(INK, LINE, 2, 14, 0)
	trk.content_margin_top = 12
	trk.content_margin_bottom = 12
	var fil := _box(ORANGE, ORANGE, 0, 14, 0)
	fil.content_margin_top = 14
	fil.content_margin_bottom = 14
	t.set_stylebox("slider", "HSlider", trk)
	t.set_stylebox("grabber_area", "HSlider", fil)
	t.set_stylebox("grabber_area_highlight", "HSlider", fil)
	t.set_icon("grabber", "HSlider", knob())
	t.set_icon("grabber_highlight", "HSlider", knob())
	t.set_icon("grabber_disabled", "HSlider", knob())
	t.set_constant("center_grabber", "HSlider", 1)
	return t
