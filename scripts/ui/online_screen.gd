class_name OnlineScreen
extends CanvasLayer
## Redesigned Online pages: simple 4-choice entry (Quick Match, Create Room, Join Room, Local Wi-Fi),
## consistent header (back, title, connection status), large thumb-friendly landscape layout,
## live route map preview (LocationMap) for everyone in the room, and clear loading/empty/error states.
## Non-working features (Online Leaderboards, Online Drift Battle) are intentionally omitted.

signal back
signal minimize_to_garage

const SEATS := {"circuit": 6, "sprint": 4}
const MODES := ["circuit", "sprint"]
const MODE_NAMES := ["Circuit", "Sprint"]

static var mode := 0
static var tier := "F"
static var room := {"route": 0, "laps": 3, "own_parts": false, "contact": true, "ai": true}
static var internet := true

var page := "home"         # home | quick | create | join | wifi | room
var session: NetSession
var _note := ""
var _typed := ""
var _copied_t := 0.0
var _poll_s := 0.0
var _found_sig := ""
var _body: VBoxContainer
var _title: Label
var _status_pill: PanelContainer
var _status_lbl: Label
var _col: VBoxContainer
var _scroll: ScrollContainer
var _foot: VBoxContainer
var _profile_btn: Button
var _chat_btn: Button
var _chat_open := true
var _name_prompted := false


func _ready() -> void:
	layer = 20
	_body = UiWidgets.shell(self, "Online", go_back)
	var hdr := _body.get_child(0) as HBoxContainer
	_title = hdr.find_children("*", "Label", false, false)[0] as Label
	# Consistent connection status pill in the top-right of the header on every page.
	_status_pill = PanelContainer.new()
	_status_pill.name = "ConnStatus"
	_status_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_status_lbl = UiWidgets.label("Ready", 24, &"Bold", UiTheme.WHITE)
	_status_pill.add_child(_status_lbl)
	_profile_btn = UiWidgets.button("Profile & Taunts", "secondary", 68, 30)
	_profile_btn.custom_minimum_size = Vector2(220, 68)
	_profile_btn.pressed.connect(_open_profile_modal)
	hdr.add_child(_profile_btn)
	var lb_btn := UiWidgets.button("🏆 Boards", "secondary", 68, 30)
	lb_btn.custom_minimum_size = Vector2(180, 68)
	lb_btn.pressed.connect(_open_leaderboards)
	hdr.add_child(lb_btn)
	_chat_btn = UiWidgets.button("Chat", "sel", 68, 30)
	_chat_btn.custom_minimum_size = Vector2(150, 68)
	_chat_btn.pressed.connect(func() -> void:
		_chat_open = not _chat_open
		_render())
	hdr.add_child(_chat_btn)
	hdr.add_child(_status_pill)

	_scroll = ScrollContainer.new()
	_scroll.name = "Scroll"
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_body.add_child(_scroll)
	UiWidgets.prepare_scroll(_scroll)
	_col = VBoxContainer.new()
	_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_col.add_theme_constant_override("separation", 20)
	_scroll.add_child(_col)
	_foot = VBoxContainer.new()
	_foot.add_theme_constant_override("separation", 12)
	_body.add_child(_foot)
	if not _tiers().has(tier):
		tier = "F"
	if session != null:
		session.changed.connect(_on_changed)
		session.failed.connect(_on_failed)
		if _live():
			page = "room"
	if NetSocial.current != null:
		NetSocial.current.ensure_connected()
		NetSocial.current.state_changed.connect(_update_social_header)
	_update_social_header()
	show_page(page)
	if GameState.profile.player_name == "" and not _name_prompted:
		_name_prompted = true
		_open_profile_modal.call_deferred()


func _exit_tree() -> void:
	if NetSocial.current != null and NetSocial.current.state_changed.is_connected(_update_social_header):
		NetSocial.current.state_changed.disconnect(_update_social_header)


func _update_social_header() -> void:
	if _profile_btn != null:
		var nm := GameState.profile.player_name if GameState.profile.player_name != "" else "Driver"
		var tag := str(GameState.profile.online.get("tag", ""))
		_profile_btn.text = "%s#%s" % [nm, tag] if tag != "" else nm
	if _chat_btn != null:
		var unread := NetSocial.current.unread_dms if NetSocial.current != null else 0
		_chat_btn.text = "Chat (%d)" % unread if unread > 0 else "Chat"


