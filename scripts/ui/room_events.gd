class_name RoomEvents
extends HubRoom
## UI-15: the Events room: a road sign for each way to race, and a row of smaller buttons under them. Display only; what
## they open does the work.

const TILE_H := 300
const KING_MODE := "tier_king_duel"


func setup(owner_hub: HubScreen) -> void:
	super.setup(owner_hub)
	var col := scroll_column()
	var p := GameState.profile
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 20)
	grid.add_theme_constant_override("v_separation", 20)
	col.add_child(grid)
	var tier := EventSelect.default_tier()
	var map := pursuit_map(str(HubInfo.last_event(p.last_event).map))
	var jobs := HubInfo.side_job_count(p, Config.quests)
	var day := GameState.daily_day()
	var days := int(DailyChallenge.config().streak.days)
	var run := DailyChallenge.streak(p, day)
	var week := Boards.weekly(int(Time.get_unix_time_from_system()))
	for tile: Array in [
			["Story", "green", "flag", "Story map", _story_line(p), "story", {}],
			["Quick", "green", "up", "Quick race", _quick_line(), "events", {}],
			["Pursuit", "blue", "cop", "Police pursuit", "Take the suspect down", "events", {"map": map, "route": "pursuit", "tier": tier}],
			["Board", "brown", "box", "Quest board", "%d of %d side jobs done" % [jobs.x, jobs.y], "quests", {}],
			["Daily", "brown", "cal", "Daily challenge", "%s. %s" % [DailyChallenge.entry(day).title, "Done today" if DailyChallenge.done(p, day) else "Day %d of %d" % [run % days + 1, days]], "daily", {}],
			["TimeTrial", "brown", "clock", "Time trial", "This week: %s" % TimeTrialScreen.route_name(week.route), "trial", {}]]:
		grid.add_child(_tile(tile[0], tile[1], tile[2], tile[3], tile[4], tile[5], tile[6]))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	col.add_child(row)
	row.add_child(_small("Kings", _king_line(p), "star", "quests", {"filter": QuestBoard.kind_of({"mode": KING_MODE})}))
	row.add_child(_small("Testdrive", "Test drive", "car", "testdrive", {}))
	row.add_child(_small("Tutorial", "Lessons", "redo", "tutorial", {}))
	row.add_child(_small("Online", "Online, coming soon", "net", "online", {}))
	restore_scroll()


## A road sign that opens one way to race: its icon, its name and one line of where the player stands.
func _tile(node_name: String, kind: String, icon_name: String, title: String, line: String, target: String, args: Dictionary) -> Button:
	var b := soft(UiWidgets.sign_button("", kind, "", TILE_H))
	b.name = node_name
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.tooltip_text = title
	b.pressed.connect(func() -> void: hub.open.emit(target, args))
	var col := VBoxContainer.new()
	col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 32)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 8)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(col)
	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(top)
	top.add_child(UiWidgets.icon_rect(icon_name, UiTheme.WHITE, 72))
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(gap)
	top.add_child(UiWidgets.icon_rect("next", UiTheme.WHITE, 48))
	var t := UiWidgets.label(title, 56, &"Heading")
	t.clip_text = true
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(t)
	var l := UiWidgets.label(line, 34)
	l.name = "Line"
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.max_lines_visible = 2
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(l)
	return b


func _small(node_name: String, text: String, icon_name: String, target: String, args: Dictionary) -> Button:
	var b := soft(UiWidgets.button(text, "secondary", UiTheme.BTN_SECONDARY, 34, icon_name))
	b.name = node_name
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.pressed.connect(func() -> void: hub.open.emit(target, args))
	return b


static func _story_line(p: Profile) -> String:
	var id := Campaign.next_event(p)
	if id == "":
		return "Every event is done"
	var events: Array = Campaign.chapter(id).events
	var done := events.filter(func(e: Dictionary) -> bool: return Campaign.cleared(p, str(e.id))).size()
	return "Chapter %d, %d of %d done" % [Campaign.chapter_no(id), done, events.size()]


static func _quick_line() -> String:
	var maps := EventSelect._locations()
	var n := 0
	for id in maps:
		n += EventSelect.routes_of(MapPack.definition(id)).size()
	return "%d maps, %d events" % [maps.size(), n]


static func _king_line(p: Profile) -> String:
	var king := HubInfo.next_king(p, Config.quests, Config.tiers.get("order", ["F"]))
	if king.is_empty():
		return "Tier Kings: all beaten"
	var av := Quests.availability(p, king, Config.quests)
	if not av.ok and av.reason == "level":
		return "Tier Kings: %s opens at level %d" % [king.tier, int(av.need)]
	return "Tier Kings: %s is waiting" % king.tier


## The map Police Pursuit opens on: the last one played if it has a road network, else the first that does.
static func pursuit_map(last_map: String) -> String:
	for id: String in [last_map] + Array(MapPack.MAP_IDS):
		if MapPack.exists(id) and MapPack.definition(id).has("pursuit"):
			return id
	return ""
