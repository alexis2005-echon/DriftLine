class_name TimeTrialScreen
extends CanvasLayer
## UI-11 time trial: this week's challenge, then one row per route of a tier with the player's best and medal. The picked
## route shows its medal times, the car and the ghost to race, and DRIVE.

signal back
signal drive(setup: Dictionary)   # {route, tier, car, ghost, weekly}

const SIDE_W := 1040.0
const GHOSTS := ["best", "medal", "none"]
const GHOST_NAMES := ["My best", "Medal", "None"]

static var tier := ""             # the last choices, for this session
static var route := ""
static var ghost := 0

var _tiers: Array = []
var _list: VBoxContainer
var _foot: VBoxContainer
var _note: VBoxContainer   # the loose-road tyre line, under the list: the list gives up its height, DRIVE stays on screen
var _tier_row: Control
var _body: VBoxContainer
var _car := 0


func _ready() -> void:
	layer = 20
	_body = UiWidgets.shell(self, "Time trial", func() -> void: back.emit())
	_body.add_theme_constant_override("separation", 20)
	var p := GameState.profile
	for t: String in Config.tiers.order:
		if Campaign.tier_open(p, t, Config.tiers):
			_tiers.append(t)
	if not _tiers.has(tier):
		tier = GameState.active_car().tier if _tiers.has(GameState.active_car().tier) else str(_tiers[-1])
	var cols := UiWidgets.columns(_body, SIDE_W)
	cols[1].add_child(_weekly_card(p))
	if _tiers.size() > 1:
		_tier_row = UiWidgets.segmented(_tiers.map(func(t: String) -> String: return "Tier %s" % t if _tiers.size() < 4 else t), _tiers.find(tier), func(i: int) -> void:
			tier = str(_tiers[i])
			_car = 0
			_render())
		cols[0].add_child(_tier_row)
	var scroll := ScrollContainer.new()
	scroll.name = "Routes"
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	cols[0].add_child(scroll)
	UiWidgets.prepare_scroll(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 12)
	scroll.add_child(_list)
	_note = VBoxContainer.new()
	cols[0].add_child(_note)
	_foot = VBoxContainer.new()
	_foot.add_theme_constant_override("separation", 16)
	_foot.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_foot.alignment = BoxContainer.ALIGNMENT_END
	cols[1].add_child(_foot)
	_render()


## "4 d left", "3 h left"
static func left_text(s: int) -> String:
	return "%d d left" % (s / 86400) if s >= 86400 else "%d h left" % maxi(s / 3600, 1)


func _weekly_card(p: Profile) -> Control:
	var w := Boards.weekly(int(Time.get_unix_time_from_system()))
	var card := UiWidgets.panel(UiTheme.GOLD)
	card.name = "Weekly"
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	card.add_child(row)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 4)
	row.add_child(col)
	col.add_child(UiWidgets.label("This week, %s" % left_text(w.left_s), 28, &"Bold", UiTheme.GOLD))
	var t := UiWidgets.label(route_name(w.route), 48, &"Heading")
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(t)
	var c := Boards.config()
	var line := "%s for everyone, %s" % [Config.car(w.car).display_name, ("most drift points in %s" % ("a lap" if MapPack.route_def(MapPack.definition(str(w.route).get_slice(":", 0)), str(w.route).get_slice(":", 1)).closed else "one run")) if w.drift else "best time"]
	var had := Boards.best(p, w.board)
	if had.is_empty():
		line += ". Pays %d Gold, %d more for gold." % [int(c.weekly_gold), int(c.weekly_medal_gold)]
	else:
		line += ". Yours: %s%s." % [UiWidgets._num(int(had.value)) if w.drift else TimeTrialRule.time_text(float(had.value)), (", " + str(Objectives.MEDALS[int(had.medal)])) if int(had.medal) > 0 else ""]
	var l := UiWidgets.label(line, 28)
	l.name = "WeeklyLine"
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(l)
	var b := UiWidgets.button("DRIVE", "gold", UiTheme.BTN_SECONDARY, 32)
	b.name = "DriveWeekly"
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.pressed.connect(func() -> void: drive.emit({"route": w.route, "tier": w.tier, "car": w.car, "ghost": "none", "weekly": w}))
	row.add_child(b)
	return card


static func route_name(spec: String) -> String:
	var def := MapPack.definition(spec.get_slice(":", 0))
	return str(MapPack.route_def(def, spec.get_slice(":", 1)).name)


## Cars of the tier the player may take: his own, then the loaner (the car the medal times were set in).
static func cars(p: Profile, t: String, spec: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id in p.owned:
		if Config.car(id).tier == t:
			out.append({"car": id, "loaner": false})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return Config.car(a.car).performance_rating > Config.car(b.car).performance_rating)
	var l := reference_car(t)
	if not p.is_owned(l.id):
		out.append({"car": l.id, "loaner": true})
	return out


## The middle car of a tier by PR.
static func reference_car(t: String) -> CarStats:
	var pool: Array = Config.roster.filter(func(c: CarStats) -> bool: return c.tier == t)
	pool.sort_custom(func(a: CarStats, b: CarStats) -> bool: return [a.performance_rating, a.id] < [b.performance_rating, b.id])
	return pool[pool.size() / 2]


