class_name RoomRace
extends HubRoom
## UI-13: the Race room: the hero stage, the daily reward pill, the active car, the next tier and the Race button. The
## stage takes what is left, so the car name, tier card and button never scroll or shrink.

const RACE_H := 260

var race_button: Button


func setup(owner_hub: HubScreen) -> void:
	super.setup(owner_hub)
	var p := GameState.profile

	var hero := Control.new()
	hero.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hero)
	var stage := HubStage.new()
	stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hero.add_child(stage)
	stage.set_car(p.active_car)
	hero.add_child(_shade())

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", HubScreen.PAD)
	margin.add_theme_constant_override("margin_right", HubScreen.PAD)
	margin.add_theme_constant_override("margin_top", int(hub.top_h()) + 8)
	margin.add_theme_constant_override("margin_bottom", int(hub.bottom_h()) + 32)
	add_child(margin)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 32)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(col)

	if GameState.daily_msg != "":
		col.add_child(_daily(GameState.daily_msg))
		GameState.daily_msg = ""   # once per claim
	var space := Control.new()
	space.size_flags_vertical = Control.SIZE_EXPAND_FILL
	space.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(space)
	if hub.guide_step != "done":
		col.add_child(_hint(Ftue.hint_text(hub.guide_step)))
	col.add_child(_car_row(p.active_car))
	col.add_child(_tier_card(p))
	race_button = _race_button(HubInfo.last_event(p.last_event))
	col.add_child(race_button)

	# The hero reaches from the top of the screen to just under the car name.
	var fit := func() -> void:
		var bottom := margin.position.y + col.position.y + space.position.y + space.size.y + 240.0
		hero.position = Vector2.ZERO
		hero.size = Vector2(size.x, minf(bottom, size.y - hub.bottom_h()))
	space.resized.connect(fit)
	resized.connect(fit)
	fit.call_deferred()


## The new-player guide's one line.
func _hint(text: String) -> Control:
	var pc := PanelContainer.new()
	pc.name = "Hint"
	var l := UiWidgets.label(text, 32, &"Bold")
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pc.add_child(l)
	return pc


## Darkens the stage under the top bar and fades it into the background under the car name.
func _shade() -> TextureRect:
	var top := UiTheme.BG
	top.a = 0.55
	var clear := UiTheme.BG
	clear.a = 0.0
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.18, 0.62, 1.0])
	g.colors = PackedColorArray([top, clear, clear, UiTheme.BG])
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill_to = Vector2(0, 1)
	tex.width = 8
	tex.height = 256
	var tr := TextureRect.new()
	tr.texture = tex
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tr


## "Daily reward (day 4): +80 DD +10 Gold" as two pills: "Day 4 login" and what it paid.
func _daily(msg: String) -> Control:
	var row := HBoxContainer.new()
	row.name = "Daily"
	row.add_theme_constant_override("separation", 16)
	var parts := msg.split(": ", false, 1)
	var day := parts[0].get_slice("(day ", 1).trim_suffix(")")
	row.add_child(UiWidgets.chip("Day %s login" % day, UiTheme.GOLD, UiTheme.INK, 32, "star"))
	if parts.size() > 1:
		row.add_child(UiWidgets.pill(parts[1].replace(" +", ", +"), ""))
	return row


func _car_row(car_id: int) -> Control:
	var c := Config.car(car_id)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 12)
	row.add_child(col)
	col.add_child(UiWidgets.label(c.display_name, 48 if c.display_name.length() > 12 else 96, &"Hero"))
	var chips := HFlowContainer.new()
	chips.add_theme_constant_override("h_separation", 12)
	chips.add_theme_constant_override("v_separation", 12)
	col.add_child(chips)
	chips.add_child(UiWidgets.tier_badge(c.tier, 72))
	chips.add_child(UiWidgets.pill("PR %d" % c.performance_rating, ""))
	var turbo: int = GameState.effective_car(car_id).turbo_tier
	var text := "No Turbo - no boost"
	if turbo > 0:
		var tid := str(Config.parts.tiers[clampi(turbo - 1, 0, Config.parts.tiers.size() - 1)])
		text = "Turbo: %s" % str(Config.parts.tier_info[tid].name)
	chips.add_child(UiWidgets.pill(text, ""))
	var change := UiWidgets.button("Change", "secondary", 112, 32)
	change.name = "Change"
	change.custom_minimum_size.x = 150
	change.size_flags_vertical = Control.SIZE_SHRINK_END
	change.pressed.connect(func() -> void: hub.open.emit("car", {}))
	row.add_child(change)
	return row


func _tier_card(p: Profile) -> Control:
	var card := PanelContainer.new()
	card.name = "NextTier"
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 16)
	card.add_child(col)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	col.add_child(row)
	var l := UiWidgets.label(HubInfo.next_tier_text(p.level, Config.tiers), 32, &"Bold")
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(l)
	var next := HubInfo.next_tier(p.level, Config.tiers)
	if not next.is_empty():
		row.add_child(UiWidgets.tier_badge(str(next.tier), 72))
	var cap := p.level >= Economy.level_cap(Config.economy)
	var need := Economy.xp_to_next(p.level, Config.economy)
	col.add_child(UiWidgets.bar(1.0 if cap else float(p.xp) / maxf(need, 1.0), UiTheme.GOLD, 28))
	var tap := Button.new()   # the whole card opens the tier ladder
	tap.name = "Ladder"
	tap.tooltip_text = "Driver"
	tap.focus_mode = Control.FOCUS_NONE
	for st in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		tap.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	tap.pressed.connect(func() -> void: hub.show_room("driver"))
	card.add_child(tap)
	return card


func _race_button(last: Dictionary) -> Button:
	var def := MapPack.definition(str(last.map))
	var routes := EventSelect.routes_of(def)
	var route: Dictionary = routes[0]
	for r in routes:
		if str(r.id) == str(last.route):
			route = r
	var b := UiWidgets.button("", "primary", RACE_H, 48)
	b.name = "Race"
	b.tooltip_text = "Race"
	b.pressed.connect(func() -> void: hub.open.emit("events", last))
	var title := UiWidgets.label("Race", 96, &"Heading", UiTheme.INK)   # direct children of the button, anchored by hand
	title.position = Vector2(40, 32)
	b.add_child(title)
	var sub := UiWidgets.label("%s, %s" % [route.name, def.name], 32, &"Bold", UiTheme.INK)
	sub.name = "Route"
	sub.anchor_right = 1.0
	sub.offset_left = 40
	sub.offset_right = -260
	sub.offset_top = 172
	sub.offset_bottom = 232
	sub.clip_text = true
	sub.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	b.add_child(sub)
	var mini := RouteMini.new()
	mini.points = route.points_px
	mini.closed = bool(route.closed)
	mini.line_color = UiTheme.INK
	mini.anchor_left = 1.0
	mini.anchor_right = 1.0
	mini.anchor_top = 0.5
	mini.anchor_bottom = 0.5
	mini.offset_left = -240
	mini.offset_right = -40
	mini.offset_top = -100
	mini.offset_bottom = 100
	b.add_child(mini)
	return b
