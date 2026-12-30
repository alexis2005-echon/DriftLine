class_name RoomDriver
extends HubRoom
## UI-16: the Driver room, three columns: the driver and Change look; the level, the rank and the way to the trophies; the
## tier ladder and four totals from the save. Settings is the gear in the menu bar.

const PERSON_W := 520.0
const STAT_H := 200


func setup(owner_hub: HubScreen) -> void:
	super.setup(owner_hub)
	var p := GameState.profile
	var col := scroll_column()
	col.get_parent().size_flags_vertical = Control.SIZE_EXPAND_FILL
	var split := HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 24)
	col.add_child(split)
	split.add_child(_person_card(p))
	var middle := _column(split)
	middle.add_child(_level_sign(p))
	middle.add_child(_rank_card(p))
	var nav := HBoxContainer.new()
	nav.size_flags_vertical = Control.SIZE_EXPAND_FILL
	nav.add_theme_constant_override("separation", 20)
	nav.add_child(_trophies_button(p))
	nav.add_child(_album_button())
	middle.add_child(nav)
	var right := _column(split)
	right.add_child(_ladder_card(p))
	right.add_child(_stats(p))
	restore_scroll()


func _column(split: HBoxContainer) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 20)
	split.add_child(v)
	return v


func _box(parent: Control, separation: int = 12) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", separation)
	parent.add_child(v)
	return v


func _line(text: String, size: int, variation: StringName = &"", color: Variant = null) -> Label:
	var l := UiWidgets.label(text, size, variation, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


## UI-24: the player's driver, as one still picture, and the button to change them.
func _person_card(p: Profile) -> Control:
	var card := UiWidgets.panel()
	card.name = "Person"
	card.custom_minimum_size.x = PERSON_W
	var v := _box(card)
	var pic := DriverStage.new()
	pic.still = true
	pic.focus("", true, 1.1)   # a little further off, so the whole stand is in the picture
	pic.custom_minimum_size = Vector2(0, 360)
	pic.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(pic)
	pic.show_look(DriverLook.checked(p.driver_look))
	v.add_child(_line(p.player_name if p.player_name != "" else "You", 56, &"Heading"))
	if p.login_streak > 0:
		var day := _line("Day %d login" % p.login_streak, 30, &"Muted")
		day.name = "Login"
		v.add_child(day)
	var b := soft(UiWidgets.button("Change look", "secondary", UiTheme.BTN_SECONDARY, 40, "user"))
	b.name = "CustomizeDriver"
	b.pressed.connect(func() -> void: hub.open.emit("driver", {}))
	v.add_child(b)
	return card


## The level, its XP and what the next one pays or opens.
func _level_sign(p: Profile) -> Control:
	var sign := UiWidgets.sign_panel("grey")
	sign.name = "Level"
	var v := _box(sign)
	var cap := p.level >= Economy.level_cap(Config.economy)
	var need := Economy.xp_to_next(p.level, Config.economy)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 24)
	v.add_child(top)
	var number := UiWidgets.label(str(p.level), 96, &"Heading")
	number.name = "Number"
	top.add_child(number)
	var words := _box(top, 0)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_child(_line("Driver level", 36, &"Bold"))
	var left := _line("Max level" if cap else "%s of %s XP" % [UiWidgets._num(p.xp), UiWidgets._num(need)], 30)
	left.name = "XpLeft"
	words.add_child(left)
	v.add_child(UiWidgets.bar(1.0 if cap else float(p.xp) / maxf(need, 1.0), UiTheme.YELLOW, 24))
	if cap:
		return sign
	for t: String in Config.tiers.get("order", ["F"]):
		if Config.tier_unlock_level(t) == p.level + 1:
			v.add_child(_line("Level %d opens tier %s" % [p.level + 1, t], 30, &"Bold"))
	var rw := Economy.level_reward(p.level + 1, Config.economy)
	var flow := HFlowContainer.new()
	flow.name = "Rewards"
	flow.add_theme_constant_override("h_separation", 12)
	flow.add_theme_constant_override("v_separation", 12)
	v.add_child(flow)
	flow.add_child(UiWidgets.label("Level %d pays" % (p.level + 1), 30))
	if rw.dd > 0:
		flow.add_child(UiWidgets.pill(UiWidgets._num(rw.dd), "dd"))
	if rw.gold > 0:
		flow.add_child(UiWidgets.pill(str(rw.gold), "au"))
	if rw.tickets > 0:
		flow.add_child(UiWidgets.pill("%d ticket%s" % [rw.tickets, "" if rw.tickets == 1 else "s"], ""))
	if rw.packages > 0:
		flow.add_child(UiWidgets.pill("%d parts package%s" % [rw.packages, "" if rw.packages == 1 else "s"], ""))
	return sign


