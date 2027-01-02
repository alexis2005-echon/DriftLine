class_name NetSession
extends Node
## NET-01 the one object the screens talk to. It owns the connection (a nearby host, or a guest of one), the room as the
## authority last described it and the nearby-room finder. Scenes call host_room / join_* / leave and listen to `changed`,
## `race_start`, `results` and `failed`; nothing else touches the network. Added to main as a child; polled every frame.

signal changed                               # the room, the seats or the phase changed
signal race_start(spec: Dictionary)          # the authority sent the race: load it
signal results(res: Dictionary)
signal failed(text: String)                  # a sentence the player can read
signal chat_received(msg: Dictionary)        # lobby / results chat
signal taunt_received(taunt: Dictionary)     # in-race taunt
signal minimize_changed(minimized: bool)     # Mobile Legends-style minimize to garage

static var current: NetSession

var cfg: Dictionary = JsonData.load_file("res://data/net.json")
var client: NetClient
var host: NetHost
var beacon: NetBeacon
var kind := ""            # "" | "host" | "join" | "net"
var status := ""          # what the player reads while a join is on the way
var busy := false         # a sign-in or a search is on the way
var minimized := false    # true while player stepped out to Garage/Shop while Not Ready
var room_chat: Array[Dictionary] = []


func _enter_tree() -> void:
	current = self


func _exit_tree() -> void:
	if current == self:
		current = null
	leave()


static func car_parts_summary(profile: Profile, car_id: int) -> String:
	var inst: Dictionary = profile.installed.get(str(car_id), {})
	if inst.is_empty():
		return "Stock"
	var order := {"stock": 0, "street": 1, "sport": 2, "pro": 3, "race": 4, "wizard": 5}
	var best_tier := "Street"
	var best_rank := 0
	for k in inst:
		var t := str(inst[k]).to_lower()
		var r := int(order.get(t, 1))
		if r > best_rank:
			best_rank = r
			best_tier = str(inst[k]).capitalize()
	return "%s (%d)" % [best_tier, inst.size()]


static func effective_pr(profile: Profile, car: CarStats) -> float:
	var base := float(car.performance_rating)
	var inst: Dictionary = profile.installed.get(str(car.id), {})
	if inst.is_empty():
		return base
	var bonus := {"street": 8.0, "sport": 16.0, "pro": 26.0, "race": 38.0, "wizard": 50.0}
	var add := 0.0
	for k in inst:
		add += float(bonus.get(str(inst[k]).to_lower(), 6.0))
	return base + add


static func hello_of(profile: Profile) -> Dictionary:
	var car := Config.car(profile.active_car)
	var uid := profile.player_uid if profile.player_uid != "" else "guest"
	var saved_tag := int(profile.online.get("tag", absi(uid.hash()) % 10000))
	var av: Dictionary = profile.online.get("av", {"type": "preset", "val": "helmet_green", "rev": 0})
	return {
		"app": NetHash.app_version(), "hash": NetHash.online(),
		"name": profile.player_name if profile.player_name != "" else "Driver",
		"car": car.id, "tier": car.tier,
		"pr": effective_pr(profile, car),
		"parts": car_parts_summary(profile, car.id),
		"av": av,
		"pass": uid, "tag": saved_tag,
	}


func minimize_room() -> void:
	if client == null or client.phase != NetClient.Phase.ROOM:
		return
	minimized = true
	client.send_ready(false, true)
	minimize_changed.emit(true)


func restore_room() -> void:
	if not minimized:
		return
	minimized = false
	if client != null and client.phase == NetClient.Phase.ROOM:
		sync_active_car()
		client.send_ready(false, false)
	minimize_changed.emit(false)


func sync_active_car() -> void:
	if client == null or client.phase != NetClient.Phase.ROOM:
		return
	var car := Config.car(GameState.profile.active_car)
	client.send_car_update(car.id, effective_pr(GameState.profile, car), car_parts_summary(GameState.profile, car.id))


## Opens a nearby room on this phone.
func host_room() -> bool:
	leave()
	host = NetHost.new(cfg, NetRoads.of, NetCars.info)
	var e := host.start(GameState.profile.player_name if GameState.profile.player_name != "" else "Driver", NetHash.app_version(), NetHash.online())
	if e != OK:
		host = null
		failed.emit("Could not open a room. Another game may be using the network port.")
		return false
	kind = "host"
	_make_client(host.local_client(), Callable())
	return true


func listen_for_rooms() -> void:
	if beacon == null:
		beacon = NetBeacon.new(cfg)
	if beacon.listen() != OK:
		failed.emit("This phone does not allow finding rooms. Type the room code instead.")


func stop_listening() -> void:
	if beacon != null:
		beacon.stop()
		beacon = null


