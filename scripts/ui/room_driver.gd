class_name RoomDriver
extends HubRoom
## UI-16: the Driver room: level and next rewards, the tier ladder, the Kings, totals from the save and Settings. UI-10: a
## second tab holds the trophies.

const SIDE_W := 900.0
const RING := 250
const STAT_H := 236

static var tab := 0        # 0 overview, 1 trophies; kept for the session


func setup(owner_hub: HubScreen) -> void:
	super.setup(owner_hub)
	var p := GameState.profile
	if tab == 0:   # the driver stands beside the list
		side_panel(SIDE_W).add_child(_person_card(p))
	var col := scroll_column(SIDE_W if tab == 0 else 0.0)
	col.add_child(title_row("Driver", "Day %d login" % p.login_streak if p.login_streak > 0 else ""))
	col.add_child(UiWidgets.segmented(["Overview", "Trophies %d / %d" % [p.trophies.size(), (Trophies.config().trophies as Array).size()]], tab, func(i: int) -> void:
		tab = i
		hub.show_room("driver")))
	if tab == 1:
		col.add_child(TrophyCabinet.new())
		restore_scroll()
		return
	col.add_child(_level_card(p))
	col.add_child(_ladder_card(p))
	col.add_child(_kings_card(p))
	col.add_child(_stats(p))
	var settings := soft(UiWidgets.button("Settings", "secondary", UiTheme.BTN_SECONDARY, 32, "gear"))
	settings.name = "SettingsButton"
	settings.pressed.connect(func() -> void: hub.open.emit("settings", {}))
	col.add_child(settings)
	restore_scroll()


func _card(title: String) -> Array:
	var card := PanelContainer.new()
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 16)
	card.add_child(col)
	if title != "":
		col.add_child(UiWidgets.label(title, 48, &"Heading"))
	return [card, col]


func _level_card(p: Profile) -> Control:
	var made := _card("")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 32)
	(made[1] as VBoxContainer).add_child(row)
	var rank := UiWidgets.label("Driver Rank %d, %s" % [Trophies.rank(p), Trophies.rank_info(Trophies.rank(p)).name], 32, &"Bold", UiTheme.GOLD)
	rank.name = "DriverRank"
	(made[1] as VBoxContainer).add_child(rank)
	var cap := p.level >= Economy.level_cap(Config.economy)
	var need := Economy.xp_to_next(p.level, Config.economy)
	var ring := LevelRing.new()
	ring.custom_minimum_size = Vector2(RING, RING)
	ring.arc_color = UiTheme.ORANGE
	ring.font_px = 96
	ring.level = p.level
	ring.fraction = 1.0 if cap else float(p.xp) / maxf(need, 1.0)
	row.add_child(ring)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 16)
	row.add_child(col)
	var left := UiWidgets.label("Max level" if cap else "%s XP to level %d" % [UiWidgets._num(maxi(need - p.xp, 0)), p.level + 1], 48, &"Heading")
	left.name = "XpLeft"
	left.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(left)
	if not cap:
		var rw := Economy.level_reward(p.level + 1, Config.economy)
		var flow := HFlowContainer.new()
		flow.name = "Rewards"
		flow.add_theme_constant_override("h_separation", 12)
		flow.add_theme_constant_override("v_separation", 12)
		col.add_child(flow)
		if rw.dd > 0:
			flow.add_child(UiWidgets.pill(UiWidgets._num(rw.dd), "dd"))
		if rw.gold > 0:
			flow.add_child(UiWidgets.pill(str(rw.gold), "au"))
		if rw.tickets > 0:
			flow.add_child(UiWidgets.pill("%d ticket%s" % [rw.tickets, "" if rw.tickets == 1 else "s"], ""))
		if rw.packages > 0:
			flow.add_child(UiWidgets.pill("%d parts package%s" % [rw.packages, "" if rw.packages == 1 else "s"], ""))
	return made[0]


## UI-24: the player's driver, as one still picture, and the button to change them.
func _person_card(p: Profile) -> Control:
	var card := PanelContainer.new()
	card.name = "Person"
	card.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 32)
	card.add_child(row)
	var pic := DriverStage.new()
	pic.still = true
	pic.custom_minimum_size = Vector2(300, 420)
	row.add_child(pic)
	pic.show_look(DriverLook.checked(p.driver_look))
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 24)
	row.add_child(col)
	col.add_child(UiWidgets.label("Your driver", 48, &"Heading"))
	var note := UiWidgets.label("Stands beside your car in the garage.", 32, &"Muted")
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(note)
	var b := soft(UiWidgets.button("Customize", "primary", UiTheme.BTN_SECONDARY, 48))
	b.name = "CustomizeDriver"
	b.pressed.connect(func() -> void: hub.open.emit("driver", {}))
	col.add_child(b)
	return card


