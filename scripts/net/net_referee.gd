class_name NetReferee
extends RefCounted
## NET-01, NET-04, NET-06 the authority of one room: seats, ready, the start clock, the checks and the one order everybody
## sees. A host phone runs it for a nearby race; the Durable Object runs the same rules in JS (backend/relay/referee.js),
## and both are tested with data/net_cases.json. Pure: it never reads a clock, a node or a socket. Time is passed in.
##
## Wire: on_packet(peer, bytes, now_ms) in, `send.call(peer, bytes)` out (peer -1 = everybody). Host calls tick(now_ms).

enum Phase { ROOM, LOADING, COUNTDOWN, RACING, RESULTS }

var cfg: Dictionary = {}
var send: Callable = Callable()
## road(route: String) -> {length, closed, laps, cps: [{s, x, y}]}; empty = unknown route (not checked, never refused).
var road_of: Callable = Callable()
## car(car_id: int) -> {tier, pr, top_speed}; empty = unknown car, which is refused.
var car_of: Callable = Callable()

var phase := Phase.ROOM
var room := {"code": "", "mode": "circuit", "route": "", "laps": 3, "tier": "F", "contact": true, "ai": true, "own_parts": false,
	"weather": "clear", "season": "", "hour": 12.0, "seed": 1, "hash": "", "app": "", "race_id": "", "rematch": 0}
var seats: Dictionary = {}       # peer -> seat dictionary
var owner_peer := -1
var go_at := 0.0                 # authority ms of the start
var results: Array = []
var _road: Dictionary = {}
var _rng := RandomNumberGenerator.new()
var _phase_at := 0.0
var _first_finish_at := -1.0
var _last_send := 0.0
var _ai_states: Dictionary = {}  # seat number (100 and up) -> newest state
var _ai_finish: Dictionary = {}  # seat -> official time in ms
var _next_seat := 0
var _blocked: Array = []
var _msg_at: Dictionary = {}
var _chat_at: Dictionary = {}
var _taunt_at: Dictionary = {}
var _last_rtt_broadcast := 0.0
var _rtt_dirty := false
var log: Array[String] = []      # what the referee refused and why (tests, the host's debug view)


func _init(p_cfg: Dictionary, seed_value: int = 0) -> void:
	cfg = p_cfg
	_blocked = cfg.get("blocked_words", [])
	if seed_value != 0:
		_rng.seed = seed_value
	else:
		_rng.randomize()
	room.code = NetNames.make_code(_rng, str(cfg.code_chars), int(cfg.code_len))


# --- peers ----------------------------------------------------------------------------------------------------------

func peer_lost(peer: int, now: float) -> void:
	if not seats.has(peer):
		return
	var s: Dictionary = seats[peer]
	if phase == Phase.ROOM or phase == Phase.RESULTS:
		_remove(peer)
	else:
		s.lost = now   # a short time to come back (NET-04 7)
		_broadcast_room()


func _remove(peer: int) -> void:
	seats.erase(peer)
	if peer == owner_peer:
		owner_peer = -1
		var best := -1
		for p: int in seats:
			if best < 0 or int(seats[p].seat) < int(seats[best].seat):
				best = p
		owner_peer = best   # the next seat owns the room
	_broadcast_room()


func humans() -> int:
	var n := 0
	for p: int in seats:
		if seats[p].lost < 0.0:
			n += 1
	return n


func max_seats() -> int:
	return int(cfg.seats.get(str(room.mode), 6))


# --- packets --------------------------------------------------------------------------------------------------------

