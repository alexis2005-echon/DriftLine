class_name NetClientLink
extends RefCounted
## What one player hears and says: the authority only. Loop (tests, the host's own client), ENet and WebSocket implement it.

signal connected
signal disconnected(reason: String)
signal packet(data: PackedByteArray)

var is_up := false


func poll(_now_ms: float) -> void:
	pass


func send(_data: PackedByteArray, _reliable := true) -> void:
	pass


func close() -> void:
	pass
