class_name ModeMenu
extends CanvasLayer
## Main menu (UI mockup, screen 1): level ring and wallet pills with the settings gear, the DRIFTLINE logo, the active car on
## a turntable, the daily line, a big RACE button and Garage / Shop / Quests / Tutorial tiles. One highlighted button at a time
## guides a new player (FTUE, SYS-04). Signals: events (RACE), garage, shop, quests, settings, tutorial.

signal events
signal garage
signal shop
signal quests
signal settings
signal tutorial

var _buttons := {}
var _turntable: CarTurntable


func _ready() -> void:
	layer = 20
	var bg := ColorRect.new()
	bg.color = UiTheme.BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var inset := SafeArea.insets(get_viewport())
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 48 + int(inset.x))
	margin.add_theme_constant_override("margin_right", 48 + int(inset.z))
	margin.add_theme_constant_override("margin_top", 40 + int(inset.y))
	margin.add_theme_constant_override("margin_bottom", 40 + int(inset.w))
	add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 24)
	margin.add_child(box)

	var p := GameState.profile
	var car := GameState.active_car()
	var need := Economy.xp_to_next(p.level, Config.economy)

	# header: XP ring, level text, wallet, settings gear
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 20)
	box.add_child(top)
	var ring := LevelRing.new()
	ring.level = p.level
	ring.fraction = float(p.xp) / maxf(float(need), 1.0)
	top.add_child(ring)
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 0)
	lv.alignment = BoxContainer.ALIGNMENT_CENTER
	lv.add_child(UiWidgets.label("LEVEL", 22, &"Muted"))
	lv.add_child(UiWidgets.label("%s / %s XP" % [UiWidgets._num(p.xp), UiWidgets._num(need)], 32, &"Bold"))
	top.add_child(lv)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(sp)
	for w in UiWidgets.wallet_pills():
		w.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		top.add_child(w)
	var gear := UiWidgets.icon_btn("gear")
	gear.pressed.connect(func() -> void: settings.emit())
	top.add_child(gear)
	_buttons["settings"] = gear

	# logo
	var logo := VBoxContainer.new()
	logo.add_theme_constant_override("separation", 0)
	box.add_child(logo)
	var lrow := HBoxContainer.new()
	lrow.alignment = BoxContainer.ALIGNMENT_CENTER
	lrow.add_theme_constant_override("separation", 0)
	logo.add_child(lrow)
	lrow.add_child(UiWidgets.label("DRIFT", 96, &"Hero"))
	lrow.add_child(UiWidgets.label("LINE", 96, &"Hero", UiTheme.ORANGE))
	var tag := UiWidgets.label("Slide every corner.", 32, &"Muted")
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	logo.add_child(tag)

	# stage: the active car on a turntable, with its name chip
	_turntable = CarTurntable.new()
	_turntable.custom_minimum_size = Vector2(0, 470)
	_turntable.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(_turntable)
	_turntable.set_car(p.active_car)
	var name_row := HBoxContainer.new()
	name_row.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(name_row)
	var name_chip := UiWidgets.chip("%s  ·  PR %d" % [car.display_name, GameState.effective_car(p.active_car).total_rating()], UiTheme.TEXT, UiTheme.INK, 32)
	var inner := name_chip.get_child(0) as HBoxContainer
	inner.add_child(UiWidgets.tier_badge(car.tier, 40))
	inner.move_child(inner.get_child(inner.get_child_count() - 1), 0)
	name_row.add_child(name_chip)

	# daily line (and the FTUE hint when there is one)
	var hint := UiWidgets.label("", 22, &"Muted")
	hint.name = "Hint"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if GameState.daily_msg != "":
		var d := UiWidgets.panel(UiTheme.GOLD)
		var drow := HBoxContainer.new()
		drow.add_theme_constant_override("separation", 20)
		d.add_child(drow)
		var star := TextureRect.new()
		star.texture = UiTheme.icon("star")
		star.custom_minimum_size = Vector2(48, 48)
		star.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		star.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		star.modulate = UiTheme.GOLD
		star.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		drow.add_child(star)
		var dl := UiWidgets.label(GameState.daily_msg, 32, &"Bold")
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		dl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		drow.add_child(dl)
		box.add_child(d)
	box.add_child(hint)

	# RACE
	var race := UiWidgets.button("RACE", "primary", 200, 96)
	race.pressed.connect(func() -> void: events.emit())
	box.add_child(race)
	_buttons["events"] = race
	var sub := UiWidgets.label("Events · Circuit · Sprint · Pursuit", 22)
	sub.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	sub.grow_horizontal = Control.GROW_DIRECTION_BOTH
	sub.offset_top = -52
	sub.offset_bottom = -20
	sub.add_theme_color_override("font_color", UiTheme.INK)
	race.add_child(sub)

	# tiles
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 28)
	grid.add_theme_constant_override("v_separation", 36)
	box.add_child(grid)
	_tile(grid, "garage", "Garage", "car", UiTheme.CYAN_TEXT, 0, func() -> void: garage.emit())
	_tile(grid, "shop", "Shop", "cart", UiTheme.GOLD, 0, func() -> void: shop.emit())
	_tile(grid, "quests", "Quests", "flag", UiTheme.GREEN_TEXT, _open_quests(), func() -> void: quests.emit())
	_tile(grid, "tutorial", "Tutorial", "bolt", UiTheme.tier_color("B"), 0, func() -> void: tutorial.emit())

	# FTUE: highlight exactly one button (never repeats once the steps are done).
	var step := Ftue.next_step(p, Config.parts, Config.roster, Config.economy)
	if step == "tutorial" and not Config.modes.has("tutorial"):
		step = "done"   # tutorial race not available yet
	var target := Ftue.menu_target(step)
	if target != "":
		var b: Button = _buttons[target]
		UiTheme.pulse(b, b.theme_type_variation == &"PrimaryButton" or target == "events" or target == "settings")
		hint.text = Ftue.hint_text(step)
	margin.theme = UiTheme.get_theme()
	UiTheme.finalize(margin)


