class_name NetEnetClient
extends NetClientLink
## NET-09 a guest's side of a nearby room.

var host := ENetConnection.new()
var _peer: ENetPacketPeer
var _tried_at := 0.0
var timeout_ms := 5000.0


func connect_to(address: String, port: int) -> Error:
	var e := host.create_host(1, 2)
	if e != OK:
		return e
	_peer = host.connect_to_host(address, port, 2)
	if _peer == null:
		return ERR_CANT_CONNECT
	_tried_at = Time.get_ticks_msec()
	return OK


func poll(_now_ms: float) -> void:
	for guard in 64:
		var ev: Array = host.service(0)
		var kind: int = ev[0]
		if kind == ENetConnection.EVENT_NONE:
			break
		match kind:
			ENetConnection.EVENT_CONNECT:
				is_up = true
				_peer.set_timeout(2000, 4000, 8000)
				connected.emit()
			ENetConnection.EVENT_DISCONNECT:
				var was := is_up
				is_up = false
				disconnected.emit("closed" if was else "unreachable")
				return
			ENetConnection.EVENT_RECEIVE:
				packet.emit((ev[1] as ENetPacketPeer).get_packet())
	if not is_up and _peer != null and Time.get_ticks_msec() - _tried_at > timeout_ms:
		_peer.peer_disconnect_now()
		_peer = null
		disconnected.emit("unreachable")


func send(data: PackedByteArray, reliable := true) -> void:
	if is_up and _peer != null:
		_peer.send(0 if reliable else 1, data, ENetPacketPeer.FLAG_RELIABLE if reliable else 0)


func close() -> void:
	if _peer != null:
		_peer.peer_disconnect_now()
	host.flush()
	host.destroy()
	is_up = false
	_peer = null
