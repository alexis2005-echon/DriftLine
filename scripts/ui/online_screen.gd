class_name OnlineScreen
extends CanvasLayer
## UI-12 the Online screens, shown before the feature exists: race friends on one Wi-Fi (host, join, room) and the online
## boards. Everything can be opened and looked at; whatever needs a network is off and says Coming soon. Nothing here
## opens a connection, and no player, room or time is made up.

signal back

const SOON := "COMING SOON"
const SEATS := {"circuit": 6, "sprint": 4, "drift": 6}   # NET-04; a sprint grid has 4 places
const MODES := ["circuit", "sprint", "drift"]
const MODE_NAMES := ["Circuit", "Sprint", "Drift Battle"]
const MODE_TEXT := {"circuit": "First over the line wins. 2 to 6 players.", "sprint": "First to the finish wins. 2 to 4 players.", "drift": "Most drift points in 90 seconds wins. 2 to 6 players."}

static var tab := 0        # 0 race, 1 leaderboards; the choices stay for the session
static var mode := 0
static var board_view := 0
static var tier := "F"
static var room := {"route": 0, "laps": 3, "own_parts": false, "contact": true, "ai": true}
static var board_route := 0

var page := "home"         # home | host | join
var _body: VBoxContainer
var _title: Label
var _col: VBoxContainer
var _scroll: ScrollContainer
var _foot: VBoxContainer


func _ready() -> void:
	layer = 20
	_body = UiWidgets.shell(self, "Online", go_back)
	_title = _body.get_child(0).find_children("*", "Label", false, false)[0] as Label
	_scroll = ScrollContainer.new()
	_scroll.name = "Scroll"
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_body.add_child(_scroll)
	UiWidgets.prepare_scroll(_scroll)
	_col = VBoxContainer.new()
	_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_col.add_theme_constant_override("separation", 24)
	_scroll.add_child(_col)
	_foot = VBoxContainer.new()
	_foot.add_theme_constant_override("separation", 16)
	_body.add_child(_foot)
	if not _tiers().has(tier):
		tier = "F"
	show_page(page)


## Back and the Android key: from a room to the start, from there to the hub.
func go_back() -> void:
	if not step_back():
		back.emit()


func step_back() -> bool:
	if page == "home":
		return false
	show_page("home")
	return true


func show_page(id: String) -> void:
	page = id
	_scroll.scroll_vertical = 0
	_render()


func _render() -> void:
	for box: Control in [_col, _foot]:
		for ch in box.get_children():
			box.remove_child(ch)
			ch.queue_free()
	_col.add_child(_notice("Online is coming soon", "You can look around. Hosting, joining and online boards will be built in a later update."))
	var at := 1 if page == "host" else 2 if page == "join" else 3 if tab == 1 else 0
	_col.add_child(_pick("Tabs", ["Race friends", "Host a room", "Join a room", "Leaderboards"], at, _on_tab))
	match page:
		"host":
			_host()
		"join":
			_join()
		_:
			if tab == 1:
				_boards()
			else:
				_home()
	UiTheme.finalize(_body)


func _on_tab(i: int) -> void:
	if i == 0 or i == 3:
		tab = 0 if i == 0 else 1
		show_page("home")
	else:
		show_page("host" if i == 1 else "join")


## Race friends: a sign for each way to race; a tap starts a room of that kind.
func _home() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	_col.add_child(row)
	var icons := ["redo", "flag", "star"]
	for i in MODES.size():
		var at := i
		var b := UiWidgets.sign_button("", "green", "", 320)
		b.name = "Mode_%s" % MODES[i]
		b.tooltip_text = MODE_NAMES[i]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.mouse_filter = Control.MOUSE_FILTER_PASS
		b.pressed.connect(func() -> void:
			_set_mode(at)
			show_page("host"))
		var col := VBoxContainer.new()
		col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 36)
		col.alignment = BoxContainer.ALIGNMENT_CENTER
		col.add_theme_constant_override("separation", 12)
		col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(col)
		var icon := UiWidgets.icon_rect(icons[i], UiTheme.WHITE, 72)
		icon.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		col.add_child(icon)
		col.add_child(UiWidgets.label(MODE_NAMES[i], 56, &"Heading"))
		var l := _wrap(MODE_TEXT[MODES[i]], 34)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_child(l)
		row.add_child(b)
	_col.add_child(_wrap("Everyone joins the same Wi-Fi, or one phone's hotspot. One phone hosts. No account and no internet needed. Same parts for everyone, unless the host allows your own.", 34))


## Drift Battle starts with contact off (NET-04); the host can still turn it on.
func _set_mode(i: int) -> void:
	mode = i
	room.route = 0
	room.contact = MODES[i] != "drift"


func _mode_card() -> Control:
	var card := PanelContainer.new()
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 16)
	card.add_child(col)
	col.add_child(_pick("Mode", MODE_NAMES, mode, func(i: int) -> void:
		_set_mode(i)
		_render()))
	col.add_child(_wrap(MODE_TEXT[MODES[mode]], 32))
	return card


