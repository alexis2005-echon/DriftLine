class_name UiWidgets
extends RefCounted
## The shared pieces of every screen (UI mockup): lip buttons, icon buttons, chips, wallet pills, segmented controls,
## toggles, bars, panels, a lock overlay, reward cards and the standard screen shell (backdrop, safe-area margins, header with
## a back button). Everything is built from UiTheme tokens. Static helpers; nothing here keeps state.

const DEADZONE := 16
const KEEPS_DRAG := &"keeps_drag"   # set_meta() on a control whose own drag must not scroll the list (the car preview)


## A Label. variation: "" | Heading | Hero | Muted | Bold. size goes through UiTheme.fs().
static func label(text: String, size: int = 32, variation: StringName = &"", color: Variant = null) -> Label:
	var l := Label.new()
	l.text = text
	if variation != &"":
		l.theme_type_variation = variation
	l.add_theme_font_size_override("font_size", UiTheme.fs(size))
	if color is Color:
		l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## A button. kind: primary (yellow, the one next action) | secondary | gold | danger (you lose something) | sel | lock.
## height 148 for the big one, 112 otherwise.
static func button(text: String, kind: String = "secondary", height: int = UiTheme.BTN_SECONDARY, font: int = 36, icon_name: String = "") -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	match kind:
		"primary":
			b.theme_type_variation = &"PrimaryButton"
		"gold":
			b.theme_type_variation = &"GoldButton"
		"danger":
			b.theme_type_variation = &"DangerButton"
		"sel":
			b.theme_type_variation = &"SelButton"
		"lock":
			b.theme_type_variation = &"LockButton"
	b.custom_minimum_size = Vector2(0, height)
	b.add_theme_font_size_override("font_size", UiTheme.fs(font))
	if icon_name != "":
		b.icon = UiTheme.icon(icon_name)
		b.expand_icon = true
		b.add_theme_constant_override("icon_max_width", 48)
		b.add_theme_constant_override("h_separation", 16)
	return b


## Kept for older callers: a secondary lip button with an optional icon.
static func icon_button(text: String, icon_name: String, font_size: int = 28) -> Button:
	return button(text, "secondary", UiTheme.BTN_SECONDARY, font_size, icon_name)


## A 112 x 112 icon button (back, pause, settings).
static func icon_btn(icon_name: String, tint: Color = UiTheme.TEXT) -> Button:
	var b := Button.new()
	b.theme_type_variation = &"IconButton"
	b.focus_mode = Control.FOCUS_NONE
	b.icon = UiTheme.icon(icon_name)
	b.expand_icon = true
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.add_theme_constant_override("icon_max_width", 64)
	b.add_theme_color_override("icon_normal_color", tint)
	b.add_theme_color_override("icon_hover_color", tint)
	b.add_theme_color_override("icon_pressed_color", tint)
	b.custom_minimum_size = Vector2(UiTheme.BTN_ICON, UiTheme.BTN_ICON)
	return b


## A small tag with text (tier range, length, mode): 64 px tall. fg is the text colour.
static func chip(text: String, fg: Color = UiTheme.TEXT, bg: Color = UiTheme.PANEL_LIGHT, size: int = 32, icon_name: String = "") -> PanelContainer:
	var pc := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(9)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	pc.add_theme_stylebox_override("panel", sb)
	pc.custom_minimum_size = Vector2(0, UiTheme.CHIP_H)
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pc.add_child(row)
	if icon_name != "":
		var tr := TextureRect.new()
		tr.texture = UiTheme.icon(icon_name)
		tr.custom_minimum_size = Vector2(36, 36)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		tr.modulate = fg if Contrast.ratio(fg, bg) >= 4.5 else UiTheme.readable(fg)
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(tr)
	var fg_text := fg if Contrast.ratio(fg, bg) >= 4.5 else UiTheme.readable(fg)   # dark ink on an orange chip stays dark
	row.add_child(label(text, size, &"Bold", fg_text))
	return pc


## A tappable filter chip (100 px tall, toggle). on = white.
static func chip_button(text: String, on: bool, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.theme_type_variation = &"ChipButton"
	b.toggle_mode = true
	b.button_pressed = on
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, UiTheme.CHIP_TAP_H)
	b.add_theme_font_size_override("font_size", UiTheme.fs(32))
	b.pressed.connect(cb)
	return b


## A wallet / reward pill: coin plus value, 88 px tall. coin: "dd" | "au" | "" (no coin).
static func pill(value: String, coin: String = "dd", height: int = UiTheme.PILL_H, font: int = 32) -> PanelContainer:
	var pc := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = UiTheme.SLOT
	sb.set_corner_radius_all(14)
	sb.content_margin_left = 12 if coin != "" else 24
	sb.content_margin_right = 24
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	pc.add_theme_stylebox_override("panel", sb)
	pc.custom_minimum_size = Vector2(0, height)
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pc.add_child(row)
	if coin != "":
		var c := UiCoin.new(coin == "au")
		c.custom_minimum_size = Vector2(height - 24, height - 24)
		c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(c)
	row.add_child(label(value, font, &"Bold"))
	return pc


