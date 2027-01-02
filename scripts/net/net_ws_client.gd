class_name NetWsClient
extends NetClientLink
## NET-01 an internet player's link to the room server: a WebSocket (wss:// in the real service, ws:// only on one PC).
## Binary messages, the same bytes as nearby races. Gives up if the server does not answer in timeout_ms.

var ws := WebSocketPeer.new()
var url := ""
var timeout_ms := 8000.0
var _started := 0
var _closed := false


func open(p_url: String) -> Error:
	url = p_url
	_started = Time.get_ticks_msec()
	ws.inbound_buffer_size = 262144
	ws.outbound_buffer_size = 262144
	return ws.connect_to_url(url)


func poll(_now_ms: float) -> void:
	if _closed:
		return
	ws.poll()
	match ws.get_ready_state():
		WebSocketPeer.STATE_OPEN:
			if not is_up:
				is_up = true
				connected.emit()
			for guard in 64:
				if ws.get_available_packet_count() <= 0:
					break
				packet.emit(ws.get_packet())
		WebSocketPeer.STATE_CLOSED:
			var was := is_up
			is_up = false
			_closed = true
			disconnected.emit("closed" if was else "unreachable")
		_:
			if not is_up and Time.get_ticks_msec() - _started > timeout_ms:
				_closed = true
				ws.close()
				disconnected.emit("unreachable")


func send(data: PackedByteArray, _reliable := true) -> void:
	if is_up and not _closed:
		ws.send(data, WebSocketPeer.WRITE_MODE_BINARY)


func close() -> void:
	if not _closed:
		_closed = true
		ws.close()
	is_up = false
