extends RefCounted
## Test rig: one referee, a loopback hub with trouble and any number of clients, on a virtual clock. Each client's own
## clock starts at a different origin, as two phones' clocks do.

var cfg: Dictionary
var hub := NetLoopHub.new()
var ref: NetReferee
var clients: Array[NetClient] = []
var links: Array = []
var now := 1000.0
var origins: Array[float] = []
const RADIUS := 1000.0 / TAU
var road := {"length": 1000.0, "closed": true, "laps": 2, "cps": [{"s": 250.0, "x": 0.0, "y": RADIUS}, {"s": 500.0, "x": -RADIUS, "y": 0.0}, {"s": 750.0, "x": 0.0, "y": -RADIUS}]}


## A car on the round test road: `d` metres driven in all, at heading and speed along the circle.
static func on_road(seat: int, d: float, speed: float) -> Dictionary:
	var th := fmod(d, 1000.0) / 1000.0 * TAU
	return {"seat": seat, "x": RADIUS * cos(th), "y": RADIUS * sin(th), "h": th + PI * 0.5, "vx": -sin(th) * speed, "vy": cos(th) * speed, "steer": 0.0, "flags": 0, "s": fmod(d, 1000.0), "lap": int(d / 1000.0), "hp": 255}


func _init(seed_value := 11) -> void:
	cfg = JsonData.load_file("res://data/net.json")
	ref = NetReferee.new(cfg, seed_value)
	ref.send = func(peer: int, b: PackedByteArray) -> void: hub.send(peer, b)
	ref.car_of = func(id: int) -> Dictionary: return {} if id <= 0 else {"tier": "F", "pr": 100.0, "top_speed": 50.0}
	ref.road_of = func(_r: String) -> Dictionary: return road
	hub.packet.connect(func(p: int, d: PackedByteArray) -> void: ref.on_packet(p, d, now))
	hub.peer_disconnected.connect(func(p: int) -> void: ref.peer_lost(p, now))


func add(player_name: String, car := 5, trouble := true) -> NetClient:
	var c := NetClient.new(cfg)
	var l := hub.connect_client(trouble)
	var at := clients.size()
	origins.append(float(at) * 7777.0 + 123.0)
	clients.append(c)
	links.append(l)
	c.join(l, {"hash": str(ref.room.hash), "name": player_name, "car": car, "tier": "F", "pr": 100.0, "pass": "p%d" % at, "tag": 1234 + at})
	return c


func local(i: int) -> float:
	return now + origins[i]


func step(ms := 16.0) -> void:
	now += ms
	hub.poll(now)
	for i in clients.size():
		clients[i].poll(local(i))
	ref.tick(now)


func run(ms: float, dt := 16.0) -> void:
	var t := 0.0
	while t < ms:
		step(dt)
		t += dt


func until(cond: Callable, max_ms := 10000.0) -> bool:
	var t := 0.0
	while t < max_ms:
		if cond.call():
			return true
		step()
		t += 16.0
	return cond.call()
