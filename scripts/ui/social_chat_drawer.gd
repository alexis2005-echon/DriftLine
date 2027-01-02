class_name SocialChatDrawer
extends PanelContainer
## Embeddable Public Chat (20s slowmode + in-game emojis), Private DMs, and Alerts panel for OnlineScreen.
## Also supports Room Chat mode when embedded on the Race Room page. Zero literal colours (UiTheme only).

signal join_room_requested(code: String)

var mode := "social"      # "social" (Public | DMs | Alerts) | "room"
var _tab := "public"      # "public" | "dms" | "alerts"
var _dm_target_id := ""
var _dm_target_name := ""
var _emoji_open := false
var _selected_player: Dictionary = {}

var _tabs_row: HBoxContainer
var _feed: VBoxContainer
var _scroll: ScrollContainer
var _emoji_tray: HFlowContainer
var _input: LineEdit
var _send_btn: Button
var _err_lbl: Label
var _action_bar: HBoxContainer


func _ready() -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = UiTheme.SLOT
	sb.border_color = UiTheme.LINE
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(16)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
	add_theme_stylebox_override("panel", sb)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	add_child(col)

	_tabs_row = HBoxContainer.new()
	_tabs_row.add_theme_constant_override("separation", 8)
	col.add_child(_tabs_row)

	_action_bar = HBoxContainer.new()
	_action_bar.add_theme_constant_override("separation", 8)
	_action_bar.visible = false
	col.add_child(_action_bar)

	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	UiWidgets.prepare_scroll(_scroll)
	col.add_child(_scroll)

	_feed = VBoxContainer.new()
	_feed.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_feed.add_theme_constant_override("separation", 8)
	_scroll.add_child(_feed)

	_err_lbl = UiWidgets.label("", 30, &"Bold", UiTheme.RED_TEXT)
	_err_lbl.visible = false
	col.add_child(_err_lbl)

	_emoji_tray = HFlowContainer.new()
	_emoji_tray.add_theme_constant_override("h_separation", 8)
	_emoji_tray.add_theme_constant_override("v_separation", 8)
	_emoji_tray.visible = false
	for e: Dictionary in SocialText.emoji_list():
		var code := str(e.get("code", ""))
		var b := UiWidgets.button("%s %s" % [str(e.get("glyph", "")), code], "secondary", 62, 30)
		b.custom_minimum_size = Vector2(0, 62)
		b.pressed.connect(func() -> void:
			_input.text = (_input.text + " " + code).strip_edges() + " "
			_input.grab_focus())
		_emoji_tray.add_child(b)
	col.add_child(_emoji_tray)

	var in_row := HBoxContainer.new()
	in_row.add_theme_constant_override("separation", 8)
	var emj_toggle := UiWidgets.button("😀", "secondary", 74, 32)
	emj_toggle.custom_minimum_size = Vector2(82, 74)
	emj_toggle.pressed.connect(func() -> void:
		_emoji_open = not _emoji_open
		_emoji_tray.visible = _emoji_open)
	in_row.add_child(emj_toggle)

	_input = LineEdit.new()
	_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_input.custom_minimum_size = Vector2(0, 74)
	_input.max_length = 140
	_input.text_submitted.connect(func(_t: String) -> void: _send())
	in_row.add_child(_input)

	_send_btn = UiWidgets.button("Send", "primary", 74, 30)
	_send_btn.custom_minimum_size = Vector2(140, 74)
	_send_btn.pressed.connect(_send)
	in_row.add_child(_send_btn)
	col.add_child(in_row)

	if NetSocial.current != null:
		NetSocial.current.state_changed.connect(refresh)
		NetSocial.current.error_text.connect(_on_social_err)
	if NetSession.current != null:
		NetSession.current.chat_received.connect(func(_m: Dictionary) -> void: refresh())
	refresh()


func _exit_tree() -> void:
	if NetSocial.current != null:
		if NetSocial.current.state_changed.is_connected(refresh):
			NetSocial.current.state_changed.disconnect(refresh)
		if NetSocial.current.error_text.is_connected(_on_social_err):
			NetSocial.current.error_text.disconnect(_on_social_err)


func _process(_dt: float) -> void:
	if mode == "social" and _tab == "public" and NetSocial.current != null:
		var rem := NetSocial.current.public_cooldown_left_s()
		if rem > 0:
			_send_btn.disabled = true
			_send_btn.text = "%ds" % rem
		else:
			_send_btn.disabled = false
			_send_btn.text = "Send"
	elif mode == "social" and _tab == "alerts":
		_send_btn.disabled = true
		_send_btn.text = "—"
	else:
		_send_btn.disabled = false
		_send_btn.text = "Send"


func _on_social_err(_scope: String, text: String) -> void:
	if _err_lbl != null:
		_err_lbl.text = text
		_err_lbl.visible = text != ""


