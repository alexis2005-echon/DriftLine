class_name UiTheme
extends RefCounted
## One shared look for every screen: "Expressway", road signs (docs/ui-redesign/DriftLine_UI_Full_Redesign_Mockup.html):
## Overpass, asphalt and card greys, green / blue / brown signs, a yellow plate for the one next action, white for what is
## selected. Every size and colour a screen needs is a token here (tests/test_ui_theme.gd scans scripts/ui for literals).
## get_theme() returns the cached Theme; screens call UiTheme.setup(root) after building their controls.
## Sizes are stage units, 1080 high: button 112 (148 for the big one), chip and segment 100, smallest text 30.

# --- palette -----------------------------------------------------------------------------------------
const ASPHALT := Color("#1c201f")    # the page
const CARD := Color("#2a302e")
const CARD2 := Color("#3b4340")
const LINE := Color("#6a7571")
const MUTED := Color("#c0cac6")
const GREEN := Color("#0a6b4a")      # sign: race and events
const BLUE := Color("#1a5fb4")       # sign: cars, services, police
const BROWN := Color("#7b4a20")      # sign: story, quests, trials
const GREY_SIGN := Color("#4a5451")  # sign: the driver
const YELLOW := Color("#ffc60b")     # the one next action
const INK := Color("#131615")
const RED := Color("#c4202e")        # you lose something
const RED_TEXT := Color("#ffa39b")
const RED_INK := Color("#a51522")    # red words on a white button
const OK := Color("#6fe0a6")
const OK_FILL := Color("#187a4f")    # toggle ON: white text on it is over 4.5:1
const HUD_PLATE := Color(0.075, 0.086, 0.082, 0.82)   # what the race HUD and its buttons sit on
const CUE_RED := Color("#a51522")   # the red road-sign cue on the HUD
const HUD_LINE := Color(1, 1, 1, 0.55)   # the edge of a HUD plate
const DIMMED := Color(0.42, 0.42, 0.42)   # a sign the first menu guide leaves unlit
const SLOT := Color("#0f1211")       # the dark trough of bars, segments and coins
const WHITE := Color("#ffffff")      # selected
# colour-blind sets (.cb-d and .cb-t of the mockup): ok, ok fill, red, red text
const CB_SETS := {
	"deuteranopia": [Color("#7cc4ff"), Color("#2b6da3"), Color("#a8480a"), Color("#ffb36b")],
	"protanopia": [Color("#7cc4ff"), Color("#2b6da3"), Color("#a8480a"), Color("#ffb36b")],
	"tritanopia": [Color("#5fe0d0"), Color("#0b766a"), Color("#c4204e"), Color("#ffa0b8")],
}
# older names, still read by screens not yet redrawn (removed in the clean-up)
const ORANGE := YELLOW
const ORANGE_LIP := Color("#6b5200")
const CYAN := Color("#3f86e0")       # boost, bars (fills and arcs only)
const CYAN_TEXT := Color("#8cc8ff")
const GOLD := YELLOW
const GOLD_LIP := ORANGE_LIP
const WARN := RED
const WARN_TEXT := RED_TEXT
const WARN_DEEP := RED
const GREEN_DEEP := OK_FILL
const GREEN_TEXT := OK
const TEXT := WHITE
const BG := ASPHALT
const PANEL := CARD
const PANEL_LIGHT := CARD2
const LIP := SLOT
const CHROME := Color("#E8EDF5")     # bright chrome: the name letters on a car's trunk