func on_packet(peer: int, b: PackedByteArray, now: float) -> void:
	var type := NetCodec.type_of(b)
	if type == 0 or b.size() > NetCodec.MAX_BYTES:
		_bad(peer, "size")
		return
	if type == NetCodec.HELLO:
		_hello(peer, NetCodec.body(b), now)
		return
	if not seats.has(peer):
		return
	var s: Dictionary = seats[peer]
	s.heard = now
	match type:
		NetCodec.STATE:
			var st := NetCodec.unpack_state(b)
			if st.is_empty():
				_bad(peer, "state")
			else:
				_state(peer, st, now)
		NetCodec.PING:
			var d := NetCodec.body(b)
			if d.is_empty():
				_bad(peer, "ping")
			else:
				var next_rtt := clampf(float(d.get("rtt", s.rtt)), 0.0, 600.0)
				if absf(next_rtt - float(s.rtt)) >= 5.0:
					_rtt_dirty = true
				s.rtt = next_rtt
				_out(peer, NetCodec.ctl(NetCodec.PONG, {"c": d.get("c", 0), "s": now}))
		NetCodec.SET:
			var d := NetCodec.body(b)
			if phase == Phase.ROOM or phase == Phase.RESULTS:
				if d.has("in_garage"):
					s.in_garage = bool(d.get("in_garage", false))
				s.ready = false if bool(s.get("in_garage", false)) else bool(d.get("ready", false))
				_broadcast_room()
		NetCodec.CAR_UPDATE:
			if phase == Phase.ROOM and not bool(s.ready):
				_car_update(peer, NetCodec.body(b))
		NetCodec.SETTINGS:
			if peer == owner_peer and phase == Phase.ROOM:
				_settings(NetCodec.body(b))
		NetCodec.START:
			if peer == owner_peer and phase == Phase.ROOM:
				start(now)
		NetCodec.REMATCH:
			if peer == owner_peer and phase == Phase.RESULTS:
				_rematch(now)
		NetCodec.LOADED:
			if phase == Phase.LOADING:
				s.loaded = true
				if _all_loaded():
					_countdown(now)
		NetCodec.CP:
			_cp(peer, NetCodec.body(b), now)
		NetCodec.FINISH:
			_finish(peer, NetCodec.body(b), now)
		NetCodec.MSG:
			_message(peer, NetCodec.body(b), now)
		NetCodec.CHAT:
			_chat(peer, NetCodec.body(b), now)
		NetCodec.TAUNT:
			_taunt(peer, NetCodec.body(b), now)
		NetCodec.LEAVE:
			_remove(peer)
		_:
			_bad(peer, "type")


func _bad(peer: int, why: String) -> void:
	log.append("bad %s from %d" % [why, peer])
	if not seats.has(peer):
		return
	var s: Dictionary = seats[peer]
	s.bad = int(s.bad) + 1
	if int(s.bad) >= int(cfg.bad_messages_max):
		_out(peer, NetCodec.ctl(NetCodec.ERROR, {"code": "dropped", "text": "Too many bad messages."}))
		_remove(peer)


func _out(peer: int, b: PackedByteArray) -> void:
	if send.is_valid():
		send.call(peer, b)


func _all(b: PackedByteArray) -> void:
	for p: int in seats:
		if seats[p].lost < 0.0:
			_out(p, b)


func _error(peer: int, code: String, text: String) -> void:
	log.append("refused %d: %s" % [peer, code])
	_out(peer, NetCodec.ctl(NetCodec.ERROR, {"code": code, "text": text}))


# --- joining ----------------------------------------------------------------------------------------------------------