# --- a room -----------------------------------------------------------------------------------------------------

func _host() -> void:
	var cols := _columns()
	var code := PanelContainer.new()
	var cc := VBoxContainer.new()
	code.add_child(cc)
	var cl := UiWidgets.label("Room code", 32, &"Muted")
	cl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cc.add_child(cl)
	cc.add_child(_code_boxes())

	var seats: int = SEATS[MODES[mode]]
	var card := PanelContainer.new()
	card.name = "Players"
	var pc := VBoxContainer.new()
	pc.add_theme_constant_override("separation", 12)
	card.add_child(pc)
	pc.add_child(UiWidgets.label("Players 1 / %d" % seats, 48, &"Heading"))
	var car := GameState.active_car()
	pc.add_child(_seat("You", car.display_name, UiTheme.TEXT, "Host"))
	for i in seats - 1:
		pc.add_child(_seat("Open seat", "", UiTheme.MUTED, ""))

	var set_card := PanelContainer.new()
	set_card.name = "RaceSettings"
	var sc := VBoxContainer.new()
	sc.add_theme_constant_override("separation", 20)
	set_card.add_child(sc)
	sc.add_child(UiWidgets.label("Race", 48, &"Heading"))
	sc.add_child(_pick("RoomMode", MODE_NAMES, mode, func(i: int) -> void:
		_set_mode(i)
		_render()))
	if _tiers().size() > 1:
		sc.add_child(_pick("RoomTier", _tiers(), _tiers().find(tier), func(i: int) -> void:
			tier = str(_tiers()[i])
			room.route = 0
			_render()))
	var routes := routes_for(MODES[mode], tier)
	room.route = posmod(int(room.route), routes.size())
	sc.add_child(_stepper("Route", str(routes[room.route].rdef.name), func(d: int) -> void: room.route = int(room.route) + d))
	if mode == 0:
		sc.add_child(_stepper("Laps", str(int(room.laps)), func(d: int) -> void: room.laps = clampi(int(room.laps) + d, 1, 5)))
	sc.add_child(_switch("Own parts", "Off: Sport parts for everyone", "own_parts"))
	sc.add_child(_switch("Contact", "Cars can bump each other", "contact"))
	sc.add_child(_switch("Fill with AI", "AI drivers take the open seats", "ai"))
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 16)
	right.add_child(code)
	right.add_child(_soon_button("Start", "START"))
	for part: Control in [set_card, card, right]:
		part.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cols.add_child(part)


## Routes of a mode that a tier may race on.
static func routes_for(m: String, t: String) -> Array:
	var want := "sprint" if m == "sprint" else "circuit"
	var order: Array = Config.tiers.order
	return MapPack.all_routes().filter(func(r: Dictionary) -> bool:
		return r.rdef.mode == want and order.find(t) >= order.find(r.rdef.tiers[0]) and order.find(t) <= order.find(r.rdef.tiers[1]))


func _seat(who: String, car: String, ink: Color, note: String) -> Control:
	var pc := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = UiTheme.PANEL_LIGHT if note != "" else UiTheme.PANEL_DARK
	sb.set_corner_radius_all(UiTheme.RADIUS)
	sb.content_margin_left = 24
	sb.content_margin_right = 24
	sb.content_margin_top = 16
	sb.content_margin_bottom = 16
	pc.add_theme_stylebox_override("panel", sb)
	var row := HBoxContainer.new()
	pc.add_child(row)
	var l := UiWidgets.label(who if car == "" else "%s, %s" % [who, car], 32, &"Bold", ink)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	if note != "":
		row.add_child(UiWidgets.label(note, 32, &"Bold", UiTheme.GOLD))
	return pc


func _join() -> void:
	var cols := _columns()
	var near := PanelContainer.new()
	near.name = "Nearby"
	var nc := VBoxContainer.new()
	nc.add_theme_constant_override("separation", 16)
	near.add_child(nc)
	nc.add_child(UiWidgets.label("Rooms near you", 48, &"Heading"))
	nc.add_child(_wrap("No rooms yet. Rooms on your Wi-Fi will show up here by themselves.", 34))
	var code := PanelContainer.new()
	var cc := VBoxContainer.new()
	cc.add_theme_constant_override("separation", 16)
	code.add_child(cc)
	cc.add_child(UiWidgets.label("Or use a code", 48, &"Heading"))
	cc.add_child(_wrap("The host sees 4 letters and numbers. You type them here.", 32))
	cc.add_child(_code_boxes())
	cc.add_child(_soon_button("JoinRoom", "JOIN"))
	for part: Control in [near, code]:
		part.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cols.add_child(part)