## A price pill: "250" on a Drift Dollar coin or "5" on a Gold coin.
static func price_pill(text: String, gold_currency: bool) -> PanelContainer:
	return pill(text.replace(" DD", "").replace(" GOLD", ""), "au" if gold_currency else "dd")


## The hexagonal tier badge.
static func tier_badge(tier: String, px: int = 88) -> TierBadge:
	return TierBadge.new(tier, px)


## Segmented control (tabs, text size, colour-blind mode): options are labels, selected is the active index.
## cb(index) is called when another segment is tapped. Each segment is at least 128 px tall; the active one is marked by an
## orange underline and a raised face, not by colour alone.
static func segmented(options: Array, selected: int, cb: Callable, font: int = 32) -> PanelContainer:
	var pc := PanelContainer.new()
	pc.theme_type_variation = &"InkPanel"
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	pc.add_child(row)
	var group := ButtonGroup.new()
	for i in options.size():
		var b := Button.new()
		b.text = str(options[i])
		b.theme_type_variation = &"SegButton"
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = i == selected
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, UiTheme.BTN_SECONDARY)
		b.add_theme_font_size_override("font_size", UiTheme.fs(font))
		b.pressed.connect(cb.bind(i))
		row.add_child(b)
	return pc


## ON / OFF toggle bound to a callback(on).
static func toggle(on: bool, cb: Callable) -> UiToggle:
	var t := UiToggle.new()
	t.button_pressed = on
	t.toggled.connect(cb)
	return t


## A progress bar 0..1 (24 px by default). colour overrides the cyan fill.
static func bar(value: float, color: Variant = null, height: int = 24) -> ProgressBar:
	var b := ProgressBar.new()
	b.max_value = 1.0
	b.step = 0.001
	b.value = clampf(value, 0.0, 1.0)
	b.show_percentage = false
	b.custom_minimum_size = Vector2(0, height)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if color is Color:
		var fill := StyleBoxFlat.new()
		fill.bg_color = color
		fill.set_corner_radius_all(10)
		b.add_theme_stylebox_override("fill", fill)
	return b


## A stat row: name, bar, value (garage). value 0..100.
static func stat_row(stat_name: String, value: float, color: Variant = null) -> HBoxContainer:
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", 24)
	var n := label(stat_name, 32, &"Muted")
	n.custom_minimum_size = Vector2(220, 0)
	r.add_child(n)
	var b := bar(value / 100.0, color, 32)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	r.add_child(b)
	var v := label(str(int(value)), 32, &"Bold")
	v.custom_minimum_size = Vector2(80, 0)
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	r.add_child(v)
	return r


## A panel (PANEL fill, line edge). border recolours the edge (gold for a highlight, cyan for the Turbo row).
static func panel(border: Variant = null, raised: bool = false) -> PanelContainer:
	var pc := PanelContainer.new()
	if raised:
		pc.theme_type_variation = &"CardPanel"
	if border is Color:
		var sb := StyleBoxFlat.new()
		sb.bg_color = UiTheme.PANEL_LIGHT if raised else UiTheme.PANEL
		sb.border_color = border
		sb.set_border_width_all(3)
		sb.set_corner_radius_all(UiTheme.RADIUS)
		sb.set_content_margin_all(24)
		pc.add_theme_stylebox_override("panel", sb)
	return pc


## A reward card: big value, small caption. accent colours the value.
static func reward_card(value: String, caption: String, accent: Color = UiTheme.GOLD) -> PanelContainer:
	var pc := panel(accent, true)
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pc.add_child(v)
	var a := label(value, 32, &"Heading", UiTheme.readable(accent))
	a.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(a)
	var b := label(caption, 16, &"Muted")
	b.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(b)
	return pc