func _hello(peer: int, d: Dictionary, now: float) -> void:
	if d.is_empty():
		_bad(peer, "hello")
		return
	if int(d.get("v", 0)) != int(cfg.protocol):
		_error(peer, "version", "Update the game to race online")
		return
	if str(d.get("hash", "")) != str(room.hash) or str(d.get("app", "")) != str(room.get("app", "")):
		_error(peer, "hash", "Update the game to race online")
		return
	var pass_id := str(d.get("pass", ""))
	for p: int in seats:   # the same guest coming back after a lost connection takes the seat back
		if str(seats[p].pass_id) == pass_id and pass_id != "" and seats[p].lost >= 0.0:
			var s: Dictionary = seats[p]
			seats.erase(p)
			s.lost = -1.0
			s.peer = peer
			seats[peer] = s
			if owner_peer == p:
				owner_peer = peer
			_out(peer, NetCodec.ctl(NetCodec.WELCOME, _welcome(s, true)))
			_broadcast_room()
			if phase >= Phase.LOADING:
				_out(peer, NetCodec.ctl(NetCodec.RACE, _race_spec(s.seat)))
				if phase >= Phase.COUNTDOWN:
					_out(peer, NetCodec.ctl(NetCodec.GO, {"at": go_at}))
			return
	if phase != Phase.ROOM:
		_error(peer, "busy", "The race has started.")
		return
	if humans() >= max_seats():
		_error(peer, "full", "The room is full.")
		return
	var car_id := int(d.get("car", 0))
	var info: Dictionary = car_of.call(car_id) if car_of.is_valid() else {"tier": str(d.get("tier", room.tier)), "pr": float(d.get("pr", 0.0)), "top_speed": 100.0}
	if info.is_empty():
		_error(peer, "car", "That car is not in this version.")
		return
	if seats.is_empty():
		room.tier = str(info.tier)
	elif str(info.tier) != str(room.tier):
		_error(peer, "tier", "This room races in Tier %s." % str(room.tier))
		return
	if bool(room.own_parts) and not seats.is_empty():
		var base := float(seats[owner_peer].pr)
		if base > 0.0 and absf(float(d.get("pr", 0.0)) - base) > base * float(cfg.pr_band):
			_error(peer, "pr", "Your car is too far from the room's PR.")
			return
	var raw_av: Variant = d.get("av", {})
	var av: Dictionary = raw_av if raw_av is Dictionary and not (raw_av as Dictionary).is_empty() else {"type": "preset", "val": "helmet_green", "rev": 0}
	var s := {"peer": peer, "seat": _next_seat, "pass_id": pass_id, "name": NetNames.clean(str(d.get("name", "")), int(d.get("tag", peer * 7919)), _blocked),
		"car": car_id, "pr": float(d.get("pr", info.get("pr", 0.0))), "parts": str(d.get("parts", "Stock")).left(24), "in_garage": false, "av": av,
		"top": float(info.get("top_speed", 100.0)) * (float(cfg.get("own_parts_headroom", 1.3)) if bool(room.own_parts) else 1.0), "ready": false, "loaded": false, "lost": -1.0,
		"heard": now, "bad": 0, "strikes": [], "verified": true, "rtt": 100.0, "last": {}, "last_at": 0.0, "gap_until": 0.0, "fin": -1.0, "pts": 0.0,
		"next_cp": 0, "lap": 0, "clock0": [], "grid": 0, "msgs": 0}
	_next_seat += 1
	if owner_peer < 0:
		owner_peer = peer
		s.ready = true
	seats[peer] = s
	_out(peer, NetCodec.ctl(NetCodec.WELCOME, _welcome(s, false)))
	_broadcast_room()


func _welcome(s: Dictionary, back: bool) -> Dictionary:
	return {"seat": s.seat, "room": _room_view(), "owner": s.peer == owner_peer, "back": back, "name": s.name, "phase": phase}


func _room_view() -> Dictionary:
	var rows: Array = []
	for p: int in seats:
		var s: Dictionary = seats[p]
		rows.append({"seat": s.seat, "name": s.name, "car": s.car, "ready": s.ready, "owner": p == owner_peer, "lost": s.lost >= 0.0,
			"pr": s.pr, "parts": str(s.get("parts", "Stock")), "in_garage": bool(s.get("in_garage", false)),
			"rtt": roundi(float(s.rtt)), "av": s.get("av", {"type": "preset", "val": "helmet_green", "rev": 0}), "pid": str(s.pass_id)})
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.seat) < int(b.seat))
	var out := room.duplicate()
	out["seats"] = rows
	out["max"] = max_seats()
	out["phase"] = phase
	return out


func _car_update(peer: int, d: Dictionary) -> void:
	if not seats.has(peer):
		return
	var s: Dictionary = seats[peer]
	var car_id := int(d.get("car", 0))
	var info: Dictionary = car_of.call(car_id) if car_of.is_valid() else {"tier": str(d.get("tier", room.tier)), "pr": float(d.get("pr", 0.0)), "top_speed": 100.0}
	if info.is_empty():
		_out(peer, NetCodec.ctl(NetCodec.ERROR, {"code": "car", "text": "That car is not in this version."}))
		return
	if seats.size() == 1 and peer == owner_peer:
		room.tier = str(info.tier)
	elif str(info.tier) != str(room.tier):
		_out(peer, NetCodec.ctl(NetCodec.ERROR, {"code": "tier", "text": "This room races in Tier %s." % str(room.tier)}))
		return
	var pr := float(d.get("pr", info.get("pr", 0.0)))
	if bool(room.own_parts) and peer != owner_peer and seats.has(owner_peer):
		var base := float(seats[owner_peer].pr)
		if base > 0.0 and absf(pr - base) > base * float(cfg.pr_band):
			_out(peer, NetCodec.ctl(NetCodec.ERROR, {"code": "pr", "text": "Your car is too far from the room's PR."}))
			return
	s.car = car_id
	s.pr = pr
	s.parts = str(d.get("parts", "Stock")).left(24)
	s.top = float(info.get("top_speed", 100.0)) * (float(cfg.get("own_parts_headroom", 1.3)) if bool(room.own_parts) else 1.0)
	_broadcast_room()


