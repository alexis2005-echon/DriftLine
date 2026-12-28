class_name RoomEvents
extends HubRoom
## UI-15: the Events room: everything that is not a normal race. Police Pursuit, the Tier Kings, three side jobs, and
## the test drive and tutorial. Display only; rewards come from the same code and data as the screens it opens.

const BIG_H := 470
const KING_MODE := "tier_king_duel"


func setup(owner_hub: HubScreen) -> void:
	super.setup(owner_hub)
	var col := scroll_column()
	var p := GameState.profile
	col.add_child(title_row("Events", "%d to play" % HubInfo.events_badge(p, Config.quests)))
	var grid := GridContainer.new()   # two columns
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 24)
	grid.add_theme_constant_override("v_separation", 24)
	col.add_child(grid)
	for card: Control in [_pursuit_card(p), _kings_card(p), _jobs_card(p)]:
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(card)
	var more := VBoxContainer.new()
	more.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	more.add_theme_constant_override("separation", 24)
	grid.add_child(more)
	more.add_child(_daily_button())
	more.add_child(_trial_button())
	more.add_child(_online_button())
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	more.add_child(row)
	row.add_child(_small("Test drive", "testdrive"))
	row.add_child(_small("Tutorial", "tutorial"))
	restore_scroll()


func _small(text: String, target: String) -> Button:
	var b := soft(UiWidgets.button(text, "secondary", 112, 32))
	b.name = text.replace(" ", "")
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(func() -> void: hub.open.emit(target, {}))
	return b


## Big Rework page 11: today's challenge and how many days in a row.
func _daily_button() -> Button:
	var day := GameState.daily_day()
	var e := DailyChallenge.entry(day)
	var b := soft(UiWidgets.button("", "secondary", 160, 48))
	b.name = "Daily"
	b.tooltip_text = "Daily challenge"
	b.pressed.connect(func() -> void: hub.open.emit("daily", {}))
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.offset_left = 32
	col.offset_right = -32
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(col)
	col.add_child(UiWidgets.label("Daily challenge", 48, &"Heading"))
	var days := int(DailyChallenge.config().streak.days)
	var run := DailyChallenge.streak(GameState.profile, day)
	var l := UiWidgets.label("%s, %s" % [e.title, "done today" if DailyChallenge.done(GameState.profile, day) else "%d of %d days" % [run % days, days]], 28, &"Bold", UiTheme.GOLD)
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	col.add_child(l)
	return b


## GDM-18: the way to the time trial, with this week's challenge on it.
func _trial_button() -> Button:
	var w := Boards.weekly(int(Time.get_unix_time_from_system()))
	var b := soft(UiWidgets.button("", "secondary", 200, 48))
	b.name = "TimeTrial"
	b.tooltip_text = "Time trial"
	b.pressed.connect(func() -> void: hub.open.emit("trial", {}))
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.offset_left = 32
	col.offset_right = -32
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(col)
	col.add_child(UiWidgets.label("Time trial", 48, &"Heading"))
	var l := UiWidgets.label("This week: %s, %s" % [TimeTrialScreen.route_name(w.route), Config.car(w.car).display_name], 28, &"Bold", UiTheme.GOLD)
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	col.add_child(l)
	return b


## UI-12: the way to the Online screens, which are a preview for now.
func _online_button() -> Button:
	var b := soft(UiWidgets.button("", "secondary", 160, 48))
	b.name = "Online"
	b.tooltip_text = "Online, coming soon"
	b.pressed.connect(func() -> void: hub.open.emit("online", {}))
	var row := HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 32
	row.offset_right = -32
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(row)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(col)
	col.add_child(UiWidgets.label("Online", 48, &"Heading"))
	col.add_child(UiWidgets.label("Race friends, world boards", 28, &"Muted"))
	var chip := UiWidgets.chip("Coming soon", UiTheme.GOLD)
	chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(chip)
	return b


## The map Police Pursuit opens on: the last one played if it has a road network, else the first that does.
static func pursuit_map(last_map: String) -> String:
	for id: String in [last_map] + Array(MapPack.MAP_IDS):
		if MapPack.exists(id) and MapPack.definition(id).has("pursuit"):
			return id
	return ""


