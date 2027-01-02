class_name NetLoopHub
extends NetServerLink
## An authority and its players in one process, with a delay, loss and duplicates that tests can turn up. The host's own
## client uses it too, with no trouble added. Driven by poll(now_ms); nothing here reads a real clock.

var delay_ms := 0.0
var jitter_ms := 0.0
var loss := 0.0
var dup := 0.0
var _rng := RandomNumberGenerator.new()
var _clients: Dictionary = {}     # peer -> Client
var _queue: Array = []            # [due_ms, to_server(bool), peer, data]
var _next := 1
var _now := 0.0


class Client extends NetClientLink:
	var hub: NetLoopHub
	var peer := 0
	var quiet := false     # true = the line is cut: nothing in, nothing out

	func send(data: PackedByteArray, _reliable := true) -> void:
		if is_up and not quiet:
			hub._post(true, peer, data)

	func close() -> void:
		if is_up:
			is_up = false
			hub._drop(peer)
			disconnected.emit("closed")


func _init(seed_value := 7) -> void:
	_rng.seed = seed_value


## A new player's link. It is up at once (a loopback needs no handshake).
func connect_client(trouble := true) -> Client:
	var c := Client.new()
	c.hub = self
	c.peer = _next
	_next += 1
	c.is_up = true
	c.set_meta("trouble", trouble)
	_clients[c.peer] = c
	peer_connected.emit(c.peer)
	c.connected.emit()
	return c


func _drop(peer: int) -> void:
	_clients.erase(peer)
	peer_disconnected.emit(peer)


func _post(to_server: bool, peer: int, data: PackedByteArray) -> void:
	var c: Client = _clients.get(peer)
	if c == null:
		return
	var rough: bool = c.get_meta("trouble", true)
	if rough and loss > 0.0 and _rng.randf() < loss:
		return
	var n := 2 if rough and dup > 0.0 and _rng.randf() < dup else 1
	for i in n:
		var d := (delay_ms + _rng.randf() * jitter_ms) if rough else 0.0
		_queue.append([_now + d, to_server, peer, data])


func send(peer: int, data: PackedByteArray, _reliable := true) -> void:
	var c: Client = _clients.get(peer)
	if c != null and not c.quiet:
		_post(false, peer, data)


## Cut or restore one player's line without closing it (a tunnel, a dead spot).
func cut(peer: int, on: bool) -> void:
	if _clients.has(peer):
		_clients[peer].quiet = on
		if on:
			_queue = _queue.filter(func(q: Array) -> bool: return int(q[2]) != peer)


func poll(now_ms: float) -> void:
	_now = now_ms
	_queue.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	while not _queue.is_empty() and float(_queue[0][0]) <= now_ms:
		var q: Array = _queue.pop_front()
		var c: Client = _clients.get(int(q[2]))
		if c == null or c.quiet:
			continue
		if bool(q[1]):
			packet.emit(int(q[2]), q[3])
		else:
			c.packet.emit(q[3])


func close() -> void:
	for p: int in _clients.keys():
		(_clients[p] as Client).close()