func _broadcast_room() -> void:
	_all(NetCodec.ctl(NetCodec.ROOM, _room_view()))


## The owner's choices; anything else in the message is dropped.
func _settings(d: Dictionary) -> void:
	if d.has("mode") and str(d.mode) in cfg.seats:
		room.mode = str(d.mode)
	if d.has("route"):
		room.route = str(d.route).left(64)
	if d.has("laps"):
		room.laps = clampi(int(d.laps), 1, 5)
	for k in ["contact", "ai", "own_parts"]:
		if d.has(k):
			room[k] = bool(d[k])
	_broadcast_room()


# --- the race ---------------------------------------------------------------------------------------------------------

## The owner starts: weather, season and hour are drawn once, the grid by lot, AI cars take the free seats.
func start(now: float) -> bool:
	if phase != Phase.ROOM or seats.is_empty():
		return false
	for p: int in seats:
		if not seats[p].ready:
			_out(owner_peer, NetCodec.ctl(NetCodec.ERROR, {"code": "ready", "text": "Not everybody is ready."}))
			return false
	var ai := max_seats() - humans() if bool(room.ai) else 0
	if humans() + ai < 2:
		_out(owner_peer, NetCodec.ctl(NetCodec.ERROR, {"code": "alone", "text": "You need one more driver, or AI seats on."}))
		return false
	room.race_id = "%08x%08x" % [_rng.randi(), _rng.randi()]
	room.seed = _rng.randi() & 0x7FFFFFFF
	room.weather = _draw_weather()
	room.hour = float(cfg.hours[_rng.randi() % (cfg.hours as Array).size()])
	_road = road_of.call(str(room.route)) if road_of.is_valid() else {}
	var order: Array = []
	for p: int in seats:
		order.append(p)
	for i in range(order.size() - 1, 0, -1):   # the grid by lot
		var j := _rng.randi_range(0, i)
		var t: Variant = order[i]
		order[i] = order[j]
		order[j] = t
	for i in order.size():
		var s: Dictionary = seats[order[i]]
		s.grid = i
		s.loaded = false
		s.next_cp = 0
		s.lap = 0
		s.fin = -1.0
		s.pts = 0.0
		s.verified = true
		s.strikes = []
		s.last = {}
		s.clock0 = []
	room["ai_count"] = ai
	_ai_states.clear()
	_ai_finish.clear()
	results = []
	_first_finish_at = -1.0
	phase = Phase.LOADING
	_phase_at = now
	for p: int in seats:
		_out(p, NetCodec.ctl(NetCodec.RACE, _race_spec(seats[p].seat)))
	_broadcast_room()
	return true


func _draw_weather() -> String:
	var odds: Dictionary = cfg.weather_odds
	var total := 0
	for k: String in odds:
		total += int(odds[k])
	var r := _rng.randi_range(0, maxi(total - 1, 0))
	for k: String in odds:
		if r < int(odds[k]):
			return k
		r -= int(odds[k])
	return "clear"


func _race_spec(mine: int) -> Dictionary:
	var rows: Array = []
	for p: int in seats:
		var s: Dictionary = seats[p]
		rows.append({"seat": s.seat, "name": s.name, "car": s.car, "grid": s.grid, "ai": false})
	var ai_cars: Array = room.get("ai_car_ids", [])
	for i in int(room.get("ai_count", 0)):
		rows.append({"seat": 100 + i, "name": "AI %d" % (i + 1), "car": int(ai_cars[i]) if i < ai_cars.size() else 0, "grid": seats.size() + i, "ai": true})
	return {"you": mine, "room": room.duplicate(), "rows": rows, "owner": seats[owner_peer].seat if seats.has(owner_peer) else -1}


func _all_loaded() -> bool:
	for p: int in seats:
		if seats[p].lost < 0.0 and not seats[p].loaded:
			return false
	return true


func _countdown(now: float) -> void:
	phase = Phase.COUNTDOWN
	_phase_at = now
	go_at = now + float(cfg.countdown_ms)
	_all(NetCodec.ctl(NetCodec.GO, {"at": go_at}))


func race_ms(now: float) -> float:
	return now - go_at


