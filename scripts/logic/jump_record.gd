class_name JumpRecord
extends RefCounted
## How far the player jumps off the drops of The Steps, along the ground. A jump counts when the car lands on the road
## and is not put back within reset_s. The longest is kept per car tier on the device; it pays nothing.
## Numbers: data/physics.json -> jump_record.

var best := 0.0          # the longest for this tier
var _pending := 0.0      # a jump waiting to count
var _wait := 0.0
var _resets := 0
var _raised: RaisedRoads
var _cfg: Dictionary = {}


static func config() -> Dictionary:
	return JsonData.load_file("res://data/physics.json").jump_record


## Whether a route runs over the road the record is taken on.
static func on_route(map_id: String, route_id: String) -> bool:
	var cfg := config()
	if map_id != str(cfg.map):
		return false
	for r: Dictionary in MapSet.of(map_id).get("raised", []):
		if str(r.id) == str(cfg.road):
			return (MapPack.route_def(MapPack.definition(map_id), route_id).get("edges", []) as Array).any(
					func(e: Array) -> bool: return int(e[0]) == int(r.edge))
	return false


static func text(metres: float) -> String:
	return "%d m" % roundi(metres)


## Null when this map has no such road.
static func make(track: Track, p_best: float) -> JumpRecord:
	var cfg := config()
	if track.map_id != str(cfg.map) or track.raised == null:
		return null
	var out := JumpRecord.new()
	out._raised = track.raised
	out._cfg = cfg
	out.best = p_best
	return out


## Whether a flight that began at `from` and ended at `to` was off one of the drops and landed on the road.
func counts(from: Vector2, to: Vector2, road_lat: float, road_half: float) -> bool:
	if road_lat > road_half:
		return false
	for road in _raised.roads:
		if str(road.id) != str(_cfg.road):
			continue
		var off := RaisedRoads.on_line(road, from)
		var down := RaisedRoads.on_line(road, to)
		if float(off[1]) > float(road.half_w) or float(down[1]) > road_half:
			return false
		return (road.lips as Array).any(func(lip: float) -> bool: return absf(float(off[0]) - lip) <= float(_cfg.lip_window_m))
	return false


## The player's car has just landed. Returns the metres to show, or 0 when this was not a jump that counts.
func landed(sim: VehicleSim) -> float:
	if not counts(sim.air.takeoff_pos, sim.model.pos, sim.road_lat, sim.track.road_width * 0.5):
		return 0.0
	_pending = sim.landed_m
	_wait = float(_cfg.reset_s)
	_resets = sim.respawns
	return _pending


## Every step. Returns the metres of a new record once it stands, else 0.
func tick(sim: VehicleSim, dt: float) -> float:
	if _pending <= 0.0:
		return 0.0
	if sim.respawns != _resets or sim.respawn_reason != "":
		_pending = 0.0
		return 0.0
	_wait -= dt
	if _wait > 0.0:
		return 0.0
	var metres := _pending
	_pending = 0.0
	if roundi(metres) <= roundi(best):
		return 0.0
	best = metres
	return metres
