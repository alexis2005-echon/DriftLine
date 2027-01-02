class_name OnlineOverlays
extends CanvasLayer
## Global top-level overlay hosted by main.gd:
## 1) Mobile Legends-style Floating Lobby Pill when a Not-Ready player minimizes their Room to visit Garage/Shop.
## 2) In-Game Notification Toast banner (DMs, Room Invites with 1-tap Join, @mentions) — suppressed while racing!

signal return_to_room
signal join_invite(code: String)
signal open_online_chat

var suppress_toasts := false

var _lobby_pill: PanelContainer
var _lobby_lbl: Label
var _toast: PanelContainer
var _toast_title: Label
var _toast_body: Label
var _toast_cta: Button
var _toast_left := 0.0
var _toast_action: Callable = Callable()
var _queued: Array[Dictionary] = []


func _ready() -> void:
	layer = 60
	_build_lobby_pill()
	_build_toast()
	UiTheme.setup(_lobby_pill)
	UiTheme.setup(_toast)


func _build_lobby_pill() -> void:
	_lobby_pill = PanelContainer.new()
	_lobby_pill.visible = false
	var sb := StyleBoxFlat.new()
	sb.bg_color = UiTheme.PANEL_DARK
	sb.border_color = UiTheme.YELLOW
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(24)
	sb.content_margin_left = 18
	sb.content_margin_right = 12
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	_lobby_pill.add_theme_stylebox_override("panel", sb)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	_lobby_lbl = UiWidgets.label("● ROOM • IN GARAGE", 30, &"Bold", UiTheme.WHITE)
	row.add_child(_lobby_lbl)
	var ret := UiWidgets.button("Return", "primary", 66, 30)
	ret.custom_minimum_size = Vector2(150, 66)
	ret.pressed.connect(func() -> void: return_to_room.emit())
	row.add_child(ret)
	_lobby_pill.add_child(row)
	add_child(_lobby_pill)


func _build_toast() -> void:
	_toast = PanelContainer.new()
	_toast.visible = false
	var sb := StyleBoxFlat.new()
	sb.bg_color = UiTheme.PANEL_DARK
	sb.border_color = UiTheme.YELLOW
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(18)
	sb.content_margin_left = 20
	sb.content_margin_right = 14
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
	_toast.add_theme_stylebox_override("panel", sb)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
	_toast_title = UiWidgets.label("", 30, &"Bold", UiTheme.YELLOW)
	_toast_body = UiWidgets.label("", 30, &"Regular", UiTheme.WHITE)
	col.add_child(_toast_title)
	col.add_child(_toast_body)
	row.add_child(col)

	_toast_cta = UiWidgets.button("Open", "primary", 66, 30)
	_toast_cta.custom_minimum_size = Vector2(140, 66)
	_toast_cta.pressed.connect(func() -> void:
		_toast.visible = false
		_toast_left = 0.0
		if _toast_action.is_valid():
			_toast_action.call())
	row.add_child(_toast_cta)
	_toast.add_child(row)
	add_child(_toast)


func update_lobby_pill(session: NetSession) -> void:
	if _lobby_pill == null:
		return
	var show := session != null and session.minimized and session.client != null and session.client.phase == NetClient.Phase.ROOM
	_lobby_pill.visible = show
	if not show:
		return
	var rm := session.client.room
	var seats: Array = rm.get("seats", [])
	_lobby_lbl.text = "● ROOM %s • %d/%d • IN GARAGE" % [str(rm.get("code", "")), seats.size(), int(rm.get("max", 6))]
	var inset := SafeArea.insets(get_viewport())
	var vw := get_viewport().get_visible_rect().size.x
	_lobby_pill.reset_size()
	_lobby_pill.position = Vector2(vw - inset.z - _lobby_pill.size.x - 24.0, inset.y + 18.0)


func set_racing(in_race: bool) -> void:
	suppress_toasts = in_race
	if in_race:
		_toast.visible = false
		_toast_left = 0.0
	elif not _queued.is_empty():
		var count := _queued.size()
		var last: Dictionary = _queued.back()
		_queued.clear()
		if count == 1:
			notify(str(last.kind), last.data)
		else:
			_show_banner("🔔 %d New Notifications" % count, "You received DMs or invites while racing.", "View", func() -> void: open_online_chat.emit())


func notify(kind: String, d: Dictionary) -> void:
	if not bool(Prefs.get_s("social_toasts")):
		return
	if suppress_toasts:
		_queued.append({"kind": kind, "data": d})
		return
	var who := "%s#%s" % [str(d.get("name", "Driver")), str(d.get("tag", "0000"))]
	if kind == "invite":
		var code := str(d.get("code", ""))
		_show_banner("🏁 Room Invite • " + who, "Tier %s • Room %s" % [str(d.get("tier", "F")), code], "Join", func() -> void: join_invite.emit(code))
	elif kind == "mention":
		_show_banner("💬 Mention from " + who, str(d.get("text", "")).left(52), "Open", func() -> void: open_online_chat.emit())
	else:
		_show_banner("💬 DM from " + who, str(d.get("text", "")).left(52), "Reply", func() -> void: open_online_chat.emit())
	if bool(Prefs.get_s("social_sfx")):
		AudioManager.sfx("roulette_tick", 1.25)


func _show_banner(title: String, body: String, cta: String, action: Callable) -> void:
	_toast_title.text = title
	_toast_body.text = body
	_toast_cta.text = cta
	_toast_action = action
	_toast.visible = true
	_toast_left = 4.5
	var inset := SafeArea.insets(get_viewport())
	var vw := get_viewport().get_visible_rect().size.x
	_toast.reset_size()
	_toast.position = Vector2((vw - _toast.size.x) * 0.5, inset.y + 16.0)


func _process(dt: float) -> void:
	if _toast_left > 0.0:
		_toast_left = maxf(_toast_left - dt, 0.0)
		if _toast_left <= 0.0 and _toast != null:
			_toast.visible = false
