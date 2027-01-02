class_name NetSocial
extends Node
## Client for DriftLine's SocialHub Hibernatable DO (/ws/social) + D1 Profile / Avatar / DM / Block / Report HTTP APIs.
## Keeps 20s public slowmode countdown, DM inbox, unread count, and emits notification_in for ToastOverlay.

signal state_changed
signal public_message(msg: Dictionary)
signal dm_received(msg: Dictionary)
signal invite_received(inv: Dictionary)
signal notification_in(kind: String, data: Dictionary)
signal error_text(scope: String, text: String)

static var current: NetSocial

var cfg: Dictionary = JsonData.load_file("res://data/net.json")
var connected := false
var me: Dictionary = {}
var public_history: Array[Dictionary] = []
var inbox: Array[Dictionary] = []
var threads: Dictionary = {}       # other_id -> Array[Dictionary]
var alerts: Array[Dictionary] = []
var blocks: Array[String] = []
var unread_dms := 0
var public_cooldown_until_ms := 0

var _ws: WebSocketPeer
var _retry_at_ms := 0
var _want_connect := false
var _push_token := ""


func _enter_tree() -> void:
	current = self


func _ready() -> void:
	if not Engine.has_singleton("DriftlinePush"):
		return
	OS.request_permission("android.permission.POST_NOTIFICATIONS")
	var push := Engine.get_singleton("DriftlinePush")
	push.connect("token_received", register_push_token)
	push.call("fetchToken")


## Backgrounded: leave the SocialHub so the server sends a push instead. Resumed: join again if we were on.
func _notification(what: int) -> void:
	if not OS.has_feature("android"):
		return
	if what == NOTIFICATION_APPLICATION_PAUSED and _ws != null:
		_ws.close()
		_ws.poll()
		_ws = null
		connected = false
	elif what == NOTIFICATION_APPLICATION_RESUMED and _want_connect and _ws == null:
		_retry_at_ms = 0
		ensure_connected()


func _exit_tree() -> void:
	if current == self:
		current = null
	disconnect_social()


func server_ws_base() -> String:
	if NetSession.current != null:
		return NetSession.current.server_url().trim_suffix("/")
	return str(cfg.get("server_url", "")).trim_suffix("/")


func http_base() -> String:
	return server_ws_base().replace("wss://", "https://").replace("ws://", "http://")


func guest_pass() -> String:
	return str(GameState.profile.online.get("pass", ""))


func public_cooldown_left_s() -> int:
	var rem := public_cooldown_until_ms - Time.get_ticks_msec()
	return ceili(float(rem) / 1000.0) if rem > 0 else 0


## Ensures we have a guest pass, fetches /profile/me & /dm/inbox, and opens /ws/social.
func ensure_connected() -> void:
	_want_connect = true
	if server_ws_base() == "":
		return
	if guest_pass() == "":
		_fetch_guest_pass()
		return
	if _ws == null:
		_open_ws()
		refresh_me()
		refresh_inbox()


func disconnect_social() -> void:
	_want_connect = false
	if _ws != null:
		_ws.close()
		_ws = null
	connected = false


func _fetch_guest_pass() -> void:
	_http_json("POST", "/guest", {}, func(ok: bool, d: Dictionary) -> void:
		if not ok or str(d.get("pass", "")) == "":
			return
		GameState.profile.online["pass"] = str(d.pass)
		if d.has("profile") and d.profile is Dictionary:
			_apply_profile_dict(d.profile)
		GameState.save()
		if _want_connect:
			_open_ws()
			refresh_me()
			refresh_inbox())


func _open_ws() -> void:
	var p := guest_pass()
	if p == "" or server_ws_base() == "":
		return
	_ws = WebSocketPeer.new()
	var url := "%s/ws/social?pass=%s" % [server_ws_base(), p.uri_encode()]
	if _ws.connect_to_url(url) != OK:
		_ws = null
		_retry_at_ms = Time.get_ticks_msec() + 5000


