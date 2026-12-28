class_name RoomRace
extends HubRoom
## UI-13, UI-09: the Race room: the hero stage on the left with the daily reward pill over it and the active car's name
## under it; beside it the next tier, CONTINUE STORY and Quick race.

const RACE_H := 176
const STORY_H := 220
const SIDE_W := 1040

var race_button: Button
var story_button: Button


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
	margin.anchor_left = 1.0
	margin.anchor_right = 1.0
	margin.anchor_bottom = 1.0
	margin.offset_left = -SIDE_W
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", HubScreen.PAD)
	margin.add_theme_constant_override("margin_right", HubScreen.PAD)
	margin.add_theme_constant_override("margin_top", int(hub.top_h()) + 8)
	margin.add_theme_constant_override("margin_bottom", int(hub.bottom_h()) + 16)
	add_child(margin)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 16)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(col)

	# over the stage: the daily pill at the top, the car's name at the bottom
	var over := MarginContainer.new()
	over.anchor_right = 1.0
	over.anchor_bottom = 1.0
	over.offset_right = -SIDE_W
	over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	over.add_theme_constant_override("margin_left", HubScreen.PAD)
	over.add_theme_constant_override("margin_right", HubScreen.PAD)
	over.add_theme_constant_override("margin_top", int(hub.top_h()) + 8)
	over.add_theme_constant_override("margin_bottom", int(hub.bottom_h()) + 16)
	add_child(over)
	var on_stage := VBoxContainer.new()
	on_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	over.add_child(on_stage)
	if GameState.daily_msg != "":
		_daily(GameState.daily_msg)
		GameState.daily_msg = ""   # once per claim
	if hub.guide_step != "done":
		on_stage.add_child(_hint(Ftue.hint_text(hub.guide_step)))
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	on_stage.add_child(gap)
	on_stage.add_child(_car_row(p.active_car))
	var space := Control.new()
	space.size_flags_vertical = Control.SIZE_EXPAND_FILL
	space.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(space)
	col.add_child(_tier_card(p))
	story_button = _story_button(p)
	col.add_child(story_button)
	race_button = _race_button(HubInfo.last_event(p.last_event))
	col.add_child(race_button)

	# The hero is everything left of the column, down to the dock.
	var fit := func() -> void:
		hero.position = Vector2.ZERO
		hero.size = Vector2(maxf(size.x - SIDE_W, 0.0), size.y - hub.bottom_h())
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


## "Daily reward (day 4): +80 DD +10 Gold" as a reward window: what it paid, and the day.
func _daily(msg: String) -> void:
	var parts := msg.split(": ", false, 1)
	var day := parts[0].get_slice("(day ", 1).trim_suffix(")")
	GameDialog.reward("Daily reward", [[parts[1].replace(" +", ", +") if parts.size() > 1 else "", "Day %s login" % day]])


func _car_row(car_id: int) -> Control:
	var c := Config.car(car_id)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 12)
	row.add_child(col)
	col.add_child(UiWidgets.car_name(c, 48 if c.display_name.length() > 12 else 96, &"Hero"))
	var chips := HFlowContainer.new()
	chips.add_theme_constant_override("h_separation", 12)
	chips.add_theme_constant_override("v_separation", 12)
	col.add_child(chips)
	chips.add_child(UiWidgets.tier_badge(c.tier, 72))
	chips.add_child(UiWidgets.pill("PR %d" % GameState.effective_car(car_id).total_rating(), ""))
	var tank: int = GameState.effective_car(car_id).nitrous_tier
	var text := "No Nitrous - no nitro"
	if tank > 0:
		text = "Nitrous: %d shots" % int(Config.physics.nitrous.shots[tank])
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
	var l := UiWidgets.label(HubInfo.next_tier_line(p, Config.tiers), 32, &"Bold")
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(l)
	var next := HubInfo.next_tier(p.level, Config.tiers, p.licences)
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


## The story's next event, or the map once everything is beaten.
func _story_button(p: Profile) -> Button:
	var id := Campaign.next_event(p)
	var b := UiWidgets.button("", "primary", STORY_H, 48)
	b.name = "Story"
	b.tooltip_text = "Continue the story"
	b.pressed.connect(func() -> void: hub.open.emit("story", {"event": id}))
	var title := UiWidgets.label("Continue story" if not p.campaign.stars.is_empty() else "Start the story", 48, &"Heading", UiTheme.INK)
	title.position = Vector2(40, 34)
	title.add_theme_font_size_override("font_size", UiTheme.fs(96) * 3 / 4)
	b.add_child(title)
	var sub := UiWidgets.label("%s %s" % [id, Campaign.event(id).title] if id != "" else "The Kings want a rematch", 32, &"Bold", UiTheme.INK)
	sub.name = "NextEvent"
	sub.anchor_right = 1.0
	sub.offset_left = 40
	sub.offset_right = -40
	sub.offset_top = 132
	sub.offset_bottom = 184
	sub.clip_text = true
	sub.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	b.add_child(sub)
	var stars := UiWidgets.label("%d / 144" % Campaign.total_stars(p), 48, &"Heading", UiTheme.INK)
	stars.anchor_left = 1.0
	stars.anchor_right = 1.0
	stars.offset_left = -300
	stars.offset_right = -40
	stars.offset_top = 40
	stars.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	b.add_child(stars)
	return b


func _race_button(last: Dictionary) -> Button:
	var def := MapPack.definition(str(last.map))
	var routes := EventSelect.routes_of(def)
	var route: Dictionary = routes[0]
	for r in routes:
		if str(r.id) == str(last.route):
			route = r
	var b := UiWidgets.button("", "secondary", RACE_H, 48)
	b.name = "Race"
	b.tooltip_text = "Race"
	b.pressed.connect(func() -> void: hub.open.emit("events", last))
	var title := UiWidgets.label("Quick race", 48, &"Heading")   # direct children of the button, anchored by hand
	title.position = Vector2(40, 28)
	b.add_child(title)
	var sub := UiWidgets.label("%s, %s" % [route.name, def.name], 32, &"Bold")
	sub.name = "Route"
	sub.anchor_right = 1.0
	sub.offset_left = 40
	sub.offset_right = -200
	sub.offset_top = 98
	sub.offset_bottom = 150
	sub.clip_text = true
	sub.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	b.add_child(sub)
	var mini := RouteMini.new()
	mini.points = route.points_px
	mini.closed = bool(route.closed)
	mini.line_color = UiTheme.TEXT
	mini.anchor_left = 1.0
	mini.anchor_right = 1.0
	mini.anchor_top = 0.5
	mini.anchor_bottom = 0.5
	mini.offset_left = -180
	mini.offset_right = -40
	mini.offset_top = -74
	mini.offset_bottom = 66
	b.add_child(mini)
	return b