## Four empty places for a room code.
func _code_boxes() -> Control:
	var row := HBoxContainer.new()
	row.name = "Code"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 20)
	for i in 4:
		var pc := PanelContainer.new()
		pc.custom_minimum_size = Vector2(128, 144)
		var sb := StyleBoxFlat.new()
		sb.bg_color = UiTheme.PANEL_DARK
		sb.border_color = UiTheme.LINE
		sb.set_border_width_all(4)
		sb.set_corner_radius_all(UiTheme.RADIUS)
		pc.add_theme_stylebox_override("panel", sb)
		var l := UiWidgets.label("-", 96, &"Heading", UiTheme.MUTED)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		pc.add_child(l)
		row.add_child(pc)
	return row


# --- online boards (NET-05) ---------------------------------------------------------------------------------------

func _boards() -> void:
	var p := GameState.profile
	_col.add_child(_pick("BoardView", ["Top", "Around me", "This week"], board_view, func(i: int) -> void:
		board_view = i
		_render()))
	var id := ""
	var mine := "no time yet"
	if board_view == 2:
		var w := Boards.weekly(int(Time.get_unix_time_from_system()))
		_col.add_child(_wrap("%s in the %s. %s." % [TimeTrialScreen.route_name(w.route), Config.car(w.car).display_name, TimeTrialScreen.left_text(w.left_s).capitalize()], 32))
		var had := Boards.best(p, w.board)
		if not had.is_empty():
			mine = "%s points" % UiWidgets._num(int(had.value)) if w.drift else TimeTrialRule.time_text(float(had.value))
	else:
		if _tiers().size() > 1:
			_col.add_child(_pick("BoardTier", _tiers(), _tiers().find(tier), func(i: int) -> void:
				tier = str(_tiers()[i])
				_render()))
		var list: Array = Boards.all(Config.tiers.order).filter(func(b: Dictionary) -> bool: return b.tier == tier)
		board_route = posmod(board_route, list.size())
		id = str(list[board_route].id)
		_col.add_child(_stepper("Route", TimeTrialScreen.route_name(list[board_route].route), func(d: int) -> void: board_route += d))
		if float(p.tt.get(id, {}).get("time", 0.0)) > 0.0:
			mine = TimeTrialRule.time_text(float(p.tt[id].time))
	var card := PanelContainer.new()
	card.name = "Board"
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	card.add_child(col)
	for i in 5:
		col.add_child(_seat("%d." % (i + 1) if board_view != 1 else "-", "", UiTheme.MUTED, ""))
	col.add_child(_seat("You", mine, UiTheme.TEXT, "This phone" if mine != "no time yet" else ""))
	_col.add_child(card)
	_col.add_child(_wrap("World times will fill this list. Your own best already comes from Time trial.", 32))
	_foot.add_child(_soon_button("Share", "SHARE MY TIMES"))


func _columns() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	_col.add_child(row)
	return row


# --- small parts --------------------------------------------------------------------------------------------------

func _tiers() -> Array:
	return (Config.tiers.order as Array).filter(func(t: String) -> bool: return Campaign.tier_open(GameState.profile, t, Config.tiers))


func _notice(title: String, text: String) -> Control:
	var card := UiWidgets.panel(UiTheme.GOLD)
	card.name = "Notice"
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	card.add_child(col)
	col.add_child(UiWidgets.label(title, 48, &"Heading", UiTheme.GOLD))
	col.add_child(_wrap(text, 32))
	return card


## The main button of a page: off, with the reason on it.
func _soon_button(node_name: String, text: String) -> Button:
	var b := UiWidgets.button("%s: %s" % [text, SOON], "lock", UiTheme.BTN_PRIMARY, 34, "lock")
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.name = node_name
	b.disabled = true
	return b


func _pick(node_name: String, options: Array, at: int, cb: Callable) -> Control:
	var s := UiWidgets.segmented(options, at, cb)
	s.name = node_name
	return s


func _wrap(text: String, font: int, ink: Variant = null) -> Label:
	var l := UiWidgets.label(text, font, &"", ink)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


## A value between two arrows.
func _stepper(title: String, value: String, change: Callable) -> Control:
	var row := HBoxContainer.new()
	row.name = "Step" + title
	row.add_theme_constant_override("separation", 16)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 0)
	row.add_child(col)
	col.add_child(UiWidgets.label(title, 28, &"Muted"))
	col.add_child(_wrap(value, 32))
	(col.get_child(1) as Label).theme_type_variation = &"Heading"
	for d: int in [-1, 1]:
		var b := UiWidgets.icon_btn("arrow_left" if d < 0 else "arrow_right")
		b.name = "Less" if d < 0 else "More"
		b.tooltip_text = "%s %s" % ["Previous" if d < 0 else "Next", title.to_lower()]
		b.pressed.connect(func() -> void:
			change.call(d)
			_render())
		row.add_child(b)
	return row


func _switch(title: String, text: String, key: String) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 0)
	row.add_child(col)
	col.add_child(UiWidgets.label(title, 32, &"Bold"))
	var l := UiWidgets.label(text, 28, &"Muted")
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(l)
	var t := UiWidgets.toggle(bool(room[key]), func(on: bool) -> void: room[key] = on)
	t.tooltip_text = title
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(t)
	return row
