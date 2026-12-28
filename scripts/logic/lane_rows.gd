class_name LaneRows
extends RefCounted
## GDM-29 the traffic of a Highway Run as numbers: rows of one or two cars over three lanes, all at one speed. A row the
## player left behind comes back ahead. Distances are along the road, not wrapped. Pure.

var cfg: Dictionary
var cars: Array[Dictionary] = []   # {s, lat, lane, row, passed, push, live}
var rng := RandomNumberGenerator.new()
var _free: Array = [0, 1, 2]       # free lanes of the last row
var gap_m := 45.0                  # between two rows
var _front := 0.0                  # where the last row is
var _row := 0


func setup(highway_cfg: Dictionary, tier: String, start_s: float, seed_value: int) -> void:
	cfg = highway_cfg
	gap_m = maxf(float(cfg.row_m), (float(cfg.tier_speed[tier]) - float(cfg.traffic_speed)) * float(cfg.row_s))
	rng.seed = seed_value
	_front = start_s + float(cfg.first_row_m) - gap_m
	for i in int(cfg.cars):
		cars.append({"s": -1000.0, "lat": 0.0, "lane": 0, "row": -1, "passed": true, "push": 0.0, "live": false})
	_fill(start_s)


## Blocked lanes of the next row: always a free one, and from every free lane of the row before one is at most a lane away.
static func next_blocked(free_before: Array, rng_: RandomNumberGenerator, two_share: float) -> Array:
	var options: Array = [[0], [1], [2]]
	if rng_.randf() < two_share:
		options = [[0, 1], [0, 2], [1, 2]].filter(func(b: Array) -> bool: return reachable(free_before, free_of(b)))
		if options.is_empty():
			options = [[0], [2]]
	return options[rng_.randi() % options.size()]


static func free_of(blocked: Array) -> Array:
	return [0, 1, 2].filter(func(l: int) -> bool: return not blocked.has(l))


static func reachable(before: Array, after: Array) -> bool:
	return before.all(func(a: int) -> bool: return after.any(func(b: int) -> bool: return absi(a - b) <= 1))


func _fill(player_s: float) -> void:
	while true:
		var spare := cars.filter(func(c: Dictionary) -> bool: return not c.live)
		if spare.size() < 2:
			return
		var blocked := next_blocked(_free, rng, float(cfg.two_share))
		_free = free_of(blocked)
		_front = maxf(_front + gap_m, player_s + float(cfg.appear_m) if _row > 0 and spare.size() < cars.size() else 0.0)
		_row += 1
		for i in blocked.size():
			var c: Dictionary = spare[i]
			c.lane = blocked[i]
			c.lat = float(cfg.lanes_m[c.lane])
			c.s = _front + rng.randf_range(-3.0, 3.0)
			c.row = _row
			c.passed = false
			c.push = 0.0
			c.live = true


## Moves everything and says what happened: [{kind: "near" | "touch", car, side}]. player_lat: + = right.
func tick(dt: float, player_s: float, player_lat: float, player_speed: float) -> Array:
	var events: Array = []
	var v := float(cfg.traffic_speed)
	_front += v * dt
	for i in cars.size():
		var c := cars[i]
		if not c.live:
			continue
		var ahead: float = c.s - player_s
		c.s += (v if ahead > 0.0 or ahead < -16.0 else minf(v, player_speed)) * dt   # nobody drives into the back of the player
		c.lat += float(c.push) * dt
		c.push = move_toward(float(c.push), 0.0, 12.0 * dt)
		ahead = c.s - player_s
		var side: float = c.lat - player_lat
		if not c.passed:
			if absf(ahead) < float(cfg.touch_len_m) and absf(side) < float(cfg.touch_m):
				c.passed = true
				c.push = (signf(side) if side != 0.0 else 1.0) * 7.0
				events.append({"kind": "touch", "car": i, "side": side})
			elif ahead < 0.0:
				c.passed = true
				if HighwayScore.is_near_miss(side, player_speed - v, cfg):
					events.append({"kind": "near", "car": i, "side": side})
		if ahead < -float(cfg.gone_m):
			c.live = false
	_fill(player_s)
	return events
