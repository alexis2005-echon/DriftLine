class_name NetHost
extends RefCounted
## NET-09 the host phone of a nearby race: the referee, an ENet server for the guests, the beacon, and a loopback link
## for the host's own client. Driven by poll(now_ms). Peer numbers: the host's own client 1.., ENet guests 1000 and up.

var cfg: Dictionary
var ref: NetReferee
var hub := NetLoopHub.new()
var enet := NetEnetServer.new()
var beacon: NetBeacon
var host_name := ""
var running := false
var local_ip := ""
var code := ""
var _now := 0.0


func _init(p_cfg: Dictionary, road_of: Callable, car_of: Callable) -> void:
	cfg = p_cfg
	ref = NetReferee.new(cfg)
	ref.road_of = road_of
	ref.car_of = car_of
	ref.send = _route
	beacon = NetBeacon.new(cfg)
	hub.packet.connect(func(p: int, d: PackedByteArray) -> void: ref.on_packet(p, d, _now))
	hub.peer_disconnected.connect(func(p: int) -> void: ref.peer_lost(p, _now))
	enet.packet.connect(func(p: int, d: PackedByteArray) -> void: ref.on_packet(p + 1000, d, _now))
	enet.peer_disconnected.connect(func(p: int) -> void: ref.peer_lost(p + 1000, _now))


func _route(peer: int, b: PackedByteArray) -> void:
	if peer >= 1000:
		enet.send(peer - 1000, b)
	else:
		hub.send(peer, b)


## Opens the room. app / hash: this phone's version, which guests must match.
func start(p_name: String, app: String, hash: String) -> Error:
	host_name = p_name
	ref.room.app = app
	ref.room.hash = hash
	var e := enet.listen(int(cfg.port))
	if e != OK:
		return e
	local_ip = NetBeacon.local_ip()
	code = NetNames.nearby_code(local_ip, str(cfg.code_chars)) if local_ip != "" else ""
	ref.room.code = code if code != "" else ref.room.code
	running = true
	return OK


## The host's own player, with no trouble on the line.
func local_client() -> NetClientLink:
	return hub.connect_client(false)


func poll(now_ms: float) -> void:
	_now = now_ms
	if not running:
		return
	hub.poll(now_ms)
	enet.poll(now_ms)
	ref.tick(now_ms)
	if ref.phase == NetReferee.Phase.ROOM and ref.humans() > 0:
		beacon.announce({"name": host_name, "mode": ref.room.mode, "route": ref.room.route, "players": ref.humans(), "max": ref.max_seats(),
			"code": code, "hash": ref.room.hash, "app": ref.room.app, "tier": ref.room.tier}, now_ms)


func stop() -> void:
	running = false
	beacon.stop()
	enet.close()
	hub.close()