## Rooms seen on this Wi-Fi, newest first.
func found_rooms() -> Array:
	var out: Array = []
	if beacon != null:
		for r: Dictionary in beacon.found.values():
			out.append(r)
	return out


func join_ip(ip: String) -> void:
	leave()
	kind = "join"
	status = "Connecting"
	var link := NetEnetClient.new()
	var e := link.connect_to(ip, int(cfg.port))
	if e != OK:
		kind = ""
		failed.emit("Could not reach that room.")
		return
	_make_client(link, func() -> NetClientLink:
		var l := NetEnetClient.new()
		l.connect_to(ip, int(cfg.port))
		return l)


## The 4-character code of a nearby room: the end of the host's address, with the start of this phone's own.
func join_code(raw: String) -> bool:
	var code := NetNames.clean_code(raw, str(cfg.code_chars), int(cfg.nearby_code_len))
	var tail := NetNames.nearby_tail(code, str(cfg.code_chars))
	var mine := NetBeacon.local_ip().split(".")
	if code == "" or tail < 0 or mine.size() != 4:
		failed.emit("That code does not look right, or this phone is not on Wi-Fi.")
		return false
	join_ip("%s.%s.%d.%d" % [mine[0], mine[1], tail >> 8, tail & 255])
	return true


func _make_client(link: NetClientLink, reconnect: Callable) -> void:
	client = NetClient.new(cfg)
	client.welcomed.connect(func() -> void:
		status = ""
		room_chat.clear()
		changed.emit())
	client.room_changed.connect(func(_r: Dictionary) -> void: changed.emit())
	client.chat_in.connect(func(msg: Dictionary) -> void:
		room_chat.append(msg)
		while room_chat.size() > 60:
			room_chat.pop_front()
		chat_received.emit(msg))
	client.taunt_in.connect(func(t: Dictionary) -> void:
		taunt_received.emit(t))
	client.race_ready.connect(func(spec: Dictionary) -> void:
		minimized = false
		minimize_changed.emit(false)
		race_start.emit(spec))
	client.results_in.connect(func(r: Dictionary) -> void: results.emit(r))
	client.refused.connect(func(code: String, text: String) -> void:
		status = ""
		failed.emit(_words(code, text)))
	client.closed.connect(func(why: String) -> void:
		var was := kind
		status = ""
		if was == "net" and why == "unreachable":   # the server may no longer accept the saved guest pass: sign in again next time
			GameState.profile.online.erase("pass")
			GameState.save()
		if was == "net":
			failed.emit("The connection to the room was lost." if why in ["closed", "lost"] else "Could not reach the online service. Offline modes still work.")
		elif was != "":
			failed.emit("The host left the room." if why == "closed" else "Could not reach that room. Check that you are on the same Wi-Fi.")
		kind = ""
		changed.emit())
	client.join(link, hello_of(GameState.profile), reconnect)


func _words(code: String, text: String) -> String:
	match code:
		"version", "hash":
			return "Update the game to race online"
		"full":
			return "That room is full."
		"busy":
			return "That race has already started."
		"tier":
			return text
		"pr":
			return text
		"slow":
			return "Your phone took too long to load the race."
	return text if text != "" else "Could not join."


# --- the internet (NET-01, NET-02) --------------------------------------------------------------------------------------

## The room server's address; "" until the Worker is deployed and its address put in data/net.json. A debug build
## can point at a local server with the launch argument server=ws://127.0.0.1:8787.
func server_url() -> String:
	if OS.is_debug_build():
		for a in OS.get_cmdline_user_args():
			if a.begins_with("server="):
				return a.substr(7)
	return str(cfg.get("server_url", ""))


func _http_base() -> String:
	return server_url().replace("wss://", "https://").replace("ws://", "http://").trim_suffix("/")


## One request to the room server. {} when it cannot be reached; {"_code": n} carries the HTTP status.
func _http(method: int, path: String, payload := {}) -> Dictionary:
	var body := JSON.stringify(payload) if method == HTTPClient.METHOD_POST else ""
	var done: Array = []
	# The first request of a run can fail at once with a timeout result (seen on the engine's HTTP client); one quick retry covers it.
	for attempt in 2:
		var req := HTTPRequest.new()
		req.timeout = 8.0
		add_child(req)
		var t0 := Time.get_ticks_msec()
		if req.request(_http_base() + path, ["content-type: application/json"], method, body) != OK:
			req.queue_free()
			return {}
		done = await req.request_completed
		req.queue_free()
		var fast_fail: bool = int(done[0]) == HTTPRequest.RESULT_TIMEOUT and Time.get_ticks_msec() - t0 < 1000
		if not fast_fail:
			break
	var out := {"_code": int(done[1])}
	if int(done[0]) != HTTPRequest.RESULT_SUCCESS:
		return {}
	var j := JSON.new()
	if j.parse((done[3] as PackedByteArray).get_string_from_utf8()) == OK and j.data is Dictionary:
		out.merge(j.data)
	return out