func _process(_dt: float) -> void:
	if _ws == null:
		if _want_connect and _retry_at_ms > 0 and Time.get_ticks_msec() >= _retry_at_ms:
			_retry_at_ms = 0
			if guest_pass() != "":
				_open_ws()
		return
	_ws.poll()
	var st := _ws.get_ready_state()
	if st == WebSocketPeer.STATE_OPEN:
		if not connected:
			connected = true
			state_changed.emit()
		while _ws.get_available_packet_count() > 0:
			var raw := _ws.get_packet().get_string_from_utf8()
			_on_ws_json(raw)
	elif st == WebSocketPeer.STATE_CLOSED:
		var was := connected
		connected = false
		_ws = null
		if was:
			state_changed.emit()
		if _want_connect:
			_retry_at_ms = Time.get_ticks_msec() + 4000


func _on_ws_json(raw: String) -> void:
	var j := JSON.new()
	if j.parse(raw) != OK or not (j.data is Dictionary):
		return
	var d: Dictionary = j.data
	var t := str(d.get("t", ""))
	match t:
		"hello":
			_send_push_token()
			if d.has("me") and d.me is Dictionary:
				_apply_profile_dict(d.me)
			var retry := int(d.get("retry_ms", 0))
			if retry > 0:
				public_cooldown_until_ms = Time.get_ticks_msec() + retry
			public_history.clear()
			for h in d.get("history", []):
				if h is Dictionary:
					public_history.append(h)
			state_changed.emit()
		"pub":
			public_history.append(d)
			while public_history.size() > 50:
				public_history.pop_front()
			if str(d.get("from", "")) == str(me.get("id", "")):
				public_cooldown_until_ms = Time.get_ticks_msec() + 20000
			else:
				var my_handle := "%s#%s" % [str(me.get("name", "")), str(me.get("tag", ""))]
				if my_handle != "#" and str(d.get("text", "")).contains(my_handle):
					_push_alert("mention", d)
			public_message.emit(d)
			state_changed.emit()
		"dm":
			var from_id := str(d.get("from", ""))
			var to_id := str(d.get("to", ""))
			var my_id := str(me.get("id", ""))
			var other_id := to_id if from_id == my_id else from_id
			var list: Array = threads.get(other_id, [])
			list.append(d)
			threads[other_id] = list
			if from_id != my_id:
				unread_dms += 1
				_push_alert("dm", d)
			dm_received.emit(d)
			refresh_inbox()
			state_changed.emit()
		"invite":
			_push_alert("invite", d)
			invite_received.emit(d)
			state_changed.emit()
		"err":
			var scope := str(d.get("scope", ""))
			if scope == "pub" and str(d.get("code", "")) == "cooldown":
				public_cooldown_until_ms = Time.get_ticks_msec() + int(d.get("retry_ms", 20000))
			error_text.emit(scope, str(d.get("text", "Action failed.")))
			state_changed.emit()


func _push_alert(kind: String, d: Dictionary) -> void:
	alerts.push_front({"kind": kind, "data": d, "ts": Time.get_ticks_msec()})
	while alerts.size() > 30:
		alerts.pop_back()
	notification_in.emit(kind, d)


func _apply_profile_dict(p: Dictionary) -> void:
	me = p.duplicate(true)
	if str(p.get("name", "")) != "" and str(p.get("name", "")) != "Driver":
		GameState.profile.player_name = str(p.name)
	if str(p.get("tag", "")) != "":
		GameState.profile.online["tag"] = str(p.tag)
	if p.has("av") and p.av is Dictionary:
		GameState.profile.online["av"] = (p.av as Dictionary).duplicate()


# --- Sending over SocialHub WS ----------------------------------------------------------------------------------------

