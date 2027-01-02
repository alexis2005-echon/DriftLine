class_name NetEnetServer
extends NetServerLink
## NET-09 a nearby room's server side: ENet over UDP on the host phone. Peers get numbers from 1.

var host := ENetConnection.new()
var _ids: Dictionary = {}      # address:port -> id
var _peers: Dictionary = {}    # id -> ENetPacketPeer
var _next := 1
var port := 0


func listen(p_port: int, max_peers := 7) -> Error:
	port = p_port
	return host.create_host_bound("*", p_port, max_peers, 2)


func poll(_now_ms: float) -> void:
	for guard in 64:
		var ev: Array = host.service(0)
		var kind: int = ev[0]
		if kind == ENetConnection.EVENT_NONE:
			return
		var peer: ENetPacketPeer = ev[1]
		var key := "%s:%d" % [peer.get_remote_address(), peer.get_remote_port()]
		match kind:
			ENetConnection.EVENT_CONNECT:
				var id := _next
				_next += 1
				_ids[key] = id
				_peers[id] = peer
				peer.set_timeout(2000, 4000, 8000)
				peer_connected.emit(id)
			ENetConnection.EVENT_DISCONNECT:
				var id: int = _ids.get(key, 0)
				_ids.erase(key)
				_peers.erase(id)
				if id > 0:
					peer_disconnected.emit(id)
			ENetConnection.EVENT_RECEIVE:
				var id: int = _ids.get(key, 0)
				var data := peer.get_packet()
				if id > 0:
					packet.emit(id, data)


func send(id: int, data: PackedByteArray, reliable := true) -> void:
	var p: ENetPacketPeer = _peers.get(id)
	if p != null:
		p.send(0 if reliable else 1, data, ENetPacketPeer.FLAG_RELIABLE if reliable else 0)


func close() -> void:
	for p: ENetPacketPeer in _peers.values():
		p.peer_disconnect_now()
	host.flush()
	host.destroy()
	_peers.clear()
	_ids.clear()
