extends SceneTree
## NET-09 two copies of the game on one PC, no race: `--script tools/net_probe.gd -- role=host` and `-- role=join`.
## The host opens a room and waits for one guest, both ready up, the host starts, both load and see the countdown, send
## a few seconds of states and finish. Each side prints PROBE lines and exits 0 when it saw what it should, 2 if not.
## Optional: delay=ms loss=0..1 (a bad line on the guest's own packets, via a loopback proxy is not used here: this
## probes the real ENet and UDP path only).

var _role := "host"
var _cfg: Dictionary
var _host: NetHost
var _client: NetClient
var _beacon: NetBeacon
var _t0 := 0
var _said := {}
var _states := 0
var _ip := "127.0.0.1"
var _sent := 0
var _done_at := 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("role="):
			_role = a.substr(5)
		if a.begins_with("ip="):
			_ip = a.substr(3)
	_cfg = JsonData.load_file("res://data/net.json")
	_t0 = Time.get_ticks_msec()
	var hello := {"hash": "probe", "app": "t", "name": _role.capitalize(), "car": 5, "tier": "F", "pr": 100.0, "pass": _role + "-pass", "tag": 4321}
	if _role == "host":
		_host = NetHost.new(_cfg, func(_r: String) -> Dictionary: return {}, func(_id: int) -> Dictionary: return {"tier": "F", "pr": 100.0, "top_speed": 60.0})
		_host.ref.cfg = _cfg
		var e := _host.start("Host", "t", "probe")
		print("PROBE host listen ", e, " ip ", _host.local_ip, " code ", _host.code)
		_client = NetClient.new(_cfg)
		_client.join(_host.local_client(), hello)
	else:
		_beacon = NetBeacon.new(_cfg)
		print("PROBE beacon listen ", _beacon.listen())
		var l := NetEnetClient.new()
		print("PROBE connect ", l.connect_to(_ip, int(_cfg.port)))
		_client = NetClient.new(_cfg)
		_client.join(l, hello)
	_client.race_ready.connect(func(_s: Dictionary) -> void: _say("race_ready"))
	_client.go.connect(func(_at: float) -> void: _say("go"))
	_client.results_in.connect(func(r: Dictionary) -> void:
		_say("results")
		var order: Array = []
		for row: Dictionary in r.rows:
			order.append(int(row.seat))
		print("PROBE order ", order, " verified ", r.rows.map(func(x: Dictionary) -> bool: return x.verified)))
	_client.refused.connect(func(code: String, text: String) -> void: print("PROBE ", _role, " refused ", code, " ", text))
	_client.room_changed.connect(func(r: Dictionary) -> void: print("PROBE ", _role, " room ", (r.get("seats", []) as Array).map(func(x: Dictionary) -> String: return "%s:%s" % [x.name, x.ready])))
	_client.welcomed.connect(func() -> void: _say("welcomed"))
	_client.closed.connect(func(why: String) -> void: _say("closed " + why))


func _say(what: String) -> void:
	if not _said.has(what):
		_said[what] = true
		print("PROBE %s %s at %d ms" % [_role, what, Time.get_ticks_msec() - _t0])


func _process(_dt: float) -> bool:
	var now := float(Time.get_ticks_msec())
	if _host != null:
		_host.poll(now)
	if _beacon != null:
		_beacon.poll(now)
		if not _beacon.found.is_empty():
			_say("beacon " + str(_beacon.found.keys()))
	_client.poll(now)
	var c := _client
	if _role == "host":
		if _host.ref.humans() == 2 and c.phase == NetClient.Phase.ROOM and not _said.has("start_sent") and (c.room.get("seats", []) as Array).size() == 2 and (c.room.get("seats", []) as Array).all(func(x: Dictionary) -> bool: return x.ready):
			_say("start_sent")
			c.send_settings({"ai": false, "laps": 1, "route": "probe"})
			c.send_start()   # the guest readies up by itself
	else:
		if c.phase == NetClient.Phase.ROOM and not _said.has("ready_sent"):
			_say("ready_sent")
			c.send_ready(true)
	if c.phase == NetClient.Phase.LOADING and not _said.has("loaded"):
		_say("loaded")
		c.send_loaded()
	if c.phase == NetClient.Phase.RACING:
		var t := c.race_ms() / 1000.0
		var sp := 30.0 if _role == "host" else 25.0
		c.send_state({"seat": c.seat, "x": sp * t, "y": 0.0, "h": 0.0, "vx": sp, "vy": 0.0, "steer": 0.0, "flags": 0, "s": sp * t, "lap": 0, "hp": 255})
		for k: int in c.cars:
			_states += 1
		if t > 3.0 and not _said.has("finished"):
			_say("finished")
			c.send_finish(t * 1000.0)
	if c.phase == NetClient.Phase.RESULTS:
		if _done_at == 0:
			_done_at = Time.get_ticks_msec() + 800
		elif Time.get_ticks_msec() > _done_at:
			print("PROBE %s states seen %d, rtt %.1f, offset %.1f" % [_role, _states, c.rtt_ms, c.offset_ms])
			var ok := _states > 20
			if _host != null:
				_host.stop()
			quit(0 if ok else 2)
	if Time.get_ticks_msec() - _t0 > 40000:
		print("PROBE ", _role, " timeout, phase ", c.phase, " said ", _said.keys())
		quit(2)
	return false