func _open_profile_modal() -> void:
	var modal := ProfileSocialModal.new()
	modal.closed.connect(func() -> void:
		_update_social_header()
		if _live():
			session.sync_active_car()
		_render())
	add_child(modal)


func _open_leaderboards() -> void:
	add_child(LeaderboardModal.new())


func _on_changed() -> void:
	if not is_inside_tree():
		return
	if _live() and page != "room":
		page = "room"
	_render.call_deferred()


func _on_failed(text: String) -> void:
	_note = text
	if is_inside_tree():
		_render.call_deferred()


func _process(dt: float) -> void:
	if _copied_t > 0.0:
		_copied_t = maxf(_copied_t - dt, 0.0)
		if _copied_t <= 0.0 and is_inside_tree():
			_render()
	if session != null and page == "wifi" and not _live():
		_poll_s += dt
		if _poll_s >= 1.0:
			_poll_s = 0.0
			var sig := str(session.found_rooms().map(func(f: Dictionary) -> String: return "%s%s" % [f.ip, f.get("players", 0)])) + session.status
			if sig != _found_sig:
				_found_sig = sig
				_render()


func go_back() -> void:
	if not step_back():
		back.emit()


func step_back() -> bool:
	if page == "home":
		return false
	if _live():
		session.leave()
	_note = ""
	show_page("home")
	return true


func show_page(id: String) -> void:
	page = id
	if _scroll != null:
		_scroll.scroll_vertical = 0
	_render()


func _page_title() -> String:
	match page:
		"quick": return "Quick Match"
		"create": return "Create Room"
		"join": return "Join Room"
		"wifi": return "Local Wi-Fi"
		"room": return "Race Room"
		_: return "Online"


func _update_header() -> void:
	if _title != null:
		_title.text = _page_title()
	if _status_pill == null or _status_lbl == null:
		return
	var text := "Offline"
	var bg := UiTheme.PANEL_DARK
	if session != null:
		if _note != "":
			text = "Connection Error"
			bg = UiTheme.RED_TEXT
		elif _live():
			text = "In Room • Wi-Fi" if session.kind != "net" else "Connected • Online"
			bg = UiTheme.GREEN
		elif session.busy or session.status != "":
			text = session.status if session.status != "" else "Connecting..."
			bg = UiTheme.YELLOW
		elif page == "wifi":
			text = "Local Wi-Fi"
			bg = UiTheme.BLUE
		else:
			text = "Online Ready"
			bg = UiTheme.GREEN
	_status_lbl.text = text
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(14)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	_status_pill.add_theme_stylebox_override("panel", sb)


func _render() -> void:
	_update_header()
	for box: Control in [_col, _foot]:
		for ch in box.get_children():
			box.remove_child(ch)
			ch.queue_free()
	if session != null and page == "wifi" and not _live():
		session.listen_for_rooms()
	elif session != null and (page != "wifi" or _live()):
		session.stop_listening()
	_push_settings()
	if _note != "":
		_col.add_child(_error_banner(_note))
	if _live():
		_lobby()
	else:
		match page:
			"quick": _quick_match_page()
			"create": _create_room_page()
			"join": _join_room_page()
			"wifi": _wifi_page()
			_: _home()
	UiTheme.finalize(_body)


# --- Home: 4 clear, thumb-friendly landscape choices --------------------------------------------------------------

