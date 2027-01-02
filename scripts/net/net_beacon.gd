class_name NetBeacon
extends RefCounted
## NET-09 finding rooms on the same Wi-Fi: the host shouts a small UDP message once a second (port 47777), guests listen.
## Some phones and routers hide broadcasts; then the 4-character code (NetNames.nearby_code) still works, because the code
## is the end of the host's own address and the guest knows the start of its own.

var cfg: Dictionary
var _tx: PacketPeerUDP
var _rx: PacketPeerUDP
var _next_tx := 0.0
var found: Dictionary = {}     # "ip:port" -> {ip, port, name, mode, route, players, max, code, seen}


func _init(p_cfg: Dictionary) -> void:
	cfg = p_cfg


## The host: tell everybody. `info` = {name, mode, route, players, max, code, hash, app}.
func announce(info: Dictionary, now_ms: float) -> void:
	if now_ms < _next_tx:
		return
	_next_tx = now_ms + float(cfg.beacon_ms)
	if _tx == null:
		_tx = PacketPeerUDP.new()
		_tx.set_broadcast_enabled(true)
		_tx.set_dest_address("255.255.255.255", int(cfg.beacon_port))
	var d := info.duplicate()
	d["g"] = "driftline"
	d["port"] = int(cfg.port)
	_tx.put_packet(JSON.stringify(d).to_utf8_buffer())


func listen() -> Error:
	if _rx != null:
		return OK
	_rx = PacketPeerUDP.new()
	_rx.set_broadcast_enabled(true)
	return _rx.bind(int(cfg.beacon_port))


func poll(now_ms: float) -> void:
	if _rx != null:
		for guard in 32:
			if _rx.get_available_packet_count() <= 0:
				break
			var data := _rx.get_packet()
			var ip := _rx.get_packet_ip()
			var j := JSON.new()
			if j.parse(data.get_string_from_utf8()) != OK or not j.data is Dictionary or j.data.get("g", "") != "driftline":
				continue
			var d: Dictionary = j.data
			d["ip"] = ip
			d["seen"] = now_ms
			found["%s:%d" % [ip, int(d.get("port", 0))]] = d
	for k: String in found.keys():
		if now_ms - float(found[k].seen) > float(cfg.beacon_stale_ms):
			found.erase(k)


func stop() -> void:
	if _tx != null:
		_tx.close()
		_tx = null
	if _rx != null:
		_rx.close()
		_rx = null
	found.clear()


## This phone's private IPv4 address ("" if it has none).
static func local_ip() -> String:
	var best := ""
	for a: String in IP.get_local_addresses():
		var p := a.split(".")
		if p.size() != 4:
			continue
		var o0 := int(p[0])
		var o1 := int(p[1])
		if o0 == 192 and o1 == 168:
			return a
		if o0 == 10 or (o0 == 172 and o1 >= 16 and o1 <= 31):
			best = a
	return best