## One column per tier: its badge and "Open" or the unlock level. The highest open tier is filled.
func _ladder_card(p: Profile) -> Control:
	var made := _card("Tier ladder")
	var row := HBoxContainer.new()
	row.name = "Ladder"
	row.add_theme_constant_override("separation", 12)
	(made[1] as VBoxContainer).add_child(row)
	var best := Campaign.highest_open_tier(p, Config.tiers)
	for t: String in Config.tiers.get("order", ["F"]):
		var here := t == best
		var pc := PanelContainer.new()
		pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var sb := StyleBoxFlat.new()
		sb.bg_color = UiTheme.ORANGE if here else UiTheme.INK
		sb.set_corner_radius_all(UiTheme.RADIUS)
		sb.set_content_margin_all(12)
		pc.add_theme_stylebox_override("panel", sb)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 8)
		pc.add_child(v)
		var badge := UiWidgets.tier_badge(t, 64)
		badge.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(badge)
		var open := Campaign.tier_open(p, t, Config.tiers)
		var l := UiWidgets.label("Open" if open else "Lv %d" % Config.tier_unlock_level(t), 28, &"Bold", UiTheme.INK if here else UiTheme.TEXT)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)
		row.add_child(pc)
	return made[0]


func _kings_card(p: Profile) -> Control:
	var made := _card("")
	var col: VBoxContainer = made[1]
	var head := HBoxContainer.new()
	col.add_child(head)
	var title := UiWidgets.label("Kings beaten", 48, &"Heading")
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var kings := HubInfo.kings(Config.quests)
	var count := UiWidgets.label("%d / %d" % [HubInfo.kings_beaten(p, Config.quests), kings.size()], 48, &"Heading")
	count.name = "Kings"
	head.add_child(count)
	var row := HBoxContainer.new()
	col.add_child(row)
	for q: Dictionary in kings:
		var v := VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var ic := TextureRect.new()
		ic.texture = UiTheme.icon("crown")
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.custom_minimum_size = Vector2(0, 96)
		ic.modulate = UiTheme.GOLD if Quests.clears(p, q.id) > 0 else UiTheme.LOCKED_CAR
		v.add_child(ic)
		var l := UiWidgets.label(str(q.tier), 28, &"Muted")
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)
		row.add_child(v)
	return made[0]


func _stats(p: Profile) -> Control:
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 24)
	grid.add_theme_constant_override("v_separation", 24)
	var maps := {}
	for id: String in MapPack.MAP_IDS:
		if MapPack.exists(id):
			maps[id] = MapPack.definition(id)
	var routes := HubInfo.routes_won(p, maps)
	var quests := HubInfo.quests_cleared(p, Config.quests)
	grid.add_child(_stat("Cars", "%d / %d" % [HubInfo.owned_count(Config.roster, p), Config.roster.size()], "Cars owned", "garage_tab", UiTheme.ROOM_GARAGE[0]))
	grid.add_child(_stat("Routes", "%d / %d" % [routes.x, routes.y], "Routes won", "race_tab", UiTheme.ROOM_EVENTS[0]))
	grid.add_child(_stat("Quests", "%d / %d" % [quests.x, quests.y], "Quests cleared", "events_tab", UiTheme.ROOM_SHOP[0]))
	grid.add_child(_stat("Parts", "%d / %d" % [HubInfo.parts_fitted(p), Config.parts.slots.size()], "Parts fitted", "engine", UiTheme.CARD_AMBER))
	return grid


func _stat(id: String, value: String, what: String, icon_name: String, fill: Color) -> Control:
	var pc := PanelContainer.new()
	pc.name = "Stat_%s" % id
	pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pc.custom_minimum_size = Vector2(0, STAT_H)
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.set_corner_radius_all(UiTheme.RADIUS_CARD)
	sb.set_content_margin_all(24)
	pc.add_theme_stylebox_override("panel", sb)
	var ic := TextureRect.new()
	ic.texture = UiTheme.icon(icon_name)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.custom_minimum_size = Vector2(110, 110)
	ic.size_flags_horizontal = Control.SIZE_SHRINK_END
	ic.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	ic.self_modulate = UiTheme.TEXT
	ic.modulate.a = 0.35
	pc.add_child(ic)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_END
	v.add_theme_constant_override("separation", 0)
	v.add_child(UiWidgets.label(value, 48, &"Heading"))
	v.add_child(UiWidgets.label(what, 32, &"Bold"))
	pc.add_child(v)
	return pc