## A rematch keeps the room and its players; the grid starts in reverse finishing order (the client reads `rematch`).
func _rematch(_now: float) -> void:
	room.rematch = int(room.rematch) + 1
	phase = Phase.ROOM
	for p: int in seats:
		seats[p].ready = p == owner_peer
	_broadcast_room()


# --- checks -----------------------------------------------------------------------------------------------------------

func _state(peer: int, st: Dictionary, now: float) -> void:
	var s: Dictionary = seats[peer]
	var seat := int(st.seat)
	if seat >= 100:   # an AI car, only from the owner
		if peer == owner_peer:
			_ai_states[seat] = st
		return
	if seat != int(s.seat):
		_bad(peer, "seat")
		return
	if phase != Phase.RACING and phase != Phase.COUNTDOWN:
		return
	var prev: Dictionary = s.last
	if not prev.is_empty():
		var dt := (int(st.t) - int(prev.t)) / 1000.0
		if dt <= 0.0:
			return   # old or repeated
		var late := now - float(s.last_at)
		if late > float(cfg.gap_ms):   # a bad connection must never look like cheating
			s.gap_until = now + float(cfg.grace_after_gap_ms)
		if now >= float(s.gap_until) and phase == Phase.RACING:
			_check_move(s, prev, st, dt, now)
	s.last = st
	s.last_at = now
	if phase == Phase.RACING and now >= float(s.gap_until):
		_check_clock(s, st, now)


func _vmax(s: Dictionary) -> float:
	return float(s.top) * float(cfg.speed_factor)


func _check_move(s: Dictionary, prev: Dictionary, st: Dictionary, dt: float, now: float) -> void:
	var d := Vector2(float(st.x), float(st.y)).distance_to(Vector2(float(prev.x), float(prev.y)))
	var respawn := int(st.flags) & NetCodec.F_RESPAWN != 0 or int(prev.flags) & NetCodec.F_RESPAWN != 0
	if not respawn and d > maxf(float(cfg.jump_m), _vmax(s) * dt):
		_strike(s, now, "jump %.1f m" % d)
		return
	# average speed over about a second
	var hist: Array = s.get("hist", [])
	hist.append([int(st.t), float(st.x), float(st.y), respawn])
	while hist.size() > 2 and int(st.t) - int(hist[0][0]) > 1100:
		hist.pop_front()
	s["hist"] = hist
	var span := (int(st.t) - int(hist[0][0])) / 1000.0
	if span >= 0.9:
		var any_respawn := false
		for h: Array in hist:
			any_respawn = any_respawn or bool(h[3])
		var avg := Vector2(float(st.x), float(st.y)).distance_to(Vector2(float(hist[0][1]), float(hist[0][2]))) / span
		if not any_respawn and avg > _vmax(s):
			_strike(s, now, "speed %.1f m/s" % avg)
			s["hist"] = []


## Race time within 2% of the server's, measured over a window.
func _check_clock(s: Dictionary, st: Dictionary, now: float) -> void:
	var c0: Array = s.clock0
	var auth := race_ms(now)
	if c0.is_empty():
		s.clock0 = [int(st.t), auth]
		return
	var span := auth - float(c0[1])
	if span >= float(cfg.clock_window_ms):
		var mine := float(int(st.t) - int(c0[0]))
		if absf(mine - span) > span * float(cfg.clock_tol):
			_strike(s, now, "clock %.0f vs %.0f" % [mine, span])
		s.clock0 = [int(st.t), auth]


func _strike(s: Dictionary, now: float, why: String) -> void:
	log.append("strike seat %d: %s" % [int(s.seat), why])
	var list: Array = s.strikes
	list.append(now)
	while not list.is_empty() and now - float(list[0]) > float(cfg.strike_ms):
		list.pop_front()
	if list.size() >= int(cfg.strikes_max):
		s.verified = false