func _home() -> void:
	var split := HBoxContainer.new()
	split.add_theme_constant_override("separation", 20)
	_col.add_child(split)

	var grid := GridContainer.new()
	grid.name = "HomeGrid"
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 20)
	grid.add_theme_constant_override("v_separation", 20)
	split.add_child(grid)
	grid.add_child(_home_card("QuickMatch", "Quick Match", "Jump straight into an online race", "flag", "green", func() -> void:
		internet = true
		_note = ""
		show_page("quick")
		if session != null and not session.busy:
			session.quick_match(MODES[mini(mode, 1)])))
	grid.add_child(_home_card("CreateRoom", "Create Room", "Pick a route and invite friends with a code", "star", "blue", func() -> void:
		internet = true
		_note = ""
		show_page("create")))
	grid.add_child(_home_card("JoinRoomBtn", "Join Room", "Enter a 5-letter room code to join", "net", "blue", func() -> void:
		internet = true
		_note = ""
		show_page("join")))
	grid.add_child(_home_card("LocalWifi", "Local Wi-Fi", "Race friends on the same Wi-Fi or hotspot", "redo", "slate", func() -> void:
		internet = false
		_note = ""
		show_page("wifi")))

	if _chat_open:
		var drawer := SocialChatDrawer.new()
		drawer.mode = "social"
		drawer.custom_minimum_size = Vector2(680, 480)
		drawer.join_room_requested.connect(func(code: String) -> void:
			internet = true
			_note = ""
			if session != null:
				session.join_internet(code)
			_render())
		split.add_child(drawer)


func _home_card(node_name: String, title: String, sub: String, icon_name: String, tone: String, cb: Callable) -> Button:
	var b := UiWidgets.sign_button("", tone, "", 220)
	b.name = node_name
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(cb)
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 28)
	row.add_theme_constant_override("separation", 22)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(row)
	var ic := UiWidgets.icon_rect(icon_name, UiTheme.WHITE, 68)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(ic)
	var text_col := VBoxContainer.new()
	text_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_col.alignment = BoxContainer.ALIGNMENT_CENTER
	text_col.add_theme_constant_override("separation", 6)
	text_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(text_col)
	text_col.add_child(UiWidgets.label(title, 46, &"Heading", UiTheme.WHITE))
	var sl := _wrap(sub, 28, UiTheme.WHITE)
	sl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text_col.add_child(sl)
	return b


# --- Quick Match (loading / retry / mode select) ------------------------------------------------------------------

func _quick_match_page() -> void:
	var card := PanelContainer.new()
	card.name = "QuickMatchPanel"
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 20)
	card.add_child(col)
	col.add_child(_pick("QuickMode", MODE_NAMES, mini(mode, 1), func(i: int) -> void:
		_set_mode(i)
		_render()))
	var loading := session != null and (session.busy or session.status != "")
	if loading:
		col.add_child(UiWidgets.label(session.status if session.status != "" else "Finding a race...", 42, &"Heading", UiTheme.YELLOW))
		col.add_child(_wrap("Matching players in your tier. AI drivers fill any open seats.", 30, UiTheme.MUTED))
	elif session == null:
		col.add_child(_wrap("Connect to the internet to start Quick Match.", 32, UiTheme.MUTED))
	else:
		col.add_child(_wrap("Tap below to find an open online race right away.", 32))
	_col.add_child(card)
	if loading:
		_foot.add_child(_go_button("CancelQuick", "CANCEL", func() -> void:
			if session != null:
				session.leave()
			show_page("home")))
	else:
		var btn := _go_button("FindMatch", "FIND MATCH", func() -> void:
			_note = ""
			if session != null:
				session.quick_match(MODES[mini(mode, 1)])
			_render())
		btn.disabled = session == null or session.busy
		_foot.add_child(btn)


# --- Create Room (with live route Map Preview) --------------------------------------------------------------------

func _create_room_page() -> void:
	tier = Config.car(GameState.profile.active_car).tier
	var cols := _columns()
	var left := _route_preview_card(_current_route_spec(), int(room.laps), MODES[mini(mode, 1)], _weather_label())
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var right := _settings_card(true)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(left)
	cols.add_child(right)
	var busy := session != null and session.busy
	var open_btn := _go_button("OpenRoom", "CREATING ROOM..." if busy else "CREATE ROOM", _open_room)
	open_btn.disabled = session == null or busy
	_foot.add_child(open_btn)


# --- Join Room (online 5-char code) -------------------------------------------------------------------------------