func refresh() -> void:
	if not is_inside_tree():
		return
	for c in _tabs_row.get_children():
		c.queue_free()
	if mode == "room":
		_tabs_row.add_child(UiWidgets.label("ROOM CHAT (2s limit • Emojis enabled)", 30, &"Bold", UiTheme.YELLOW))
		_input.placeholder_text = "Message room…"
		_input.editable = true
	else:
		var dm_n := NetSocial.current.unread_dms if NetSocial.current != null else 0
		var al_n := NetSocial.current.alerts.size() if NetSocial.current != null else 0
		_add_tab("Public (20s)", "public")
		_add_tab("DMs (%d)" % dm_n if dm_n > 0 else "DMs", "dms")
		_add_tab("Alerts (%d)" % al_n if al_n > 0 else "Alerts", "alerts")
		_input.editable = _tab != "alerts"
		if _tab == "public":
			_input.placeholder_text = "Public chat (1 msg / 20s)…"
		elif _tab == "dms":
			_input.placeholder_text = ("DM %s…" % _dm_target_name) if _dm_target_id != "" else "Tap a player to DM…"
		else:
			_input.placeholder_text = "Notifications & invites"

	for c in _feed.get_children():
		c.queue_free()

	if mode == "room":
		var msgs: Array = NetSession.current.room_chat if NetSession.current != null else []
		if msgs.is_empty():
			_feed.add_child(UiWidgets.label("No room messages yet. Say hi!", 30, &"Regular", UiTheme.MUTED))
		for m: Dictionary in msgs:
			_add_chat_row(str(m.get("name", "Driver")), str(m.get("text", "")), str(m.get("pid", "")))
	elif _tab == "public":
		var hist: Array = NetSocial.current.public_history if NetSocial.current != null else []
		if hist.is_empty():
			_feed.add_child(UiWidgets.label("Connecting to Global Chat…", 30, &"Regular", UiTheme.MUTED))
		for m: Dictionary in hist:
			var who := "%s#%s" % [str(m.get("name", "Driver")), str(m.get("tag", "0000"))]
			_add_chat_row(who, str(m.get("text", "")), str(m.get("from", "")))
	elif _tab == "dms":
		_render_dms()
	else:
		_render_alerts()


func _add_tab(lbl: String, id: String) -> void:
	var active := _tab == id
	var b := UiWidgets.button(lbl, "primary" if active else "secondary", 68, 30)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size = Vector2(0, 68)
	b.pressed.connect(func() -> void:
		_tab = id
		_action_bar.visible = false
		_err_lbl.visible = false
		refresh())
	_tabs_row.add_child(b)


func _add_chat_row(who: String, text: String, pid: String) -> void:
	var box := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = UiTheme.CARD
	sb.set_corner_radius_all(12)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	box.add_theme_stylebox_override("panel", sb)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
	box.add_child(col)

	var head := HBoxContainer.new()
	var name_btn := Button.new()
	name_btn.text = who
	name_btn.flat = true
	name_btn.add_theme_color_override("font_color", UiTheme.YELLOW)
	name_btn.add_theme_font_size_override("font_size", UiTheme.fs(30))
	if pid != "" and (NetSocial.current == null or pid != str(NetSocial.current.me.get("id", ""))):
		name_btn.pressed.connect(func() -> void: _show_player_actions(pid, who, text))
	head.add_child(name_btn)
	col.add_child(head)

	var rtl := RichTextLabel.new()
	rtl.bbcode_enabled = true
	rtl.fit_content = true
	rtl.scroll_active = false
	rtl.add_theme_font_size_override("normal_font_size", UiTheme.fs(30))
	rtl.add_theme_color_override("default_color", UiTheme.WHITE)
	rtl.text = SocialText.to_bbcode(text)
	col.add_child(rtl)
	_feed.add_child(box)