# Screen and overlay tokens (so no screen needs a literal colour)
const SCREEN_BG := BG
const PREVIEW_BG := Color("#252b29")         # 3D preview backdrop (garage, shop)
const PREVIEW_AMBIENT := Color("#d7dedb")
const DIM := Color(0.047, 0.055, 0.051, 0.8) # modal scrim (pause, results)
const SHADE_SOFT := Color(0.0, 0.0, 0.0, 0.25)
const MAP_BG := Color(0.075, 0.086, 0.082, 0.9)   # HUD chips and mini-map backing
const MAP_DIM := Color(0.55, 0.55, 0.6)   # the whole map behind a bright route (MAP-06)
const HUD_GLASS := Color(0.075, 0.086, 0.082, 0.72)   # race HUD bar, message slot and arrows: the road shows through
const HUD_TRACK := Color(1.0, 1.0, 1.0, 0.3)     # the empty part of a HUD bar or ring
const HUD_EDGE := Color(1.0, 1.0, 1.0, 0.55)
const PANEL_DARK := Color(0.075, 0.086, 0.082, 0.92)
const FLASH := Color(1.0, 1.0, 1.0, 0.85)
const LOCKED := Color(0.6, 0.6, 0.65)
const LOCKED_CAR := Color(0.5, 0.5, 0.55)
const LOCK_DIM := Color(0.075, 0.086, 0.082, 0.72)   # dim over a locked card
const NOTE := Color("#FFD966")
const ROUTE_LINE := Color("#ffffff")
const ROUTE_START := YELLOW
const ROUTE_END := WHITE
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
const STORY_INK := INK                    # eyes and glasses of the portraits
const TROPHY := {"bronze": Color("#E0A070"), "silver": Color("#D5DEE8"), "gold": Color("#FFD23F"), "platinum": Color("#9BE4E0")}
const ROOM_GARAGE: Array[Color] = [BLUE, ASPHALT]
const ROOM_SHOP: Array[Color] = [BLUE, ASPHALT]
const ROOM_EVENTS: Array[Color] = [GREEN, ASPHALT]
const ROOM_DRIVER: Array[Color] = [GREY_SIGN, ASPHALT]
const ROOM_SETTINGS: Array[Color] = [CARD2, ASPHALT]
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
	"F": Color("#c5cdc9"), "D": Color("#7fdca9"), "C": Color("#8cc8ff"),
	"B": Color("#cdb2ff"), "A": Color("#ffb078"), "S": Color("#ffc60b"),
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
	"deuteranopia": {"combo": YELLOW, "penalty": Color("#ffb36b"), "checkpoint": Color("#7cc4ff"), "perfect": YELLOW, "great": WHITE},
	"protanopia": {"combo": YELLOW, "penalty": Color("#ffb36b"), "checkpoint": Color("#7cc4ff"), "perfect": YELLOW, "great": WHITE},
	"tritanopia": {"combo": Color("#ffa0b8"), "penalty": Color("#ff6b5e"), "checkpoint": Color("#5fe0d0"), "perfect": Color("#ffa0b8"), "great": WHITE},
}

# --- type, spacing, shape ------------------------------------------------------------------------------
const SCALE: Array[int] = [30, 34, 36, 42, 56, 96]   # small, body, button, card title, heading, big numbers
const MIN_TEXT := 30
const HERO_PX := 170                                 # the place readout on the results screen (outside the scale on purpose)
const GRID := 8
const RADIUS := 16
const RADIUS_CARD := 20
const RADIUS_SIGN := 22
const DOCK_H := 192                                  # dock height, plus the bottom safe inset
const OUTLINE := 2
const BTN_PRIMARY := 148
const BTN_SECONDARY := 112
const BTN_ICON := 112
const CHIP_H := 64
const CHIP_TAP_H := 100
const PILL_H := 88
const GANTRY_H := 136
const PRESS_DROP := 4.0                              # button press: the plate dips and darkens
const PRESS_DOWN_S := 0.08
const PRESS_UP_S := 0.12

const FONT := "res://assets/fonts/Overpass-Variable.ttf"   # the one theme setting that picks the typeface
const FONT_HEAD := FONT
const FONT_BODY := FONT
const WGHT := 2003265652                              # OpenType 'wght' axis tag
const TNUM := 1953396077                              # OpenType 'tnum' feature tag: digits of one width
const ICON_NAMES: Array[String] = ["gear", "car", "cart", "flag", "star", "lock", "pause", "bolt", "back", "check", "diamond", "tri", "burst",
	"shop_tab", "garage_tab", "race_tab", "events_tab", "driver_tab", "engine", "drivetrain", "suspension", "tire", "package", "road", "muscle", "crown",
	"driving_tab", "sound_tab", "display_tab", "access_tab", "more_tab", "side_left", "side_right",
	"arrow_left", "arrow_right", "handbrake", "nitro",
	"curve_easy", "curve_medium", "curve_tight", "curve_hairpin", "disc", "map_pin",
	"cal", "wrench", "user", "next", "up", "x", "warn", "trophy", "cam", "play", "redo", "eng", "trans", "susp", "brake", "turbo", "nos", "tyre", "box", "slid", "spin", "kit", "paint", "rim", "decal", "light", "loff", "hb", "cop", "spike", "block", "heli", "radio", "net", "clock", "gift", "vol", "eye", "more", "rain", "sun", "house", "left", "right", "link", "taxi", "cone"]