func _join_room_page() -> void:
	var card := PanelContainer.new()
	card.name = "JoinCard"
	var cc := VBoxContainer.new()
	cc.add_theme_constant_override("separation", 18)
	card.add_child(cc)
	cc.add_child(UiWidgets.label("Enter Room Code", 44, &"Heading"))
	cc.add_child(_wrap("Ask the host for their 5-character room code.", 30, UiTheme.MUTED))
	var box := LineEdit.new()
	box.name = "CodeInput"
	box.max_length = 5
	box.placeholder_text = "ABCDE"
	box.text = _typed
	box.alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.custom_minimum_size = Vector2(0, 104)
	box.add_theme_font_size_override("font_size", UiTheme.fs(60))
	box.text_changed.connect(func(t: String) -> void: _typed = t.to_upper())
	cc.add_child(box)
	if session != null and (session.busy or session.status != ""):
		cc.add_child(_wrap((session.status if session.status != "" else "Connecting") + "...", 32, UiTheme.YELLOW))
	_col.add_child(card)
	var busy := session != null and session.busy
	var join_btn := _go_button("JoinRoom", "JOINING..." if busy else "JOIN ROOM", func() -> void:
		_typed = box.text.strip_edges().to_upper()
		_note = ""
		if _typed.length() < 4:
			_note = "Enter a valid room code first."
			_render()
			return
		if session != null:
			session.join_internet(_typed)
		_render())
	join_btn.disabled = session == null or busy
	_foot.add_child(join_btn)


# --- Local Wi-Fi (nearby rooms + 4-char code + host) --------------------------------------------------------------

func _wifi_page() -> void:
	var cols := _columns()
	var near := PanelContainer.new()
	near.name = "Nearby"
	near.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var nc := VBoxContainer.new()
	nc.add_theme_constant_override("separation", 14)
	near.add_child(nc)
	nc.add_child(UiWidgets.label("Rooms on Your Wi-Fi", 40, &"Heading"))
	var found: Array = session.found_rooms() if session != null else []
	if found.is_empty():
		nc.add_child(_wrap("No local rooms found yet. Make sure both phones are on the same Wi-Fi or hotspot.", 28, UiTheme.MUTED))
		var refresh := _secondary_button("RefreshWifi", "REFRESH", func() -> void:
			_note = ""
			if session != null:
				session.listen_for_rooms()
			_render())
		nc.add_child(refresh)
	else:
		for i in found.size():
			var f: Dictionary = found[i]
			var ip := str(f.ip)
			var text := "%s  •  %s  •  %d/%d" % [str(f.get("name", "Host")), "Sprint" if str(f.get("mode", "")) == "sprint" else "Circuit", int(f.get("players", 1)), int(f.get("max", 6))]
			nc.add_child(_go_button("Room_%d" % i, text, func() -> void:
				_note = ""
				session.join_ip(ip)
				_render()))

	var right := PanelContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var rc := VBoxContainer.new()
	rc.add_theme_constant_override("separation", 14)
	right.add_child(rc)
	rc.add_child(UiWidgets.label("Join by Wi-Fi Code", 40, &"Heading"))
	var box := LineEdit.new()
	box.name = "CodeInput"
	box.max_length = 4
	box.placeholder_text = "CODE"
	box.text = _typed.substr(0, 4)
	box.alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.custom_minimum_size = Vector2(0, 92)
	box.add_theme_font_size_override("font_size", UiTheme.fs(52))
	box.text_changed.connect(func(t: String) -> void: _typed = t.to_upper())
	rc.add_child(box)
	var join_btn := _secondary_button("JoinRoom", "JOIN BY CODE", func() -> void:
		_typed = box.text.strip_edges().to_upper()
		_note = ""
		if session != null:
			session.join_code(_typed)
		_render())
	join_btn.disabled = session == null
	rc.add_child(join_btn)
	cols.add_child(near)
	cols.add_child(right)

	var host_btn := _go_button("HostWifi", "HOST WI-FI ROOM", func() -> void:
		internet = false
		_open_room())
	host_btn.disabled = session == null
	_foot.add_child(host_btn)


# --- Live Room Lobby (players + car + PR + ready + route map preview + code with Copy) ----------------------------