## Dims a card and puts a lock icon and the reason (for example "Lv 12") over it. Returns the overlay root.
static func lock_overlay(card: Control, reason: String) -> Control:
	var wrap := Control.new()
	wrap.set_anchors_preset(Control.PRESET_FULL_RECT)
	wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var dim := ColorRect.new()
	dim.color = UiTheme.LOCK_DIM
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrap.add_child(dim)
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_CENTER)
	col.grow_horizontal = Control.GROW_DIRECTION_BOTH
	col.grow_vertical = Control.GROW_DIRECTION_BOTH
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tr := TextureRect.new()
	tr.texture = UiTheme.icon("lock")
	tr.custom_minimum_size = Vector2(48, 48)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(tr)
	var l := label(reason, 28, &"Bold", UiTheme.WARN_TEXT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(120, 0)
	col.add_child(l)
	# a solid ink badge so the reason stays readable over the card text beneath
	var badge := PanelContainer.new()
	badge.theme_type_variation = &"InkPanel"
	badge.set_anchors_preset(Control.PRESET_CENTER)
	badge.grow_horizontal = Control.GROW_DIRECTION_BOTH
	badge.grow_vertical = Control.GROW_DIRECTION_BOTH
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.set_anchors_preset(Control.PRESET_TOP_LEFT)
	col.grow_horizontal = Control.GROW_DIRECTION_END
	col.grow_vertical = Control.GROW_DIRECTION_END
	badge.add_child(col)
	wrap.add_child(badge)
	card.add_child(wrap)
	return wrap


## Standard screen shell. Adds the backdrop and a safe-area margin to `layer`, builds the header (back button, title, optional
## right-side widgets) and returns the VBoxContainer for the screen body. Margins are 48 px at the sides.
## on_back = an invalid Callable for no back button.
static func shell(layer: CanvasLayer, title: String, on_back: Callable, right: Array = [], backdrop: Variant = null) -> VBoxContainer:
	var bg := ColorRect.new()
	bg.color = backdrop if backdrop is Color else UiTheme.BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(bg)
	var inset := SafeArea.insets(layer.get_viewport())
	var margin := MarginContainer.new()
	margin.name = "Shell"
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 48 + int(inset.x))
	margin.add_theme_constant_override("margin_right", 48 + int(inset.z))
	margin.add_theme_constant_override("margin_top", 40 + int(inset.y))
	margin.add_theme_constant_override("margin_bottom", 40 + int(inset.w))
	layer.add_child(margin)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 28)
	margin.add_child(body)
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 24)
	body.add_child(hdr)
	if on_back.is_valid():
		var bk := icon_btn("back")
		bk.name = "BackButton"
		bk.pressed.connect(on_back)
		hdr.add_child(bk)
	var t := label(title, 48, &"Heading")
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(t)
	for w in right:
		hdr.add_child(w)
	margin.theme = UiTheme.get_theme()
	return body


## Landscape screens: the list on the left, a column of `side_w` beside it. Returns [list column, side column].
static func columns(body: VBoxContainer, side_w: float, gap: int = 32) -> Array[VBoxContainer]:
	var split := HBoxContainer.new()
	split.name = "Columns"
	split.add_theme_constant_override("separation", gap)
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(split)
	var out: Array[VBoxContainer] = []
	for i in 2:
		var col := VBoxContainer.new()
		col.name = "Side" if i == 1 else "Main"
		col.add_theme_constant_override("separation", 20)
		if i == 0:
			col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		else:
			col.custom_minimum_size = Vector2(side_w, 0)
		split.add_child(col)
		out.append(col)
	return out


## Makes a ScrollContainer a touch list: a drag that starts on anything in it scrolls it after 16 px and presses
## nothing, a tap still works. Every control inside that would keep the drag (mouse_filter STOP) passes it on, also the
## ones added when the list is rebuilt. Sliders, scroll bars and KEEPS_DRAG controls keep their own drag.
static func prepare_scroll(sc: ScrollContainer) -> ScrollContainer:
	sc.scroll_deadzone = DEADZONE
	sc.gui_input.connect(_cancel_press_on_drag.bind(sc))
	_watch(sc)
	for ch in sc.get_children():
		_pass_drags(ch)
	return sc


static func _pass_drags(node: Node) -> void:
	if node is Slider or node is ScrollBar or node.has_meta(KEEPS_DRAG) or node.has_meta(&"passes_drags"):
		return
	node.set_meta(&"passes_drags", true)
	if node is Control:
		_soften(node)
		node.ready.connect(_soften.bind(node), CONNECT_ONE_SHOT)   # its own _ready() may set STOP
	_watch(node)
	for ch in node.get_children():
		_pass_drags(ch)


## Softens whatever is added under `node` from now on (a ScrollContainer in a list is watched only once).
static func _watch(node: Node) -> void:
	if not node.child_entered_tree.is_connected(_pass_drags):
		node.child_entered_tree.connect(_pass_drags)


static func _soften(c: Control) -> void:
	if c.mouse_filter == Control.MOUSE_FILTER_STOP:
		c.mouse_filter = Control.MOUSE_FILTER_PASS


## ScrollContainer only cancels a press for a drag along its own axis. A drag across it must not press either.
static func _cancel_press_on_drag(event: InputEvent, sc: ScrollContainer) -> void:
	if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		if (event as InputEventMouseButton).pressed:
			sc.set_meta(&"press_at", (event as InputEventMouseButton).global_position)
		else:
			sc.remove_meta(&"press_at")
	elif event is InputEventMouseMotion and sc.has_meta(&"press_at"):
		if (event as InputEventMouseMotion).global_position.distance_to(sc.get_meta(&"press_at")) > DEADZONE:
			sc.remove_meta(&"press_at")
			sc.propagate_notification(Control.NOTIFICATION_SCROLL_BEGIN)


