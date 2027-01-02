class_name NetServerLink
extends RefCounted
## What the authority hears and says: many peers by number. ENet (nearby) and the test hub implement it. The internet's
## authority is the Durable Object, which speaks the same bytes, so this class has no WebSocket kind.

signal peer_connected(peer: int)
signal peer_disconnected(peer: int)
signal packet(peer: int, data: PackedByteArray)


## Called every frame. now_ms is the authority's clock; real links ignore it.
func poll(_now_ms: float) -> void:
	pass


func send(_peer: int, _data: PackedByteArray, _reliable := true) -> void:
	pass


func close() -> void:
	pass