func _lobby() -> void:
	var r := _lroom()
	var owner: bool = session.client.is_owner
	var phase := int(r.get("phase", 0))
	var cols := _columns()

	# Column 1: Live Route Map Preview (and host settings if owner)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 14)
	var spec := str(r.get("route", _current_route_spec()))
	var r_mode := str(r.get("mode", MODES[mini(mode, 1)]))
	var r_laps := int(r.get("laps", int(room.laps)))
	left.add_child(_route_preview_card(spec, r_laps, r_mode, _weather_label(r)))
	if owner and phase == 0:
		left.add_child(_settings_card(true))
	cols.add_child(left)

	# Column 2: Players (name, car, PR, parts, ping, ready/in-garage state + Performance-Gap Warning)
	var card := PanelContainer.new()
	card.name = "Players"
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var pc := VBoxContainer.new()
	pc.add_theme_constant_override("separation", 10)
	card.add_child(pc)
	var rows: Array = r.get("seats", [])
	var my_rtt := roundi(session.client.rtt_ms)
	var rtt_bars := "▂▄▆" if my_rtt < 80 else ("▂▄░" if my_rtt <= 160 else "▂░░")
	pc.add_child(UiWidgets.label("Players %d / %d  •  Ping %s %d ms" % [rows.size(), int(r.get("max", 6)), rtt_bars, my_rtt], 36, &"Heading"))

	# Detect Performance Gap against other human players
	var my_pr := NetSession.effective_pr(GameState.profile, Config.car(GameState.profile.active_car))
	var max_gap := 0.0
	var gap_who := ""
	var gap_parts := ""
	for row: Dictionary in rows:
		if int(row.seat) == session.client.seat:
			my_pr = float(row.get("pr", my_pr))
	for row: Dictionary in rows:
		if int(row.seat) == session.client.seat:
			continue
		var rpr := float(row.get("pr", Config.car(int(row.car)).performance_rating))
		var delta := rpr - my_pr
		if delta >= 20.0 and delta > max_gap:
			max_gap = delta
			gap_who = str(row.name)
			gap_parts = str(row.get("parts", "Upgraded"))
	if max_gap >= 20.0:
		var warn := PanelContainer.new()
		var wsb := StyleBoxFlat.new()
		wsb.bg_color = UiTheme.ALERT_GOLD
		wsb.border_color = UiTheme.YELLOW
		wsb.set_border_width_all(2)
		wsb.set_corner_radius_all(12)
		wsb.content_margin_left = 14
		wsb.content_margin_right = 14
		wsb.content_margin_top = 8
		wsb.content_margin_bottom = 8
		warn.add_theme_stylebox_override("panel", wsb)
		warn.add_child(_wrap("⚠ Performance Gap: %s has +%d PR (%s). Step out to Garage to upgrade or race stock spec." % [gap_who, roundi(max_gap), gap_parts], 28, UiTheme.WHITE))
		pc.add_child(warn)

	for row: Dictionary in rows:
		var car_s := Config.car(int(row.car))
		var pr_val := roundi(float(row.get("pr", car_s.performance_rating)))
		var parts_txt := str(row.get("parts", "Stock"))
		var p_rtt := int(row.get("rtt", 0))
		var p_bars := "▂▄▆" if p_rtt < 80 else ("▂▄░" if p_rtt <= 160 else "▂░░")
		var note := "In Garage" if bool(row.get("in_garage", false)) else ("Host" if bool(row.owner) else ("Ready" if bool(row.ready) else "Not Ready"))
		if bool(row.lost):
			note = "Lost signal"
		var mine: bool = int(row.seat) == session.client.seat
		var high_gap := not mine and float(pr_val) - my_pr >= 20.0
		var sub := "%s • PR %d%s • %s • %s %dms" % [car_s.display_name, pr_val, (" (+%d)" % roundi(float(pr_val) - my_pr)) if high_gap else "", parts_txt, p_bars, p_rtt]
		pc.add_child(_seat(str(row.name), sub, UiTheme.RED_TEXT if high_gap else (UiTheme.WHITE if mine else UiTheme.MUTED), note))
	for i in maxi(int(r.get("max", 6)) - rows.size(), 0):
		pc.add_child(_seat("AI Driver" if bool(r.get("ai", true)) else "Open Seat", "", UiTheme.MUTED, ""))
	cols.add_child(card)

	# Column 3: Room code + Copy + Minimize to Garage + Room Chat + Leave
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 12)
	var code_str := str(r.get("code", ""))
	var code_panel := PanelContainer.new()
	var cc := VBoxContainer.new()
	cc.add_theme_constant_override("separation", 8)
	code_panel.add_child(cc)
	var cl := UiWidgets.label("Room Code", 28, &"Muted")
	cl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cc.add_child(cl)
	cc.add_child(_code_boxes(code_str))
	var copy_btn := _secondary_button("CopyCode", "COPIED!" if _copied_t > 0.0 else "COPY CODE", func() -> void:
		if code_str != "":
			DisplayServer.clipboard_set(code_str)
			_copied_t = 2.0
			_render())
	copy_btn.disabled = code_str == ""
	cc.add_child(copy_btn)
	right.add_child(code_panel)

	# Mobile Legends-style Minimize to Garage (available while Not Ready in Phase.ROOM)
	var my_ready := false
	for row: Dictionary in rows:
		if int(row.seat) == session.client.seat:
			my_ready = bool(row.ready)
	var garage_btn := _secondary_button("GarageMinimize", "🔧 GARAGE (MINIMIZE)", func() -> void:
		if session != null:
			session.minimize_room()
			minimize_to_garage.emit())
	garage_btn.disabled = phase != 0 or (my_ready and not owner)
	right.add_child(garage_btn)

	var room_drawer := SocialChatDrawer.new()
	room_drawer.mode = "room"
	room_drawer.custom_minimum_size = Vector2(0, 290)
	right.add_child(room_drawer)

	right.add_child(_secondary_button("Leave", "LEAVE ROOM", func() -> void:
		session.leave()
		show_page("home")))
	cols.add_child(right)

	# Single primary action in footer
	var all_ready := rows.all(func(x: Dictionary) -> bool: return bool(x.ready))
	if owner:
		if phase == 4:
			_foot.add_child(_go_button("Rematch", "REMATCH", func() -> void: session.client.send_rematch()))
		else:
			var start := _go_button("Start", "START RACE", func() -> void: session.client.send_start())
			start.disabled = not all_ready or phase != 0
			_foot.add_child(start)
	else:
		var me: Dictionary = {}
		for row: Dictionary in rows:
			if int(row.seat) == session.client.seat:
				me = row
		var on := bool(me.get("ready", false))
		_foot.add_child(_go_button("Ready", "NOT READY" if on else "READY UP", func() -> void: session.client.send_ready(not on)))


