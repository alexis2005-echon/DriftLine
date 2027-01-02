class_name NetClient
extends RefCounted
## NET-01, NET-03, NET-04 one player's side of a room: joins, keeps the clock in step with the authority, sends its own car
## 15 times a second and keeps every other car's smoothed state. It knows nothing of nodes or the race; the race scene
## reads `cars` and calls the send_* functions. Works the same over the loopback, ENet and WebSocket links.
## Driven by poll(local_ms); local_ms is any steady clock in milliseconds (the game passes Time.get_ticks_msec()).

signal welcomed
signal room_changed(room: Dictionary)
signal race_ready(spec: Dictionary)     # the race to load
signal go(at_local_ms: float)           # the start, in the local clock
signal results_in(res: Dictionary)
signal refused(code: String, text: String)
signal message_in(seat: int, id: int)
signal chat_in(msg: Dictionary)
signal taunt_in(taunt: Dictionary)
signal closed(reason: String)

enum Phase { OFF, JOINING, ROOM, LOADING, COUNTDOWN, RACING, RESULTS }

var cfg: Dictionary = {}
var link: NetClientLink
var phase := Phase.OFF
var seat := -1
var is_owner := false
var room: Dictionary = {}
var spec: Dictionary = {}
var offset_ms := 0.0            # authority clock = local clock + offset
var rtt_ms := 100.0
var go_local := 0.0             # the start in the local clock; INF before GO
var cars: Dictionary = {}       # seat -> NetBlend
var results: Dictionary = {}
var hello: Dictionary = {}
var _best_rtt := INF
var _pings := 0
var _next_ping := 0.0
var _last_send := -1000.0
var _now := 0.0
var _heard := 0.0
var _resume_until := 0.0
var _retry_at := 0.0
var _reconnect: Callable = Callable()     # () -> NetClientLink, for a new try after a drop


func _init(p_cfg: Dictionary) -> void:
	cfg = p_cfg
	go_local = INF


## Joins through `l`. `h` is the HELLO body: {v, hash, name, car, tier, pr, pass, tag}.
func join(l: NetClientLink, h: Dictionary, reconnect: Callable = Callable()) -> void:
	_attach(l)
	hello = h.duplicate()
	hello["v"] = int(cfg.protocol)
	phase = Phase.JOINING
	_reconnect = reconnect
	if l.is_up:
		_say_hello()


func _attach(l: NetClientLink) -> void:
	if link != null:
		link.packet.disconnect(_on_packet)
		link.connected.disconnect(_say_hello)
		link.disconnected.disconnect(_on_down)
	link = l
	link.packet.connect(_on_packet)
	link.connected.connect(_say_hello)
	link.disconnected.connect(_on_down)


func _say_hello() -> void:
	_heard = _now
	link.send(NetCodec.ctl(NetCodec.HELLO, hello))


func leave() -> void:
	if link != null and link.is_up:
		link.send(NetCodec.ctl(NetCodec.LEAVE))
		link.close()
	phase = Phase.OFF


func _on_down(reason: String) -> void:
	if phase == Phase.OFF:
		return
	if _reconnect.is_valid() and phase >= Phase.ROOM and phase != Phase.RESULTS:
		_resume_until = _now + float(cfg.reconnect_ms)
		_retry_at = _now + 500.0
		return
	phase = Phase.OFF
	closed.emit(reason)


## The authority's clock now.
func auth_ms() -> float:
	return _now + offset_ms


## Race time in ms; negative before the start.
func race_ms() -> float:
	return _now - go_local if go_local != INF else -INF


func poll(local_ms: float) -> void:
	_now = local_ms
	if link == null:
		return
	link.poll(local_ms)
	if phase == Phase.OFF:
		return
	if _resume_until > 0.0:   # the line dropped; try again for a short time and take the seat back
		if _now > _resume_until:
			_resume_until = 0.0
			phase = Phase.OFF
			closed.emit("lost")
		elif _now >= _retry_at:
			_retry_at = _now + 1000.0
			var l: NetClientLink = _reconnect.call()
			if l != null:
				_attach(l)
				if l.is_up:
					_say_hello()
		return
	if phase >= Phase.ROOM and _now >= _next_ping:
		_next_ping = _now + (150.0 if _pings < 8 else 2000.0)
		_pings += 1
		link.send(NetCodec.ctl(NetCodec.PING, {"c": _now, "rtt": rtt_ms}), false)
	if phase == Phase.COUNTDOWN and _now >= go_local:
		phase = Phase.RACING