func _render() -> void:
	for box: Control in [_list, _note, _foot]:
		for ch in box.get_children():
			box.remove_child(ch)
			ch.queue_free()
	var p := GameState.profile
	var rows: Array = Boards.all(Config.tiers.order).filter(func(b: Dictionary) -> bool: return b.tier == tier)
	if not rows.any(func(b: Dictionary) -> bool: return b.route == route):
		route = str(rows[0].route)
	for b: Dictionary in rows:
		_list.add_child(_row(p, b))
	_fill_foot(p)
	UiTheme.finalize(_body)


func _row(p: Profile, b: Dictionary) -> Control:
	var on: bool = b.route == route
	var btn := Button.new()
	btn.name = "Board_%s" % str(b.route).replace(":", "_")
	btn.tooltip_text = route_name(b.route)
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_filter = Control.MOUSE_FILTER_PASS
	btn.custom_minimum_size = Vector2(0, 112)
	for st in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		btn.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	btn.pressed.connect(func() -> void:
		route = str(b.route)
		_car = 0
		_render())
	var pc := PanelContainer.new()
	pc.set_anchors_preset(Control.PRESET_FULL_RECT)
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = UiTheme.ORANGE if on else UiTheme.PANEL
	sb.set_corner_radius_all(UiTheme.RADIUS)
	sb.content_margin_left = 28
	sb.content_margin_right = 28
	pc.add_theme_stylebox_override("panel", sb)
	btn.add_child(pc)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 20)
	pc.add_child(row)
	var ink := UiTheme.INK if on else UiTheme.TEXT
	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 0)
	row.add_child(col)
	col.add_child(UiWidgets.label(route_name(b.route), 32, &"Heading", ink))
	col.add_child(UiWidgets.label(str(MapPack.definition(str(b.route).get_slice(":", 0)).name), 28, &"", ink))
	var best := Boards.best(p, b.id)
	var text := "No time yet"
	if float(best.get("time", 0.0)) > 0.0:
		text = TimeTrialRule.time_text(float(best.time))
		if Boards.is_old(p, b.id):
			text += ", old season"
		elif int(best.medal) > 0:
			text += ", " + str(Objectives.MEDALS[int(best.medal)])
	row.add_child(UiWidgets.label(text, 32, &"Bold", ink))
	return btn


func _fill_foot(p: Profile) -> void:
	var board := Boards.id_of(route, tier)
	var times := Boards.medals(board)
	var have := int(Boards.best(p, board).get("medal", 0))
	if not times.is_empty():
		var parts: Array[String] = []
		for m: String in ["bronze", "silver", "gold"] + (["line"] if have >= 3 else []):
			parts.append("%s %s" % [m.capitalize(), TimeTrialRule.time_text(float(times[m]))])
		var l := UiWidgets.label("   ".join(parts), 28, &"Bold", UiTheme.GOLD)
		l.name = "MedalTimes"
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_foot.add_child(l)
	var list := cars(p, tier, route)
	_car = _car % list.size()
	var c: Dictionary = list[_car]
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	_foot.add_child(row)
	var pic := ArtCard.car_picture(Config.car(c.car))
	pic.custom_minimum_size = Vector2(240, 150)
	row.add_child(pic)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 0)
	row.add_child(col)
	col.add_child(UiWidgets.label(Config.car(c.car).display_name, 32, &"Heading"))
	var map := route.get_slice(":", 0)
	var road := RoadTypes.route_road(map, route.get_slice(":", 1), str(MapPack.definition(map).get("surface", "asphalt")))
	var tyre := Tyres.ranked_type(p, c.car, road, false)
	col.add_child(UiWidgets.label("%sSport parts for everyone%s" % ["Loaner, " if c.loaner else "", ", on Off-road" if tyre == "offroad" else ""], 28, &"Muted"))
	if list.size() > 1:
		var ch := UiWidgets.button("CHANGE", "secondary", UiTheme.BTN_SECONDARY, 28)
		ch.name = "ChangeCar"
		ch.pressed.connect(func() -> void:
			_car += 1
			_render())
		row.add_child(ch)
	var loose := UiWidgets.loose_row(c.car, road, _render)
	if loose != null:
		_note.add_child(loose)
	var grow := HBoxContainer.new()
	grow.add_theme_constant_override("separation", 20)
	_foot.add_child(grow)
	grow.add_child(UiWidgets.label("Ghost", 32, &"Bold"))
	var seg := UiWidgets.segmented(GHOST_NAMES, ghost, func(i: int) -> void: ghost = i, 28)
	seg.name = "Ghost"
	seg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grow.add_child(seg)
	var b := UiWidgets.button("DRIVE", "primary", UiTheme.BTN_PRIMARY, 48)
	b.name = "Drive"
	b.pressed.connect(func() -> void: drive.emit({"route": route, "tier": tier, "car": c.car, "ghost": GHOSTS[ghost], "weekly": {}}))
	_foot.add_child(b)


## Arguments for RaceDirector.setup.
static func race_args(s: Dictionary) -> Array:
	var spec := str(s.route)
	var board := Boards.id_of(spec, str(s.tier))
	var params := {"timed_laps": Boards.timed_laps(spec), "medals": Boards.medals(board), "board": board, "ghost": s.ghost, "strict": true}
	if not (s.weekly as Dictionary).is_empty():
		params["weekly"] = s.weekly
	return ["quest", s.car, {"id": "trial", "title": route_name(spec), "mode": "time_trial", "vehicle": "active", "track": spec, "tier": s.tier, "params": params},
		{"track": spec, "tier": s.tier, "ctx": {"kind": "trial", "ranked": true, "hour": Boards.hour(spec)}}]