func _cp(peer: int, d: Dictionary, now: float) -> void:
	if phase != Phase.RACING or d.is_empty():
		return
	var s: Dictionary = seats[peer]
	var n: int = (_road.get("cps", []) as Array).size()
	var cp := int(d.get("cp", -1))
	if n > 0:
		if cp != int(s.next_cp):
			return   # out of order: it does not count
		if cp < n and not s.last.is_empty():
			var c: Dictionary = _road.cps[cp]
			var tol := float(cfg.cp_tol_m) + _vmax(s) * 0.25
			if Vector2(float(s.last.x), float(s.last.y)).distance_to(Vector2(float(c.x), float(c.y))) > tol:
				_strike(s, now, "checkpoint %d far at race %.0f, at %.0f,%.0f want %.0f,%.0f lastt %d" % [cp, race_ms(now), float(s.last.x), float(s.last.y), float(c.x), float(c.y), int(s.last.t)])
				return
	s.next_cp = cp + 1
	if cp >= n and n > 0:   # the line: a lap done
		s.lap = int(s.lap) + 1
		s.next_cp = 0


func _finish(peer: int, d: Dictionary, now: float) -> void:
	if phase != Phase.RACING or d.is_empty():
		return
	var s: Dictionary = seats[peer]
	var seat := int(d.get("seat", s.seat))
	if seat >= 100:
		if peer == owner_peer:
			_ai_finish[seat] = float(d.get("t", 0))
			_note_finish(now)
		return
	if float(s.fin) >= 0.0:
		return
	var claimed := float(d.get("t", 0))
	var seen := maxf(race_ms(now) - float(s.rtt) * 0.5, 0.0)
	var official := claimed
	if str(room.mode) == "drift":
		var cap := float(cfg.get("drift_rate_max", 2500.0)) * float(cfg.drift_seconds)
		s.pts = minf(float(d.get("points", 0.0)), cap)
		official = seen
	elif absf(claimed - seen) > float(cfg.finish_tol_s) * 1000.0:
		official = seen
		log.append("finish of seat %d: server time" % int(s.seat))
	var laps_needed := int(room.laps) if bool(_road.get("closed", true)) else 1
	if not _road.is_empty() and str(room.mode) != "drift" and int(s.lap) < laps_needed - 1:
		_strike(s, now, "finish early")
		official = maxf(official, seen)
	s.fin = official
	_note_finish(now)


func _note_finish(now: float) -> void:
	if _first_finish_at < 0.0:
		_first_finish_at = now
	var done := true
	for p: int in seats:
		if seats[p].lost < 0.0 and float(seats[p].fin) < 0.0:
			done = false
	if done:
		_end(now)


func _message(peer: int, d: Dictionary, now: float) -> void:
	var s: Dictionary = seats[peer]
	var id := int(d.get("id", -1))
	if id < 0 or id >= (cfg.messages as Array).size():
		_bad(peer, "message")
		return
	if now - float(_msg_at.get(peer, -9999.0)) < 1000.0:
		return   # one a second
	_msg_at[peer] = now
	_all(NetCodec.ctl(NetCodec.MSG, {"seat": s.seat, "id": id}))


func _chat(peer: int, d: Dictionary, now: float) -> void:
	if phase != Phase.ROOM and phase != Phase.RESULTS:
		return
	var s: Dictionary = seats[peer]
	var text := str(d.get("text", "")).replace("\n", " ").replace("\r", " ").strip_edges().left(120)
	if text == "" or now - float(_chat_at.get(peer, -9999.0)) < 2000.0:
		return
	if NetNames.is_blocked(text, _blocked):
		return
	_chat_at[peer] = now
	_all(NetCodec.ctl(NetCodec.CHAT, {"seat": s.seat, "name": s.name, "av": s.get("av", {}), "text": text, "ts": now}))


func _taunt(peer: int, d: Dictionary, now: float) -> void:
	if phase != Phase.COUNTDOWN and phase != Phase.RACING:
		return
	var s: Dictionary = seats[peer]
	if now - float(_taunt_at.get(peer, -9999.0)) < 4500.0:
		return
	var preset_id := str(d.get("id", "")).left(32)
	var emoji := str(d.get("emoji", "")).left(16)
	var text := str(d.get("text", "")).replace("\n", " ").replace("\r", " ").strip_edges().left(24)
	if preset_id == "" and text == "":
		return
	if text != "" and NetNames.is_blocked(text, _blocked):
		return
	_taunt_at[peer] = now
	_all(NetCodec.ctl(NetCodec.TAUNT, {"seat": s.seat, "name": s.name, "av": s.get("av", {}), "id": preset_id, "emoji": emoji, "text": text}))


# --- time -------------------------------------------------------------------------------------------------------------