func send_public(text: String) -> void:
	if not connected or _ws == null:
		error_text.emit("pub", "Not connected to public chat.")
		return
	if public_cooldown_left_s() > 0:
		error_text.emit("pub", "Wait %ds before chatting again." % public_cooldown_left_s())
		return
	_ws.send_text(JSON.stringify({"t": "pub", "text": text.strip_edges().left(140)}))


func send_dm(to_id: String, text: String) -> void:
	if not connected or _ws == null:
		error_text.emit("dm", "Not connected to chat.")
		return
	_ws.send_text(JSON.stringify({"t": "dm", "to": to_id, "text": text.strip_edges().left(240)}))


func send_invite(to_id: String, code: String, tier: String, mode: String) -> void:
	if not connected or _ws == null:
		return
	_ws.send_text(JSON.stringify({"t": "invite", "to": to_id, "code": code, "tier": tier, "mode": mode}))


func _sync_ws_profile() -> void:
	if connected and _ws != null:
		_ws.send_text(JSON.stringify({"t": "profile_sync"}))


# --- D1 HTTP APIs -----------------------------------------------------------------------------------------------------

func refresh_me() -> void:
	_http_json("GET", "/profile/me", {}, func(ok: bool, d: Dictionary) -> void:
		if not ok:
			return
		_apply_profile_dict(d)
		unread_dms = int(d.get("unread_dms", unread_dms))
		GameState.save()
		state_changed.emit())


func refresh_inbox() -> void:
	_http_json("GET", "/dm/inbox", {}, func(ok: bool, d: Dictionary) -> void:
		if not ok:
			return
		inbox.clear()
		var total_unread := 0
		for t in d.get("threads", []):
			if t is Dictionary:
				inbox.append(t)
				total_unread += int((t as Dictionary).get("unread", 0))
		unread_dms = total_unread
		state_changed.emit())


func open_thread(other_id: String, done: Callable = Callable()) -> void:
	_http_json("GET", "/dm/thread/%s" % other_id, {}, func(ok: bool, d: Dictionary) -> void:
		if ok:
			var list: Array = []
			for m in d.get("messages", []):
				if m is Dictionary:
					list.append(m)
			threads[other_id] = list
			refresh_inbox()
			state_changed.emit()
		if done.is_valid():
			done.call(ok, d))


func update_name(new_name: String, done: Callable = Callable()) -> void:
	_http_json("POST", "/profile/name", {"name": new_name}, func(ok: bool, d: Dictionary) -> void:
		if ok and bool(d.get("ok", false)):
			GameState.profile.player_name = str(d.get("name", new_name))
			GameState.profile.online["tag"] = str(d.get("tag", GameState.profile.online.get("tag", "0000")))
			me["name"] = GameState.profile.player_name
			me["tag"] = GameState.profile.online["tag"]
			GameState.save()
			_sync_ws_profile()
			state_changed.emit()
		if done.is_valid():
			done.call(ok, d))


func set_preset_avatar(av_type: String, val: String, done: Callable = Callable()) -> void:
	_http_json("POST", "/profile/avatar", {"type": av_type, "val": val}, func(ok: bool, d: Dictionary) -> void:
		if ok and d.has("av") and d.av is Dictionary:
			GameState.profile.online["av"] = (d.av as Dictionary).duplicate()
			me["av"] = (d.av as Dictionary).duplicate()
			GameState.save()
			_sync_ws_profile()
			state_changed.emit()
		if done.is_valid():
			done.call(ok, d))