static var colorblind := false
static var colorblind_type := "deuteranopia"   # deuteranopia | protanopia | tritanopia (UI-08)
static var text_scale := 1.0
static var reduced_motion := false
static var _theme: Theme
static var _icons := {}
static var _fonts := {}
static var _knobs := {}


## Palette for the current colour-blind type.
static func cb_palette() -> Dictionary:
	return CB_PALETTES.get(colorblind_type, CB_PALETTES.deuteranopia)


## Cue colours that change with the colour-blind setting.
static func combo_color() -> Color:
	return cb_palette().combo if colorblind else GOLD


static func ok_color() -> Color:
	return CB_SETS[colorblind_type][0] if colorblind else OK


static func ok_fill() -> Color:
	return CB_SETS[colorblind_type][1] if colorblind else OK_FILL


static var solid_plates := false    # Settings, Access: solid plates behind race text


static func hud_plate() -> Color:
	return Color(HUD_PLATE, 1.0) if solid_plates else HUD_PLATE


static func red() -> Color:
	return CB_SETS[colorblind_type][2] if colorblind else RED


static func red_text() -> Color:
	return CB_SETS[colorblind_type][3] if colorblind else RED_TEXT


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


## Nearest step of the type scale (ties go to the larger step).
static func snap(size: int) -> int:
	var best: int = SCALE[0]
	for s in SCALE:
		if absi(s - size) <= absi(best - size):
			best = s
	return best


## Font size: snapped to the type scale, then the player's text-size step applied. Never below MIN_TEXT.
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


## Slider knob: a white grip with an ink rim, 46 x 88 (the mockup's slider).
static func knob(_d: int = 88) -> Texture2D:
	if not _knobs.has("grip"):
		var img := Image.create(54, 96, false, Image.FORMAT_RGBA8)
		for y in 96:
			for x in 54:
				var edge := mini(mini(x, 53 - x), mini(y, 95 - y))
				var corner := mini(x, 53 - x) + mini(y, 95 - y)
				var col := Color(0, 0, 0, 0)
				if corner >= 8:
					col = WHITE if edge < 4 or edge >= 11 else INK
				img.set_pixel(x, y, col)
		_knobs["grip"] = ImageTexture.create_from_image(img)
	return _knobs["grip"]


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

## A flat rounded box. border_w 0 = no edge.
static func _box(bg: Color, border: Color, border_w: int, radius: int = RADIUS, margin: int = 14) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(border_w)
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(margin)
	return s


## A road sign: fill, a ring inset from the edge.
static func sign_box(fill: Color, ring: Color = WHITE, ring_w: int = 4, inset: int = 7, radius: int = RADIUS_SIGN, margin_h: int = 34, margin_v: int = 8) -> SignBox:
	return SignBox.new().setup(fill, ring, ring_w, inset, radius, margin_h, margin_v)


static func _load_font(path: String) -> Font:
	if ResourceLoader.exists(path):
		var f := load(path) as Font
		if f != null:
			return f
	return ThemeDB.fallback_font


static func _weight(w: int) -> Font:
	if not _fonts.has(w):
		var fv := FontVariation.new()
		fv.base_font = _load_font(FONT)
		fv.variation_opentype = {WGHT: w}
		fv.opentype_features = {TNUM: 1}
		_fonts[w] = fv
	return _fonts[w]


static func body_font() -> Font:
	return _weight(600)


static func bold_font() -> Font:
	return _weight(700)


static func head_font() -> Font:
	return _weight(800)


## 2 px dark outline plus a soft drop shadow, for text drawn over art (hero text, HUD numbers).
static func _style_text(t: Theme, type: String) -> void:
	t.set_constant("outline_size", type, OUTLINE * 2)
	t.set_color("font_outline_color", type, INK)
	t.set_color("font_shadow_color", type, Color(0, 0, 0, 0.35))
	t.set_constant("shadow_offset_x", type, 0)
	t.set_constant("shadow_offset_y", type, 6)
	t.set_constant("shadow_outline_size", type, OUTLINE * 2)