## Checks the service is open and this app is new enough, and gets a guest pass. Returns "" when all is well, else the sentence for the player.
func _sign_in() -> String:
	if server_url() == "":
		return "Internet races are not set up yet. Races on the same Wi-Fi work."
	var st := await _http(HTTPClient.METHOD_GET, "/status")
	if st.is_empty():
		return "Can't reach the online service. Check your connection. Offline modes still work."
	if int(st.get("_code", 0)) != 200:
		return "Online play is full or resting for now. Try again later."
	if not bool(st.get("open", false)):
		return str(st.get("message", "")) if str(st.get("message", "")) != "" else "Online play is closed for now."
	if _older(NetHash.app_version(), str(st.get("min_app", ""))):
		return "Update the game to race online"
	var online := GameState.profile.online
	if str(online.get("pass", "")) == "":
		var g := await _http(HTTPClient.METHOD_POST, "/guest", {})
		if str(g.get("pass", "")) == "":
			return "Could not sign in as a guest. Try again later."
		online["pass"] = str(g.pass)
		GameState.save()
	return ""


static func _older(have: String, want: String) -> bool:
	if want == "":
		return false
	var a := have.split(".")
	var b := want.split(".")
	for i in maxi(a.size(), b.size()):
		var x := int(a[i]) if i < a.size() else 0
		var y := int(b[i]) if i < b.size() else 0
		if x != y:
			return x < y
	return false


func _ws_url(code: String, quick: bool) -> String:
	return "%s/ws/%s?pass=%s&hash=%s&app=%s%s" % [server_url().trim_suffix("/"), code, str(GameState.profile.online.get("pass", "")).uri_encode(), NetHash.online(), NetHash.app_version().uri_encode(), "&quick=1" if quick else ""]


func _join_ws(code: String, quick: bool) -> bool:
	var link := NetWsClient.new()
	if link.open(_ws_url(code, quick)) != OK:
		failed.emit("Could not start the connection.")
		return false
	kind = "net"
	status = "Connecting"
	_make_client(link, func() -> NetClientLink:
		var l := NetWsClient.new()
		l.open(_ws_url(code, quick))
		return l)
	return true


## A private room with a 5-character code that works anywhere.
func host_internet() -> void:
	leave()
	busy = true
	status = "Connecting"
	changed.emit()
	var why := await _sign_in()
	busy = false
	if why != "":
		status = ""
		failed.emit(why)
		return
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	_join_ws(NetNames.make_code(rng, str(cfg.code_chars), int(cfg.code_len)), false)


func join_internet(raw: String) -> void:
	var code := NetNames.clean_code(raw, str(cfg.code_chars), int(cfg.code_len))
	if code == "":
		failed.emit("That code does not look right. Room codes have 5 letters or numbers.")
		return
	leave()
	busy = true
	status = "Connecting"
	changed.emit()
	var why := await _sign_in()
	busy = false
	if why != "":
		status = ""
		failed.emit(why)
		return
	_join_ws(code, false)


## Quick match (NET-02): the server hands players who want the same race the same room; AI drivers fill empty seats.
func quick_match(mode: String) -> void:
	leave()
	busy = true
	status = "Looking for a race"
	changed.emit()
	var why := await _sign_in()
	if why == "":
		var tier := Config.car(GameState.profile.active_car).tier
		var res := await _http(HTTPClient.METHOD_POST, "/quick", {"mode": mode, "tier": tier, "hash": NetHash.online(), "app": NetHash.app_version()})
		if str(res.get("code", "")) == "":
			why = "Could not find a race. Try again in a moment."
		else:
			busy = false
			_join_ws(str(res.code), true)
			return
	busy = false
	status = ""
	failed.emit(why)


func in_room() -> bool:
	return client != null and client.phase >= NetClient.Phase.ROOM


func leave() -> void:
	if client != null:
		kind = ""
		client.leave()
		client = null
	if host != null:
		host.stop()
		host = null
	status = ""


## The race of a spec as the director wants it: the event dictionary and the car.
static func event_of(spec: Dictionary) -> Dictionary:
	var room: Dictionary = spec.get("room", {})
	return {"track": str(room.route), "tier": str(room.tier), "ctx": {"kind": "online", "ranked": true, "laps": int(room.laps), "hour": float(room.hour), "weather": str(room.weather), "season": str(room.season)}}


func _process(_dt: float) -> void:
	var now := float(Time.get_ticks_msec())
	if host != null:
		host.poll(now)
	if beacon != null:
		beacon.poll(now)
	if client != null:
		client.poll(now)