func _rank_card(p: Profile) -> Control:
	var card := UiWidgets.panel()
	card.name = "Rank"
	var v := _box(card)
	var n := Trophies.rank(p)
	var pts := Trophies.points(p)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 20)
	v.add_child(head)
	head.add_child(UiWidgets.icon_rect("star", UiTheme.WHITE, 56))
	var words := _box(head, 0)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var rank := _line("Rank %d, %s" % [n, Trophies.rank_info(n).name], 42, &"Heading", UiTheme.YELLOW if n == 10 else null)
	rank.name = "DriverRank"
	words.add_child(rank)
	if n >= (Trophies.config().ranks as Array).size():
		words.add_child(_line("%d trophy points, the top rank" % pts, 30, &"Muted"))
		return card
	var next := Trophies.rank_info(n + 1)
	var from := float(Trophies.rank_info(n).points)
	words.add_child(_line("%d of %d trophy points" % [pts, int(next.points)], 30, &"Muted"))
	v.add_child(UiWidgets.bar((pts - from) / (float(next.points) - from), UiTheme.YELLOW, 24))
	v.add_child(_line("Next: %s, pays %s" % [next.name, TrophyCabinet.reward_text(next)], 30, &"Muted"))
	return card


func _trophies_button(p: Profile) -> Control:
	var b := soft(UiWidgets.button("", "secondary", 150, 36))
	b.name = "Trophies"
	b.tooltip_text = "Trophies"
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var row := HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 24
	row.offset_right = -20
	row.add_theme_constant_override("separation", 18)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(row)
	var cup := UiWidgets.icon_rect("trophy", UiTheme.WHITE, 64)
	cup.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(cup)
	var words := _box(row, 0)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_child(UiWidgets.label("Trophies", 38, &"Heading"))
	var count := UiWidgets.label("%d of %d" % [p.trophies.size(), (Trophies.config().trophies as Array).size()], 28, &"Muted")
	count.name = "Count"
	words.add_child(count)
	var go := UiWidgets.icon_rect("next", UiTheme.WHITE, 48)
	go.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(go)
	b.pressed.connect(func() -> void: hub.open.emit("trophies", {}))
	return b


func _album_button() -> Control:
	var b := soft(UiWidgets.button("", "secondary", 150, 36))
	b.name = "Album"
	b.tooltip_text = "Album"
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var row := HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 24
	row.offset_right = -20
	row.add_theme_constant_override("separation", 18)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(row)
	var cam := UiWidgets.icon_rect("camera", UiTheme.WHITE, 64)
	cam.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(cam)
	var words := _box(row, 0)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_child(UiWidgets.label("Album", 38, &"Heading"))
	var n := PhotoStore.count()
	var count := UiWidgets.label("%d photo%s" % [n, "" if n == 1 else "s"], 28, &"Muted")
	count.name = "AlbumCount"
	words.add_child(count)
	var go := UiWidgets.icon_rect("next", UiTheme.WHITE, 48)
	go.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(go)
	b.pressed.connect(func() -> void: hub.open.emit("album", {}))
	return b


## One column per tier: its shield and "Open" or the unlock level. A locked tier is faded.
func _ladder_card(p: Profile) -> Control:
	var card := UiWidgets.panel()
	var v := _box(card, 16)
	v.add_child(UiWidgets.label("Tier ladder", 42, &"Heading"))
	var row := HBoxContainer.new()
	row.name = "Ladder"
	row.add_theme_constant_override("separation", 8)
	v.add_child(row)
	for t: String in Config.tiers.get("order", ["F"]):
		var one := _box(row, 8)
		one.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var open := Campaign.tier_open(p, t, Config.tiers)
		var badge := UiWidgets.tier_badge(t, 72)
		badge.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		badge.modulate.a = 1.0 if open else 0.55
		one.add_child(badge)
		var l := UiWidgets.label("Open" if open else "Lv %d" % Config.tier_unlock_level(t), 30, &"Bold")
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		one.add_child(l)
	return card


func _stats(p: Profile) -> Control:
	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 20)
	grid.add_theme_constant_override("v_separation", 20)
	var maps := {}
	for id: String in MapPack.MAP_IDS:
		if MapPack.exists(id):
			maps[id] = MapPack.definition(id)
	var routes := HubInfo.routes_won(p, maps)
	var quests := HubInfo.quests_cleared(p, Config.quests)
	grid.add_child(_stat("Cars", "%d of %d" % [HubInfo.owned_count(Config.roster, p), Config.roster.size()], "Cars"))
	grid.add_child(_stat("Routes", "%d of %d" % [routes.x, routes.y], "Routes won"))
	grid.add_child(_stat("Quests", "%d of %d" % [quests.x, quests.y], "Quests"))
	grid.add_child(_stat("Kings", "%d of %d" % [HubInfo.kings_beaten(p, Config.quests), HubInfo.kings(Config.quests).size()], "Kings beaten"))
	return grid


func _stat(id: String, value: String, what: String) -> Control:
	var pc := UiWidgets.panel()
	pc.name = "Stat_%s" % id
	pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pc.custom_minimum_size = Vector2(0, STAT_H)
	var v := _box(pc, 0)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	var n := UiWidgets.label(value, 56, &"Heading")
	n.name = "Value"
	v.add_child(n)
	v.add_child(_line(what, 30, &"Muted"))
	return pc