func _pursuit_card(p: Profile) -> ArtCard:
	var tier := EventSelect.default_tier()
	var card := ArtCard.new(UiTheme.CARD_BLUE, [[0.5, UiTheme.WARN]], BIG_H)
	card.name = "Pursuit"
	var map := pursuit_map(str(HubInfo.last_event(p.last_event).map))
	card.pressed.connect(func() -> void: hub.open.emit("events", {"map": map, "route": "pursuit", "tier": tier}))
	card.add_car(Config.car(p.active_car), 120, 90)
	var title := UiWidgets.label("Police Pursuit", 96, &"Hero")
	title.position = Vector2(32, 24)
	card.add_child(title)
	var foot := card.footer()
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 16)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	foot.add_child(line)
	var goal := UiWidgets.label("Bust the suspect before time runs out", 32, &"Bold")
	goal.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	goal.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.add_child(goal)
	line.add_child(UiWidgets.pill(UiWidgets._num(EventSelect.payout(tier, "pursuit").dd), "dd"))
	return card


func _kings_card(p: Profile) -> ArtCard:
	var card := ArtCard.new(UiTheme.GOLD, [[0.52, UiTheme.INK]], BIG_H)
	card.name = "Kings"
	card.pressed.connect(func() -> void: hub.open.emit("quests", {"filter": QuestBoard.kind_of({"mode": KING_MODE})}))
	card.add_car(Config.car(p.active_car), 120, 90)
	var title := UiWidgets.label("Tier Kings", 96, &"Heading", UiTheme.INK)
	title.position = Vector2(32, 24)
	card.add_child(title)
	var sub := UiWidgets.label("1v1, two laps", 32, &"Bold", UiTheme.INK)
	sub.position = Vector2(32, 150)
	card.add_child(sub)
	var king := HubInfo.next_king(p, Config.quests, Config.tiers.get("order", ["F"]))
	var foot := card.footer()
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 16)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	foot.add_child(line)
	var text := "Every King is beaten"
	if not king.is_empty():
		var av := Quests.availability(p, king, Config.quests)
		text = "Tier %s King is waiting" % king.tier
		if not av.ok and av.reason == "level":
			text = "Tier %s King opens at level %d" % [king.tier, int(av.need)]
	var l := UiWidgets.label(text, 32, &"Bold")
	l.name = "King"
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.add_child(l)
	if not king.is_empty():
		line.add_child(UiWidgets.pill(Quests.reward_text(king), ""))
	return card


func _jobs_card(p: Profile) -> Control:
	var card := PanelContainer.new()
	card.name = "SideJobs"
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 16)
	card.add_child(col)
	var jobs := HubInfo.side_jobs(p, Config.quests)
	var count := HubInfo.side_job_count(p, Config.quests)
	var head := soft(UiWidgets.button("", "secondary", 112, 32))
	head.name = "Board"
	head.tooltip_text = "Quest board"
	head.pressed.connect(func() -> void: hub.open.emit("quests", {}))
	var title := UiWidgets.label("Side jobs", 48, &"Heading", UiTheme.GOLD)
	title.position = Vector2(32, 22)
	head.add_child(title)
	var done := UiWidgets.label("%d of %d done  ›" % [count.x, count.y], 32, &"Bold")
	done.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	done.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	done.grow_vertical = Control.GROW_DIRECTION_BOTH
	done.offset_left = -32
	done.offset_right = -32
	head.add_child(done)
	col.add_child(head)
	for q: Dictionary in jobs:
		col.add_child(_job_row(p, q))
	return card


func _job_row(p: Profile, q: Dictionary) -> Control:
	var row := HBoxContainer.new()
	row.name = "Job_%s" % q.id
	row.add_theme_constant_override("separation", 24)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 4)
	row.add_child(col)
	col.add_child(UiWidgets.label(str(q.title), 32, &"Heading"))
	var goal := UiWidgets.label(str(q.goal), 28, &"Muted")
	goal.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(goal)
	var av := Quests.availability(p, q, Config.quests)
	if av.ok and Quests.vehicle_ok(p, q).ok:
		var go := soft(UiWidgets.button("Go", "primary", 112, 32))
		go.name = "Go_%s" % q.id
		go.custom_minimum_size.x = 150
		go.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		go.pressed.connect(func() -> void: hub.open.emit("quest", {"id": str(q.id)}))
		row.add_child(go)
	else:
		var lock := UiWidgets.chip("Lv %d" % int(av.need) if av.reason == "level" else "Locked", UiTheme.TEXT, UiTheme.INK, 32, "lock")
		lock.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(lock)
	return row