func upload_custom_avatar(webp_bytes: PackedByteArray, done: Callable = Callable()) -> void:
	var base := http_base()
	var p := guest_pass()
	if base == "" or p == "" or webp_bytes.is_empty():
		if done.is_valid():
			done.call(false, {"text": "Cannot upload avatar right now."})
		return
	var req := HTTPRequest.new()
	req.timeout = 12.0
	add_child(req)
	req.request_completed.connect(func(_res: int, code: int, _hdrs: PackedStringArray, body: PackedByteArray) -> void:
		req.queue_free()
		var j := JSON.new()
		var d: Dictionary = j.data if j.parse(body.get_string_from_utf8()) == OK and j.data is Dictionary else {}
		var ok := code >= 200 and code < 300 and bool(d.get("ok", false))
		if ok and d.has("av") and d.av is Dictionary:
			GameState.profile.online["av"] = (d.av as Dictionary).duplicate()
			me["av"] = (d.av as Dictionary).duplicate()
			GameState.save()
			_sync_ws_profile()
			state_changed.emit()
		if done.is_valid():
			done.call(ok, d))
	var hdrs := PackedStringArray(["content-type: image/webp", "x-pass: " + p])
	if req.request_raw(base + "/profile/avatar", hdrs, HTTPClient.METHOD_POST, webp_bytes) != OK:
		req.queue_free()
		if done.is_valid():
			done.call(false, {"text": "Upload request failed."})


func sync_privacy_settings(allow_dms: bool) -> void:
	_http_json("POST", "/profile/settings", {"dm_privacy": "everyone" if allow_dms else "none"}, Callable())


## Called by Android FCM plugin (when enabled) to register the device token for background push notifications.
func register_push_token(token: String) -> void:
	_push_token = token.strip_edges()
	_send_push_token()


## The token can arrive before there is a guest pass; "hello" sends it again.
func _send_push_token() -> void:
	if _push_token == "" or guest_pass() == "":
		return
	_http_json("POST", "/profile/push-token", {"token": _push_token}, Callable())


func block_player(target_id: String, done: Callable = Callable()) -> void:
	_http_json("POST", "/block", {"target": target_id}, func(ok: bool, d: Dictionary) -> void:
		if ok and not blocks.has(target_id):
			blocks.append(target_id)
		if done.is_valid():
			done.call(ok, d))


func report_player(target_id: String, kind: String, sample: String, done: Callable = Callable()) -> void:
	_http_json("POST", "/report", {"target": target_id, "kind": kind, "sample": sample.left(200)}, done)


func fetch_leaderboard_wins(done: Callable, limit: int = 50) -> void:
	_http_json("GET", "/leaderboard/wins?limit=%d" % clampi(limit, 1, 100), {}, done)


func fetch_leaderboard_track(route: String, tier: String, mode: String, laps: int, own_parts: bool, done: Callable, limit: int = 50) -> void:
	var q := "/leaderboard/track?route=%s&tier=%s&mode=%s&laps=%d&own_parts=%d&limit=%d" % [
		route.uri_encode(), tier.uri_encode(), mode.uri_encode(), laps, 1 if own_parts else 0, clampi(limit, 1, 100)
	]
	_http_json("GET", q, {}, done)


func _http_json(method: String, path: String, payload: Dictionary, done: Callable) -> void:
	var base := http_base()
	if base == "":
		if done.is_valid():
			done.call(false, {"text": "Online service unavailable."})
		return
	var req := HTTPRequest.new()
	req.timeout = 10.0
	add_child(req)
	req.request_completed.connect(func(_res: int, code: int, _hdrs: PackedStringArray, body: PackedByteArray) -> void:
		req.queue_free()
		var j := JSON.new()
		var d: Dictionary = j.data if j.parse(body.get_string_from_utf8()) == OK and j.data is Dictionary else {}
		var ok := code >= 200 and code < 300
		if done.is_valid():
			done.call(ok, d))
	var hdrs := PackedStringArray(["content-type: application/json"])
	var p := guest_pass()
	if p != "":
		hdrs.append("x-pass: " + p)
	var m := HTTPClient.METHOD_GET
	if method == "POST":
		m = HTTPClient.METHOD_POST
	elif method == "DELETE":
		m = HTTPClient.METHOD_DELETE
	var body_str := "" if m == HTTPClient.METHOD_GET else JSON.stringify(payload)
	if req.request(base + path, hdrs, m, body_str) != OK:
		req.queue_free()
		if done.is_valid():
			done.call(false, {"text": "Could not reach online service."})
