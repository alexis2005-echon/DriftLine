class_name NetSession
extends Node
## NET-01 the one object the screens talk to. It owns the connection (a nearby host, or a guest of one), the room as the
## authority last described it and the nearby-room finder. Scenes call host_room / join_* / leave and listen to `changed`,
## `race_start`, `results` and `failed`; nothing else touches the network. Added to main as a child; polled every frame.

signal changed                               # the room, the seats or the phase changed
signal race_start(spec: Dictionary)          # the authority sent the race: load it
signal results(res: Dictionary)
signal failed(text: String)                  # a sentence the player can read

static var current: NetSession

var cfg: Dictionary = JsonData.load_file("res://data/net.json")
var client: NetClient
var host: NetHost
var beacon: NetBeacon
var kind := ""            # "" | "host" | "join"
var status := ""          # what the player reads while a join is on the way
var busy := false          # a sign-in or a search is on the way


func _enter_tree() -> void:
	current = self


func _exit_tree() -> void:
	if current == self:
		current = null
	leave()


static func hello_of(profile: Profile) -> Dictionary:
	var car := Config.car(profile.active_car)
	var uid := profile.player_uid if profile.player_uid != "" else "guest"
	return {"app": NetHash.app_version(), "hash": NetHash.online(), "name": profile.player_name if profile.player_name != "" else "Driver", "car": car.id, "tier": car.tier,
		"pr": float(car.performance_rating), "pass": uid, "tag": absi(uid.hash()) % 10000}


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
		changed.emit())
	client.room_changed.connect(func(_r: Dictionary) -> void: changed.emit())
	client.race_ready.connect(func(spec: Dictionary) -> void: race_start.emit(spec))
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