## Quests the player can start right now (shown as the badge number on the Quests tile).
func _open_quests() -> int:
	var n := 0
	for q: Dictionary in Config.quests.get("quests", []):
		if Quests.availability(GameState.profile, q, Config.quests).ok and Quests.vehicle_ok(GameState.profile, q).ok:
			n += 1
	return n


## A tile button: icon top-left, Lilita label bottom-left, optional red count badge. 220 px tall.
func _tile(parent: Control, key: String, text: String, icon_name: String, tint: Color, badge: int, cb: Callable) -> void:
	var b := Button.new()
	b.theme_type_variation = &"TileButton"
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 220)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(cb)
	b.name = text
	b.tooltip_text = text
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.offset_left = 28
	col.offset_right = -28
	col.offset_top = 24
	col.offset_bottom = -20
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(col)
	var ic := TextureRect.new()
	ic.texture = UiTheme.icon(icon_name)
	ic.custom_minimum_size = Vector2(80, 80)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.modulate = tint
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(ic)
	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(sp)
	col.add_child(UiWidgets.label(text, 48, &"Heading"))
	if badge > 0:
		var bd := UiWidgets.label(str(badge), 32, &"Bold", UiTheme.TEXT)
		bd.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		bd.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		bd.custom_minimum_size = Vector2(64, 64)
		var sb := StyleBoxFlat.new()
		sb.bg_color = UiTheme.WARN_DEEP
		sb.border_color = UiTheme.INK
		sb.set_border_width_all(4)
		sb.set_corner_radius_all(32)
		var pc := PanelContainer.new()
		pc.add_theme_stylebox_override("panel", sb)
		pc.custom_minimum_size = Vector2(64, 64)
		pc.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		pc.offset_left = -56
		pc.offset_top = -12
		pc.offset_right = 8
		pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pc.add_child(bd)
		b.add_child(pc)
	parent.add_child(b)
	_buttons[key] = b