func _on_packet(b: PackedByteArray) -> void:
	_heard = _now
	var type := NetCodec.type_of(b)
	match type:
		NetCodec.WELCOME:
			var d := NetCodec.body(b)
			seat = int(d.get("seat", -1))
			is_owner = bool(d.get("owner", false))
			room = d.get("room", {})
			_resume_until = 0.0
			if phase == Phase.JOINING:
				phase = Phase.ROOM
			welcomed.emit()
			room_changed.emit(room)
		NetCodec.ROOM:
			var d := NetCodec.body(b)
			if not d.is_empty():
				room = d
				for r: Dictionary in room.get("seats", []):
					if int(r.seat) == seat:
						is_owner = bool(r.owner)
				room_changed.emit(room)
		NetCodec.RACE:
			var d := NetCodec.body(b)
			if d.is_empty():
				return
			spec = d
			seat = int(d.get("you", seat))
			if phase != Phase.LOADING:
				cars.clear()
			phase = Phase.LOADING
			go_local = INF
			race_ready.emit(d)
		NetCodec.GO:
			var d := NetCodec.body(b)
			go_local = float(d.get("at", 0.0)) - offset_ms
			if phase == Phase.LOADING or phase == Phase.ROOM:
				phase = Phase.COUNTDOWN
			go.emit(go_local)
		NetCodec.PONG:
			var d := NetCodec.body(b)
			if d.is_empty():
				return
			var rtt := _now - float(d.get("c", _now))
			if rtt >= 0.0 and rtt < _best_rtt + 20.0:
				if rtt < _best_rtt:
					_best_rtt = rtt
				rtt_ms = rtt
				offset_ms = float(d.get("s", 0.0)) + rtt * 0.5 - _now
		NetCodec.STATES:
			if go_local == INF:
				return
			for st in NetCodec.unpack_states(b):
				var s := int(st.seat)
				if s == seat:
					continue
				if not cars.has(s):
					var nb := NetBlend.new()
					nb.configure(cfg)
					cars[s] = nb
				(cars[s] as NetBlend).feed(st, race_ms())
		NetCodec.RESULTS:
			var d := NetCodec.body(b)
			if not d.is_empty():
				results = d
				phase = Phase.RESULTS
				results_in.emit(d)
		NetCodec.MSG:
			var d := NetCodec.body(b)
			message_in.emit(int(d.get("seat", -1)), int(d.get("id", -1)))
		NetCodec.CHAT:
			var d := NetCodec.body(b)
			if not d.is_empty():
				chat_in.emit(d)
		NetCodec.TAUNT:
			var d := NetCodec.body(b)
			if not d.is_empty():
				taunt_in.emit(d)
		NetCodec.ERROR:
			var d := NetCodec.body(b)
			refused.emit(str(d.get("code", "")), str(d.get("text", "")))
			if str(d.get("code", "")) in ["version", "hash", "full", "busy", "tier", "pr", "car", "dropped", "slow"]:
				phase = Phase.OFF
				if link != null:
					link.close()


# --- sending ----------------------------------------------------------------------------------------------------------

func send_ready(on: bool, in_garage: bool = false) -> void:
	_send(NetCodec.ctl(NetCodec.SET, {"ready": false if in_garage else on, "in_garage": in_garage}))


func send_car_update(car_id: int, pr: float, parts: String) -> void:
	_send(NetCodec.ctl(NetCodec.CAR_UPDATE, {"car": car_id, "pr": pr, "parts": parts}))


func send_chat(text: String) -> void:
	_send(NetCodec.ctl(NetCodec.CHAT, {"text": text.strip_edges().left(120)}))


func send_taunt(d: Dictionary) -> void:
	_send(NetCodec.ctl(NetCodec.TAUNT, d))


func send_settings(d: Dictionary) -> void:
	_send(NetCodec.ctl(NetCodec.SETTINGS, d))


func send_start() -> void:
	_send(NetCodec.ctl(NetCodec.START))


func send_rematch() -> void:
	_send(NetCodec.ctl(NetCodec.REMATCH))


func send_loaded() -> void:
	_send(NetCodec.ctl(NetCodec.LOADED))


func send_cp(cp: int, lap: int) -> void:
	_send(NetCodec.ctl(NetCodec.CP, {"cp": cp, "lap": lap, "t": race_ms()}))


func send_finish(time_ms: float, points := 0.0, as_seat := -1) -> void:
	var d := {"t": roundi(time_ms), "points": points}
	if as_seat >= 0:
		d["seat"] = as_seat
	_send(NetCodec.ctl(NetCodec.FINISH, d))


func send_message(id: int) -> void:
	_send(NetCodec.ctl(NetCodec.MSG, {"id": id}))


## Own car (and, for the room owner, the AI cars with seat 100 and up). At most send_hz a second; true when sent.
func send_state(s: Dictionary, force := false) -> bool:
	if phase != Phase.RACING and phase != Phase.COUNTDOWN:
		return false
	if not force and _now - _last_send < 1000.0 / float(cfg.send_hz) - 1.0:
		return false
	_last_send = _now
	s["t"] = maxi(roundi(race_ms()), 0)
	_send(NetCodec.pack_state(s), false)
	return true


func send_ai_state(s: Dictionary) -> void:
	s["t"] = maxi(roundi(race_ms()), 0)
	_send(NetCodec.pack_state(s), false)


func _send(b: PackedByteArray, reliable := true) -> void:
	if link != null and link.is_up and _resume_until == 0.0:
		link.send(b, reliable)
