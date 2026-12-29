class_name RoomRace
extends HubRoom
## UI-13, UI-09: the main menu's Race page: the car on the left with its health and Change car; on the right the daily
## challenge, Quick race, the next story event and the yellow Race button, which drives that event.

const SIDE_W := 760
const RACE_H := 148

var race_button: Button      # Quick race
var story_button: Button
var go_button: Button        # the one next action


func setup(owner_hub: HubScreen) -> void:
	super.setup(owner_hub)
	var p := GameState.profile

	var stage := HubStage.new()
	stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stage.shift = 2.4
	add_child(stage)
	stage.set_car(p.active_car)
	add_child(_shade())

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", HubScreen.PAD + int(hub._insets.x))
	margin.add_theme_constant_override("margin_right", HubScreen.PAD + int(hub._insets.z))
	margin.add_theme_constant_override("margin_top", int(hub.top_h()))
	margin.add_theme_constant_override("margin_bottom", int(hub.bottom_h()))
	add_child(margin)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 40)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(row)

	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 18)
	left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(left)
	left.add_child(_tier_card(p))
	if hub.guide_step != "done":
		left.add_child(_hint(Ftue.hint_text(hub.guide_step)))
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left.add_child(gap)
	_car_rows(left, p.active_car)

	var right := VBoxContainer.new()
	right.custom_minimum_size.x = SIDE_W
	right.alignment = BoxContainer.ALIGNMENT_END
	right.add_theme_constant_override("separation", 18)
	right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(right)
	right.add_child(_daily_card())
	race_button = _race_button(HubInfo.last_event(p.last_event))
	right.add_child(race_button)
	story_button = _story_button(p)
	right.add_child(story_button)
	go_button = UiWidgets.button("Race", "primary", RACE_H, 52, "up")
	go_button.name = "Go"
	go_button.pressed.connect(func() -> void: hub.open.emit("next_event", {}))
	right.add_child(go_button)
	if GameState.daily_msg != "":
		_daily(GameState.daily_msg)
		GameState.daily_msg = ""   # once per claim


## The new-player guide's one line.
func _hint(text: String) -> Control:
	var pc := PanelContainer.new()
	pc.name = "Hint"
	var l := UiWidgets.label(text, 32, &"Bold")
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pc.add_child(l)
	return pc


## Darkens the stage under the gantry and behind the car's name.
func _shade() -> TextureRect:
	var top := UiTheme.ASPHALT
	top.a = 0.55
	var clear := UiTheme.ASPHALT
	clear.a = 0.0
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.18, 0.62, 1.0])
	g.colors = PackedColorArray([top, clear, clear, UiTheme.ASPHALT])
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


## The shield and name of the active car, then its PR, nitrous, repair and Change car.
func _car_rows(col: VBoxContainer, car_id: int) -> void:
	var c := Config.car(car_id)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 18)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(head)
	head.add_child(UiWidgets.tier_badge(c.tier, 88))
	var name_l := UiWidgets.label(c.display_name, 56 if c.display_name.length() > 12 else 96, &"Hero")
	name_l.name = "CarName"
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_l.clip_text = true
	name_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	head.add_child(name_l)
	var chips := HFlowContainer.new()
	chips.add_theme_constant_override("h_separation", 12)
	chips.add_theme_constant_override("v_separation", 12)
	chips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(chips)
	var car := GameState.effective_car(car_id)
	chips.add_child(_centred(UiWidgets.chip("PR %d" % car.total_rating(), UiTheme.INK, UiTheme.WHITE)))
	var tank: int = car.nitrous_tier
	chips.add_child(_centred(UiWidgets.chip("No nitrous" if tank <= 0 else "Nitrous: %d shots" % int(Config.physics.nitrous.shots[tank]))))
	var cost := CarHealth.repair_price(GameState.profile, c)
	if cost > 0:
		var fix := UiWidgets.button("Health %d. Repair" % roundi(CarHealth.health_of(GameState.profile, car_id)), "secondary", UiTheme.BTN_SECONDARY, 36, "wrench")
		fix.name = "Repair"
		fix.pressed.connect(_ask_repair.bind(car_id, cost))
		chips.add_child(fix)
	var change := UiWidgets.button("Change car", "secondary", UiTheme.BTN_SECONDARY, 36)
	change.name = "Change"
	change.pressed.connect(func() -> void: hub.open.emit("car", {}))
	chips.add_child(change)


static func _centred(c: Control) -> Control:
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return c


func _ask_repair(car_id: int, cost: int) -> void:
	GameDialog.open({"kind": "repair", "title": "Repair the %s?" % Config.car(car_id).display_name, "car": car_id,
		"lines": ["Health %d of 100." % roundi(CarHealth.health_of(GameState.profile, car_id))],
		"yes": "Repair %s" % GameDialog.money("dd", cost), "no": "Not now",
		"on_yes": func() -> void:
			var r := GameState.repair_car(car_id)
			if r.ok:
				AudioManager.sfx("coin")
				hub.show_room.call_deferred("race", false)
			else:
				GameDialog.funds("dd", int(r.need))})