static func _button_text(t: Theme, type: String, text_c: Color, off_c: Color, font: Font) -> void:
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color",
			"icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_hover_pressed_color", "icon_focus_color"]:
		t.set_color(c, type, text_c)
	t.set_color("font_disabled_color", type, off_c)
	t.set_color("icon_disabled_color", type, off_c)
	t.set_font("font", type, font)
	t.set_font_size("font_size", type, 36)


static func _button_boxes(t: Theme, type: String, normal: StyleBox, pressed: StyleBox, disabled: StyleBox) -> void:
	t.set_stylebox("normal", type, normal)
	t.set_stylebox("hover", type, normal)
	t.set_stylebox("pressed", type, pressed)
	t.set_stylebox("hover_pressed", type, pressed)
	t.set_stylebox("disabled", type, disabled)
	t.set_stylebox("focus", type, StyleBoxEmpty.new())


## A plain button: face, edge; pressed = 22 % darker; disabled = faded into the page.
static func _button(t: Theme, type: String, face: Color, edge: Color, edge_w: int, text_c: Color, margin_h: int = 34, radius: int = RADIUS) -> void:
	_button_boxes(t, type, _box(face, edge, edge_w, radius, margin_h), _box(face.darkened(0.22), edge, edge_w, radius, margin_h),
		_box(face.lerp(ASPHALT, 0.55), edge.lerp(ASPHALT, 0.55), edge_w, radius, margin_h))
	_button_text(t, type, text_c, text_c.lerp(ASPHALT if face.get_luminance() > 0.5 else face, 0.35), head_font())
	for st in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var sb := t.get_stylebox(st, type) as StyleBoxFlat
		sb.content_margin_top = 8
		sb.content_margin_bottom = 8


## A sign button (the yellow next action, the white-and-red loss, the gantry signs).
static func _sign_button(t: Theme, type: String, face: Color, ring: Color, ring_w: int, inset: int, radius: int, text_c: Color) -> void:
	_button_boxes(t, type, sign_box(face, ring, ring_w, inset, radius), sign_box(face.darkened(0.22), ring.darkened(0.22), ring_w, inset, radius),
		sign_box(face.lerp(ASPHALT, 0.55), ring.lerp(ASPHALT, 0.55), ring_w, inset, radius))
	_button_text(t, type, text_c, text_c.lerp(ASPHALT, 0.35), head_font())


## A chip or segment: off = plain, on = white with ink words (white always means selected).
static func _toggle_button(t: Theme, type: String, radius: int, off_bg: Color, margin_h: int = 28) -> void:
	var off := _box(off_bg, LINE, 0, radius, margin_h)
	var on := _box(WHITE, WHITE, 0, radius, margin_h)
	for st in [off, on]:
		st.content_margin_top = 4
		st.content_margin_bottom = 4
	_button_boxes(t, type, off, on, off)
	_button_text(t, type, WHITE, MUTED.darkened(0.25), bold_font())
	for c in ["font_pressed_color", "font_hover_pressed_color", "icon_pressed_color", "icon_hover_pressed_color"]:
		t.set_color(c, type, INK)
	t.set_font_size("font_size", type, 34)


static func _variation(t: Theme, type: StringName, base: StringName) -> void:
	t.set_type_variation(type, base)