# --- Route Map Preview (reuses existing LocationMap!) -------------------------------------------------------------

func _route_preview_card(spec: String, laps: int, r_mode: String, weather_txt: String) -> Control:
	var card := PanelContainer.new()
	card.name = "RoutePreview"
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	card.add_child(col)
	var info := _route_info(spec)
	var lmap := LocationMap.new()
	lmap.name = "OnlineMapPreview"
	lmap.named = false
	lmap.turn_tall = true
	lmap.margin = 28.0
	lmap.custom_minimum_size = Vector2(0, 340)
	lmap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lmap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	if not info.is_empty():
		lmap.show_map(info.def)
		lmap.show_route(info.rdef.get("points_px", []), bool(info.rdef.get("closed", r_mode != "sprint")))
	var frame_box := PanelContainer.new()
	frame_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	frame_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var fsb := StyleBoxFlat.new()
	fsb.bg_color = UiTheme.INK
	fsb.set_corner_radius_all(12)
	fsb.set_content_margin_all(0)
	frame_box.add_theme_stylebox_override("panel", fsb)
	frame_box.add_child(lmap)
	col.add_child(frame_box)
	var map_name := str(info.def.name) if not info.is_empty() else spec
	var route_name := str(info.rdef.name) if not info.is_empty() else ""
	col.add_child(UiWidgets.label("%s — %s" % [map_name, route_name] if route_name != "" else map_name, 34, &"Heading"))
	var type_txt := "Sprint" if r_mode == "sprint" else "Circuit"
	var dist_km := _route_distance_km(info)
	var dist_txt := ("%.1f km" % dist_km) if r_mode == "sprint" else ("%d laps • %.1f km" % [laps, dist_km * laps])
	var surf_txt := _surface_label(info)
	var meta := UiWidgets.label("%s  •  %s  •  %s  •  %s" % [type_txt, dist_txt, surf_txt, weather_txt], 26, &"Muted")
	meta.name = "RouteMeta"
	meta.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(meta)
	return card


static func _route_info(spec: String) -> Dictionary:
	for r: Dictionary in MapPack.all_routes():
		if "%s:%s" % [r.map, r.route] == spec:
			return r
	var all := MapPack.all_routes()
	return all[0] if not all.is_empty() else {}