## A road sign panel. kind: green | blue | brown | grey | white.
static func sign_panel(kind: String = "green") -> PanelContainer:
	var pc := PanelContainer.new()
	pc.theme_type_variation = StringName("Sign%sPanel" % _sign_name(kind))
	return pc


## A road sign that is a button. here = the white "you are here" sign.
static func sign_button(text: String, kind: String = "green", icon_name: String = "", height: int = UiTheme.GANTRY_H) -> Button:
	var b := button(text, "secondary", height, 36, icon_name)
	b.theme_type_variation = StringName("Sign" + _sign_name(kind))
	return b


static func _sign_name(kind: String) -> String:
	return "Here" if kind == "white" else kind.capitalize()


## The overhead sign gantry: the menu bar. tabs: [[id, label, icon, sign kind, badge count], ...]; `on` is where the
## player is (white). cb(id) on a tap. Extra widgets (wallet, settings) go to its right.
static func gantry(tabs: Array, on: String, cb: Callable, right: Array = []) -> Gantry:
	return Gantry.new(tabs, on, cb, right)


## The plate the race HUD and lists over a picture sit on.
static func plate() -> PanelContainer:
	var pc := PanelContainer.new()
	pc.theme_type_variation = &"PlatePanel"
	return pc


## A white note (toasts, the preview banner).
static func white_panel() -> PanelContainer:
	var pc := PanelContainer.new()
	pc.theme_type_variation = &"WhitePanel"
	return pc


## The empty, locked, offline or error state: a card with an icon and a tag, a title, a line, and at most one button.
static func state_card(icon_name: String, tag_text: String, title: String, sub: String = "", action: String = "", cb: Callable = Callable()) -> PanelContainer:
	var pc := panel()
	pc.name = "State"
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 14)
	pc.add_child(col)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 18)
	col.add_child(top)
	top.add_child(icon_rect(icon_name, UiTheme.WHITE, 84))
	var bad := tag_text == "Error"
	var t := chip(tag_text, UiTheme.WHITE if bad else UiTheme.INK, UiTheme.red() if bad else UiTheme.WHITE, 30)
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(t)
	for part: Array in [[title, 42, &"Heading"], [sub, 34, &"Muted"]]:
		if part[0] != "":
			var l := label(part[0], part[1], part[2])
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			col.add_child(l)
	if action != "":
		var b := button(action)
		b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		if cb.is_valid():
			b.pressed.connect(cb)
		col.add_child(b)
	return pc


## The wallet pills (Drift Dollars, Gold) for a header.
static func wallet_pills() -> Array:
	var p := GameState.profile
	return [pill(_num(p.wallet.dd), "dd"), pill(str(p.wallet.gold), "au")]


static func _num(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + out


## A tinted icon that takes no touches.
## A maker's logo from the decal atlas, its own colours.
static func maker_badge(id: String, px: int) -> TextureRect:
	var t := TextureRect.new()
	t.texture = Makers.logo(id)
	t.custom_minimum_size = Vector2(px, px)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


## The maker's badge and name in small text over the car's name in large text.
static func car_name(c: CarStats, size: int = 48, variation: StringName = &"Heading") -> HBoxContainer:
	var row := HBoxContainer.new()
	row.name = "CarName"
	row.add_theme_constant_override("separation", 16)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(maker_badge(c.maker, mini(size + 32, 112)))
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 0)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(col)
	col.add_child(label(Makers.name_of(c.maker), 28, &"Muted"))
	col.add_child(label(c.display_name, size, variation))
	return row


static func icon_rect(icon_name: String, tint: Color, px: int) -> TextureRect:
	var ic := TextureRect.new()
	ic.texture = UiTheme.icon(icon_name)
	ic.modulate = tint
	ic.custom_minimum_size = Vector2(px, px)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return ic


## The grip line of a loose road, with the button that fits the car's Off-road set. null on other roads.
static func loose_row(car_id: int, road: String, after: Callable) -> Control:
	var p := GameState.profile
	var text := Tyres.loose_line(p, car_id, road)
	if text == "":
		return null
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	var l := label(text, 28, &"Bold", UiTheme.CYAN_TEXT)
	l.name = "LooseLine"
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(l)
	var spare := Tyres.offroad_spare(p, car_id)
	if spare >= 0:
		var b := button("Fit Off-road tyres", "secondary", UiTheme.BTN_SECONDARY, 28)
		b.name = "FitOffroad"
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		b.pressed.connect(func() -> void:
			GameState.swap_tyres(car_id, spare)
			after.call())
		row.add_child(b)
	return row