## The next driver tier and the XP bar; a tap opens the Driver page.
func _tier_card(p: Profile) -> Control:
	var card := PanelContainer.new()
	card.name = "NextTier"
	card.custom_minimum_size.x = 720
	card.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	card.add_child(col)
	var cap := p.level >= Economy.level_cap(Config.economy)
	var need := Economy.xp_to_next(p.level, Config.economy)
	var l := UiWidgets.label("Level %d. %s" % [p.level, HubInfo.next_tier_line(p, Config.tiers)], 30, &"Bold")
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(l)
	col.add_child(UiWidgets.bar(1.0 if cap else float(p.xp) / maxf(need, 1.0), UiTheme.YELLOW, 20))
	var tap := Button.new()   # the whole card opens the tier ladder
	tap.name = "Ladder"
	tap.tooltip_text = "Driver"
	tap.focus_mode = Control.FOCUS_NONE
	for st in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		tap.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	tap.pressed.connect(func() -> void: hub.show_room("driver"))
	card.add_child(tap)
	return card


## A button of the right column: its content sits in a padded row over it and takes no touches.
func _card(id: String, height: int, variation: StringName = &"SecondaryButton") -> Array:
	var b := UiWidgets.button("", "secondary", height)
	b.name = id
	if variation != &"SecondaryButton":
		b.theme_type_variation = variation
	var pad := MarginContainer.new()
	pad.set_anchors_preset(Control.PRESET_FULL_RECT)
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "right"]:
		pad.add_theme_constant_override("margin_" + side, 36)
	b.add_child(pad)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_child(row)
	return [b, row]


## Two lines of text in a column that takes the row's width and trims what does not fit.
func _lines(row: HBoxContainer, top: Array, bottom: Array) -> void:
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 4)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(col)
	for line: Array in [top, bottom]:
		var l := UiWidgets.label(line[1], line[2], line[3])
		l.name = line[0]
		l.clip_text = true
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		col.add_child(l)


func _daily_card() -> Button:
	var day := GameState.daily_day()
	var e := DailyChallenge.entry(day)
	var streak := DailyChallenge.streak(GameState.profile, day)
	var days := int(DailyChallenge.config().streak.days)
	var at := posmod(streak - 1, days) + 1 if streak > 0 else 0
	var made := _card("Daily", 130)
	var row: HBoxContainer = made[1]
	row.add_child(UiWidgets.icon_rect("cal", UiTheme.WHITE, 52))
	_lines(row, ["Title", "Daily: %s" % e.title, 34, &"Bold"],
		["Sub", "Done today" if DailyChallenge.done(GameState.profile, day) else ("Day %d of %d" % [at, days] if at > 0 else "Not done today"), 30, &"Muted"])
	row.add_child(UiWidgets.icon_rect("next", UiTheme.WHITE, 52))
	(made[0] as Button).pressed.connect(func() -> void: hub.open.emit("daily", {}))
	return made[0]


## The next story event, or the map once everything is beaten.
func _story_button(p: Profile) -> Button:
	var id := Campaign.next_event(p)
	var made := _card("Story", 250, &"SignGreen")
	var b: Button = made[0]
	var row: HBoxContainer = made[1]
	b.tooltip_text = "Continue the story"
	b.pressed.connect(func() -> void: hub.open.emit("story", {"event": id}))
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 6)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(col)
	var head := "Continue story" if not p.campaign.stars.is_empty() else "Start the story"
	if id != "":
		head = "Chapter %d. %s" % [Campaign.chapter_no(id), Campaign.chapter(id).name]
	var lines: Array = [["Chapter", head, 30, &"Bold"],
		["NextEvent", "%s %s" % [id, Campaign.event(id).title] if id != "" else "The Kings want a rematch", 56, &"Heading"]]
	for line: Array in lines:
		var l := UiWidgets.label(line[1], line[2], line[3])
		l.name = line[0]
		l.clip_text = true
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		col.add_child(l)
	var tags := HBoxContainer.new()
	tags.add_theme_constant_override("separation", 14)
	tags.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(tags)
	if id != "":
		var e := Campaign.event(id)
		tags.add_child(UiWidgets.chip(str(e.type).capitalize(), UiTheme.INK, UiTheme.WHITE, 30, "cop" if str(e.type) == "pursuit" else "flag"))
	var stars := UiWidgets.label("%d / %d stars" % [Campaign.total_stars(p), Campaign.max_stars()], 30, &"Bold")
	stars.name = "Stars"
	stars.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tags.add_child(stars)
	return b


## Quick race, on the last road driven.
func _race_button(last: Dictionary) -> Button:
	var def := MapPack.definition(str(last.map))
	var routes := EventSelect.routes_of(def)
	var route: Dictionary = routes[0]
	for r in routes:
		if str(r.id) == str(last.route):
			route = r
	var made := _card("Race", 140)
	var b: Button = made[0]
	var row: HBoxContainer = made[1]
	b.tooltip_text = "Quick race"
	b.pressed.connect(func() -> void: hub.open.emit("events", last))
	var mini := RouteMini.new()
	mini.points = route.points_px
	mini.closed = bool(route.closed)
	mini.line_color = UiTheme.WHITE
	mini.custom_minimum_size = Vector2(110, 96)
	mini.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(mini)
	_lines(row, ["Title", "Quick race", 34, &"Bold"], ["Route", "%s, %s" % [def.name, route.name], 30, &"Muted"])
	row.add_child(UiWidgets.icon_rect("next", UiTheme.WHITE, 52))
	return b