static func _route_distance_km(info: Dictionary) -> float:
	if info.is_empty():
		return 3.0
	var pts: Array = info.rdef.get("points_px", [])
	var scale := float(info.def.get("meters_per_px", 1.0))
	if pts.size() < 2:
		return 3.0
	var total := 0.0
	for i in pts.size() - 1:
		total += Vector2(float(pts[i][0]), float(pts[i][1])).distance_to(Vector2(float(pts[i + 1][0]), float(pts[i + 1][1]))) * scale
	if bool(info.rdef.get("closed", false)):
		total += Vector2(float(pts[-1][0]), float(pts[-1][1])).distance_to(Vector2(float(pts[0][0]), float(pts[0][1]))) * scale
	return maxf(total / 1000.0, 0.5)


static func _surface_label(info: Dictionary) -> String:
	if info.is_empty():
		return "Asphalt"
	var s := str(info.rdef.get("road", info.def.get("road_surface", "asphalt"))).capitalize()
	return s if s != "" else "Asphalt"


static func _weather_label(r: Dictionary = {}) -> String:
	var w := str(r.get("weather", ""))
	if w != "":
		return w.capitalize()
	return "Dynamic Weather"


# --- Settings & helpers -------------------------------------------------------------------------------------------

func _set_mode(i: int) -> void:
	mode = clampi(i, 0, MODES.size() - 1)
	room.route = 0


func _live() -> bool:
	return session != null and session.in_room()


func _lroom() -> Dictionary:
	return session.client.room if _live() else {}


func _current_route_spec() -> String:
	return _spec_of(int(room.route))


func _spec_of(i: int) -> String:
	var routes := routes_for(MODES[mini(mode, 1)], tier)
	var r: Dictionary = routes[posmod(i, routes.size())]
	return "%s:%s" % [r.map, r.route]


func _push_settings() -> void:
	if not _live() or not session.client.is_owner or int(_lroom().get("phase", 0)) != 0:
		return
	var want := {"mode": MODES[mini(mode, 1)], "route": _spec_of(int(room.route)), "laps": int(room.laps), "contact": bool(room.contact), "ai": bool(room.ai), "own_parts": bool(room.own_parts)}
	var have := _lroom()
	for k: String in want:
		if have.get(k) != want[k]:
			session.client.send_settings(want)
			return


func _open_room() -> void:
	tier = Config.car(GameState.profile.active_car).tier
	_note = ""
	if session == null:
		return
	if internet:
		session.host_internet()
	elif session.host_room():
		_push_settings()
	_render()


func _settings_card(editable: bool) -> Control:
	var set_card := PanelContainer.new()
	set_card.name = "RaceSettings"
	var sc := VBoxContainer.new()
	sc.add_theme_constant_override("separation", 14)
	set_card.add_child(sc)
	sc.add_child(UiWidgets.label("Race Setup", 38, &"Heading"))
	if not editable:
		return set_card
	sc.add_child(_pick("RoomMode", MODE_NAMES, mini(mode, 1), func(i: int) -> void:
		_set_mode(i)
		_render()))
	var routes := routes_for(MODES[mini(mode, 1)], tier)
	room.route = posmod(int(room.route), routes.size())
	sc.add_child(_stepper("Route", str(routes[room.route].rdef.name), func(d: int) -> void: room.route = int(room.route) + d))
	if mini(mode, 1) == 0:
		sc.add_child(_stepper("Laps", str(int(room.laps)), func(d: int) -> void: room.laps = clampi(int(room.laps) + d, 1, 5)))
	sc.add_child(_switch("Contact", "Cars can bump each other", "contact"))
	sc.add_child(_switch("Fill with AI", "AI drivers take open seats", "ai"))
	return set_card


static func routes_for(m: String, t: String) -> Array:
	var want := "sprint" if m == "sprint" else "circuit"
	var order: Array = Config.tiers.order
	return MapPack.all_routes().filter(func(r: Dictionary) -> bool:
		return r.rdef.mode == want and order.find(t) >= order.find(r.rdef.tiers[0]) and order.find(t) <= order.find(r.rdef.tiers[1]))


