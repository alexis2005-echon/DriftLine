class_name NetRoads
extends RefCounted
## NET-06 what the referee needs of a road: its length, whether it is a circuit, and where the checkpoints are. Read from
## the same track data the race uses, without the meshes. Cached.

static var _cache: Dictionary = {}


static func of(spec: String) -> Dictionary:
	if _cache.has(spec):
		return _cache[spec]
	if not MapPack.exists(spec.get_slice(":", 0)):
		return {}
	var track := Track.new()
	track.load_from(Config.track_data(spec), false)
	var cps: Array = []
	for s in track.checkpoints_s:
		var p := track.main.pos_at_s(float(s))
		cps.append({"s": float(s), "x": p.x, "y": p.y})
	var out := {"length": track.main.length, "closed": track.closed, "laps": track.laps, "cps": cps}
	track.free()
	_cache[spec] = out
	return out