func tick(now: float) -> void:
	if phase == Phase.ROOM and _rtt_dirty and now - _last_rtt_broadcast >= 2000.0:
		_rtt_dirty = false
		_last_rtt_broadcast = now
		_broadcast_room()
	match phase:
		Phase.LOADING:
			if now - _phase_at > float(cfg.load_wait_ms):
				for p: int in seats.keys():   # the missing ones are left out after the wait
					if not seats[p].loaded and seats[p].lost < 0.0:
						_out(p, NetCodec.ctl(NetCodec.ERROR, {"code": "slow", "text": "Your phone took too long to load."}))
						_remove(p)
				_countdown(now)
		Phase.COUNTDOWN:
			if now >= go_at:
				phase = Phase.RACING
				_last_send = now
				_broadcast_room()
		Phase.RACING:
			_lost_check(now)
			if _first_finish_at >= 0.0 and now - _first_finish_at > float(cfg.finish_wait_ms):
				_end(now)
			if phase == Phase.RACING and now - _last_send >= 1000.0 / float(cfg.send_hz):
				_last_send = now
				_bundle()
	if phase == Phase.RACING and humans() == 0 and not seats.is_empty():
		_end(now)


func _lost_check(now: float) -> void:
	for p: int in seats.keys():
		var s: Dictionary = seats[p]
		if s.lost >= 0.0 and now - float(s.lost) > float(cfg.reconnect_ms):
			s.fin = maxf(float(s.fin), 0.0) if float(s.fin) >= 0.0 else -2.0   # left: not finished
			s["left"] = true
	var all := true
	for p: int in seats:
		if not seats[p].get("left", false) and float(seats[p].fin) < 0.0:
			all = false
	if all and not seats.is_empty():
		_end(now)


## Every car's newest state to everybody, one packet each.
func _bundle() -> void:
	var list: Array = []
	for p: int in seats:
		if not seats[p].last.is_empty():
			list.append(seats[p].last)
	for k: int in _ai_states:
		list.append(_ai_states[k])
	if list.is_empty():
		return
	for p: int in seats:
		if seats[p].lost >= 0.0:
			continue
		var mine: Array = list.filter(func(st: Dictionary) -> bool: return int(st.seat) != int(seats[p].seat))
		if not mine.is_empty():
			_out(p, NetCodec.pack_states(mine))


func _end(now: float) -> void:
	if phase == Phase.RESULTS:
		return
	phase = Phase.RESULTS
	var len_total := float(_road.get("length", 1000.0)) * (int(room.laps) if bool(_road.get("closed", true)) else 1)
	var rows: Array = []
	for p: int in seats:
		var s: Dictionary = seats[p]
		var done := float(s.fin) >= 0.0
		var dist := 0.0
		if not s.last.is_empty():
			dist = maxf(float(s.last.s) - 200.0, 0.0)   # a state's s is the whole distance driven, plus 200
		rows.append({"seat": s.seat, "name": s.name, "time": s.fin if done else -1.0, "points": s.pts, "dist": minf(dist, len_total), "verified": s.verified,
			"left": bool(s.get("left", false)), "ai": false, "car": s.car})
	for k: int in _ai_states:
		var st: Dictionary = _ai_states[k]
		var t: float = float(_ai_finish.get(k, -1.0))
		rows.append({"seat": k, "name": "AI %d" % (k - 99), "time": t, "points": 0.0, "dist": clampf(float(st.s) - 200.0, 0.0, len_total), "verified": true, "left": false, "ai": true, "car": 0})
	rows.sort_custom(_before)
	for i in rows.size():
		rows[i]["place"] = i + 1
	results = rows
	var out := {"race_id": room.race_id, "mode": room.mode, "rows": rows}
	_all(NetCodec.ctl(NetCodec.RESULTS, out))
	_broadcast_room()


## Verified finishers by time (or by points in a drift battle), then the unfinished by distance, then the unverified last.
func _before(a: Dictionary, b: Dictionary) -> bool:
	if bool(a.verified) != bool(b.verified):
		return bool(a.verified)
	var fa := float(a.time) >= 0.0
	var fb := float(b.time) >= 0.0
	if str(room.mode) == "drift":
		if float(a.points) != float(b.points):
			return float(a.points) > float(b.points)
	elif fa != fb:
		return fa
	elif fa and float(a.time) != float(b.time):
		return float(a.time) < float(b.time)
	if float(a.dist) != float(b.dist):
		return float(a.dist) > float(b.dist)
	return int(a.seat) < int(b.seat)