func _show_player_actions(pid: String, who: String, sample: String) -> void:
	_selected_player = {"id": pid, "name": who, "sample": sample}
	for c in _action_bar.get_children():
		c.queue_free()
	_action_bar.visible = true
	_action_bar.add_child(UiWidgets.label(who, 30, &"Bold", UiTheme.YELLOW))
	var dm_b := UiWidgets.button("DM", "primary", 62, 30)
	dm_b.custom_minimum_size = Vector2(96, 62)
	dm_b.pressed.connect(func() -> void:
		_dm_target_id = pid
		_dm_target_name = who
		_tab = "dms"
		_action_bar.visible = false
		if NetSocial.current != null:
			NetSocial.current.open_thread(pid)
		refresh())
	_action_bar.add_child(dm_b)

	if NetSession.current != null and NetSession.current.client != null and NetSession.current.client.phase == NetClient.Phase.ROOM:
		var inv_b := UiWidgets.button("Invite", "sel", 62, 30)
		inv_b.custom_minimum_size = Vector2(120, 62)
		inv_b.pressed.connect(func() -> void:
			var rm := NetSession.current.client.room
			if NetSocial.current != null:
				NetSocial.current.send_invite(pid, str(rm.get("code", "")), str(rm.get("tier", "F")), str(rm.get("mode", "circuit")))
			_action_bar.visible = false)
		_action_bar.add_child(inv_b)

	var blk_b := UiWidgets.button("Block", "danger", 62, 30)
	blk_b.custom_minimum_size = Vector2(110, 62)
	blk_b.pressed.connect(func() -> void:
		if NetSocial.current != null:
			NetSocial.current.block_player(pid)
		_action_bar.visible = false)
	_action_bar.add_child(blk_b)

	var rep_b := UiWidgets.button("Report", "secondary", 62, 30)
	rep_b.custom_minimum_size = Vector2(120, 62)
	rep_b.pressed.connect(func() -> void:
		if NetSocial.current != null:
			NetSocial.current.report_player(pid, "chat", sample)
		_action_bar.visible = false)
	_action_bar.add_child(rep_b)


func _render_dms() -> void:
	if NetSocial.current == null:
		return
	if _dm_target_id != "":
		var top := HBoxContainer.new()
		var back_b := UiWidgets.button("◀ Inbox", "secondary", 64, 30)
		back_b.custom_minimum_size = Vector2(150, 64)
		back_b.pressed.connect(func() -> void:
			_dm_target_id = ""
			refresh())
		top.add_child(back_b)
		top.add_child(UiWidgets.label("DM: " + _dm_target_name, 30, &"Bold", UiTheme.YELLOW))
		_feed.add_child(top)
		var msgs: Array = NetSocial.current.threads.get(_dm_target_id, [])
		var my_id := str(NetSocial.current.me.get("id", ""))
		for m: Dictionary in msgs:
			var sender := str(m.get("sender_id", m.get("from", "")))
			var who := "You" if sender == my_id else _dm_target_name
			_add_chat_row(who, str(m.get("body", m.get("text", ""))), "")
		return

	if NetSocial.current.inbox.is_empty():
		_feed.add_child(UiWidgets.label("No private messages yet. Tap any player in Public Chat to DM them.", 30, &"Regular", UiTheme.MUTED))
		return
	for th: Dictionary in NetSocial.current.inbox:
		var other: Dictionary = th.get("other", {})
		var oid := str(other.get("id", ""))
		var oname := "%s#%s" % [str(other.get("name", "Driver")), str(other.get("tag", "0000"))]
		var unread := int(th.get("unread", 0))
		var lbl := "%s%s — %s" % [oname, (" (%d)" % unread) if unread > 0 else "", str(th.get("last_body", "")).left(36)]
		var b := UiWidgets.button(lbl, "primary" if unread > 0 else "secondary", 76, 30)
		b.custom_minimum_size = Vector2(0, 76)
		b.pressed.connect(func() -> void:
			_dm_target_id = oid
			_dm_target_name = oname
			NetSocial.current.open_thread(oid)
			refresh())
		_feed.add_child(b)


func _render_alerts() -> void:
	if NetSocial.current == null or NetSocial.current.alerts.is_empty():
		_feed.add_child(UiWidgets.label("No notifications yet.", 30, &"Regular", UiTheme.MUTED))
		return
	for al: Dictionary in NetSocial.current.alerts:
		var kind := str(al.get("kind", ""))
		var d: Dictionary = al.get("data", {})
		var who := "%s#%s" % [str(d.get("name", "Driver")), str(d.get("tag", "0000"))]
		if kind == "invite":
			var code := str(d.get("code", ""))
			var b := UiWidgets.button("🏁 Invite from %s • Room %s (Tap to Join)" % [who, code], "primary", 78, 30)
			b.custom_minimum_size = Vector2(0, 78)
			b.pressed.connect(func() -> void: join_room_requested.emit(code))
			_feed.add_child(b)
		else:
			_add_chat_row("🔔 " + who, str(d.get("text", "")), str(d.get("from", "")))


func _send() -> void:
	var txt := _input.text.strip_edges()
	if txt == "":
		return
	_err_lbl.visible = false
	if mode == "room":
		if NetSession.current != null and NetSession.current.client != null:
			NetSession.current.client.send_chat(txt)
	elif _tab == "public" and NetSocial.current != null:
		NetSocial.current.send_public(txt)
	elif _tab == "dms" and _dm_target_id != "" and NetSocial.current != null:
		NetSocial.current.send_dm(_dm_target_id, txt)
	_input.text = ""
	_emoji_open = false
	_emoji_tray.visible = false