static func _build() -> Theme:
	var t := Theme.new()
	var head := head_font()
	t.default_font = body_font()
	t.default_font_size = 34
	# Buttons. The base type is the standard button (raised card colour, line edge).
	_button(t, "Button", CARD2, LINE, 3, WHITE)
	_variation(t, "SecondaryButton", "Button")
	for type in ["PrimaryButton", "GoldButton"]:   # the one next action: yellow plate, ink ring
		_variation(t, type, "Button")
		_sign_button(t, type, YELLOW, INK, 4, 5, RADIUS, INK)
	_variation(t, "DangerButton", "Button")
	_sign_button(t, "DangerButton", WHITE, RED, 5, 5, RADIUS, RED_INK)
	_variation(t, "SelButton", "Button")
	_button(t, "SelButton", WHITE, WHITE, 0, INK)
	_variation(t, "LockButton", "Button")
	_button(t, "LockButton", CARD, CARD2, 3, MUTED)
	_variation(t, "IconButton", "Button")
	_button(t, "IconButton", CARD2, LINE, 3, WHITE, 8)
	_variation(t, "TileButton", "Button")
	_button(t, "TileButton", CARD, CARD, 0, WHITE, 28, RADIUS_CARD)
	_variation(t, "ChipButton", "Button")
	_toggle_button(t, "ChipButton", 50, CARD2)
	_variation(t, "SegButton", "Button")
	_toggle_button(t, "SegButton", 13, Color(0, 0, 0, 0), 20)
	_variation(t, "OptButton", "Button")
	_toggle_button(t, "OptButton", RADIUS, SLOT)
	# Road signs: green (race and events), blue (cars and services), brown (story and quests), grey (driver), white (here)
	for s: Array in [["SignGreen", GREEN, WHITE], ["SignBlue", BLUE, WHITE], ["SignBrown", BROWN, WHITE], ["SignGrey", GREY_SIGN, WHITE], ["SignHere", WHITE, INK]]:
		_variation(t, s[0], "Button")
		_sign_button(t, s[0], s[1], s[2], 4, 7, RADIUS_SIGN, INK if s[0] == "SignHere" else WHITE)
		t.set_type_variation(str(s[0]) + "Panel", "PanelContainer")
		t.set_stylebox("panel", str(s[0]) + "Panel", sign_box(s[1], s[2], 4, 7, RADIUS_SIGN, 34, 28))
	# Labels
	t.set_color("font_color", "Label", WHITE)
	t.set_font_size("font_size", "Label", 34)
	_variation(t, "Heading", "Label")
	t.set_font("font", "Heading", head)
	t.set_color("font_color", "Heading", WHITE)
	_variation(t, "Hero", "Heading")
	_style_text(t, "Hero")
	_variation(t, "Muted", "Label")
	t.set_color("font_color", "Muted", MUTED)
	_variation(t, "Bold", "Label")
	t.set_font("font", "Bold", bold_font())
	t.set_color("font_color", "RichTextLabel", WHITE)
	t.set_color("default_color", "RichTextLabel", WHITE)
	# Panels: card, the dark trough, the HUD plate, the white note, the dialog window
	var card := _box(CARD, CARD, 0, RADIUS_CARD, 24)
	card.content_margin_left = 28
	card.content_margin_right = 28
	for type in ["PanelContainer", "Panel"]:
		t.set_stylebox("panel", type, card)
	for type: String in ["CardPanel", "Tile"]:
		_variation(t, type, "PanelContainer")
		t.set_stylebox("panel", type, card)
	_variation(t, "InkPanel", "PanelContainer")
	t.set_stylebox("panel", "InkPanel", _box(SLOT, SLOT, 0, 18, 6))
	_variation(t, "PlatePanel", "PanelContainer")
	t.set_stylebox("panel", "PlatePanel", _box(Color(INK, 0.9), Color(WHITE, 0.55), 3, 18, 18))
	_variation(t, "WhitePanel", "PanelContainer")
	t.set_stylebox("panel", "WhitePanel", _box(WHITE, WHITE, 0, 18, 24))
	_variation(t, "DialogPanel", "PanelContainer")
	t.set_stylebox("panel", "DialogPanel", sign_box(ASPHALT, WHITE, 4, 7, 28, 52, 44))
	# Bars and sliders
	t.set_stylebox("background", "ProgressBar", _box(SLOT, SLOT, 0, 6, 0))
	t.set_stylebox("fill", "ProgressBar", _box(WHITE, WHITE, 0, 4, 0))
	var trk := _box(SLOT, SLOT, 0, 9, 0)
	trk.content_margin_top = 9
	trk.content_margin_bottom = 9
	t.set_stylebox("slider", "HSlider", trk)
	t.set_stylebox("grabber_area", "HSlider", StyleBoxEmpty.new())
	t.set_stylebox("grabber_area_highlight", "HSlider", StyleBoxEmpty.new())
	for g in ["grabber", "grabber_highlight", "grabber_disabled"]:
		t.set_icon(g, "HSlider", knob())
	t.set_constant("center_grabber", "HSlider", 1)
	return t