func _seat(who: String, car: String, ink: Color, note: String) -> Control:
	var pc := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = UiTheme.CARD2 if note != "" else UiTheme.PANEL_DARK
	sb.set_corner_radius_all(UiTheme.RADIUS)
	sb.content_margin_left = 20
	sb.content_margin_right = 20
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
	pc.add_theme_stylebox_override("panel", sb)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	pc.add_child(row)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 2)
	row.add_child(v)
	var l := UiWidgets.label(who, 30, &"Bold", ink)
	l.clip_text = true
	v.add_child(l)
	if car != "":
		var c_lbl := UiWidgets.label(car, 24, &"Muted")
		c_lbl.clip_text = true
		v.add_child(c_lbl)
	if note != "":
		var col := UiTheme.GREEN if note == "Ready" or note == "Host" else UiTheme.YELLOW
		row.add_child(UiWidgets.label(note, 26, &"Bold", col))
	return pc


func _code_boxes(text: String) -> Control:
	var row := HBoxContainer.new()
	row.name = "Code"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	for i in maxi(4, text.length()):
		var pc := PanelContainer.new()
		pc.custom_minimum_size = Vector2(78, 92)
		var sb := StyleBoxFlat.new()
		sb.bg_color = UiTheme.PANEL_DARK
		sb.border_color = UiTheme.LINE
		sb.set_border_width_all(3)
		sb.set_corner_radius_all(UiTheme.RADIUS)
		pc.add_theme_stylebox_override("panel", sb)
		var l := UiWidgets.label(text[i] if i < text.length() else "-", 56, &"Heading", UiTheme.WHITE if i < text.length() else UiTheme.MUTED)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		pc.add_child(l)
		row.add_child(pc)
	return row


func _error_banner(text: String) -> Control:
	var card := UiWidgets.panel(UiTheme.RED_TEXT)
	card.name = "ErrorState"
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	card.add_child(row)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 4)
	row.add_child(col)
	col.add_child(UiWidgets.label("Connection Issue", 34, &"Heading", UiTheme.RED_TEXT))
	col.add_child(_wrap(text, 26))
	var retry := _secondary_button("RetryBtn", "RETRY", func() -> void:
		_note = ""
		match page:
			"quick":
				if session != null:
					session.quick_match(MODES[mini(mode, 1)])
			"create":
				_open_room()
			"join":
				if session != null and _typed != "":
					session.join_internet(_typed)
			"wifi":
				if session != null:
					session.listen_for_rooms()
		_render())
	row.add_child(retry)
	return card


func _columns() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	_col.add_child(row)
	return row


func _tiers() -> Array:
	return (Config.tiers.order as Array).filter(func(t: String) -> bool: return Campaign.tier_open(GameState.profile, t, Config.tiers))


func _go_button(node_name: String, text: String, cb: Callable) -> Button:
	var b := UiWidgets.button(text, "primary", UiTheme.BTN_PRIMARY, 34)
	b.name = node_name
	b.pressed.connect(cb)
	return b


func _secondary_button(node_name: String, text: String, cb: Callable) -> Button:
	var b := UiWidgets.button(text, "secondary", 78, 28)
	b.name = node_name
	b.pressed.connect(cb)
	return b


func _pick(node_name: String, options: Array, at: int, cb: Callable) -> Control:
	var s := UiWidgets.segmented(options, at, cb)
	s.name = node_name
	return s


func _wrap(text: String, font: int, ink: Variant = null) -> Label:
	var l := UiWidgets.label(text, font, &"", ink)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


func _stepper(title: String, value: String, change: Callable) -> Control:
	var row := HBoxContainer.new()
	row.name = "Step" + title
	row.add_theme_constant_override("separation", 12)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 0)
	row.add_child(col)
	col.add_child(UiWidgets.label(title, 24, &"Muted"))
	var vl := _wrap(value, 30)
	vl.theme_type_variation = &"Heading"
	col.add_child(vl)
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
	row.add_theme_constant_override("separation", 12)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 0)
	row.add_child(col)
	col.add_child(UiWidgets.label(title, 28, &"Bold"))
	var l := UiWidgets.label(text, 24, &"Muted")
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(l)
	var t := UiWidgets.toggle(bool(room[key]), func(on: bool) -> void:
		room[key] = on
		_push_settings())
	t.tooltip_text = title
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(t)
	return row
