class_name PoliceRules
extends RefCounted
## GDM-31: when the police join a race, how the heat rises, and where a roadblock or a spike strip may stand. Pure. Numbers:
## data/police.json.

static var _cfg: Dictionary = {}


static func config() -> Dictionary:
	if _cfg.is_empty():
		_cfg = JsonData.load_file("res://data/police.json")
	return _cfg


## Whether the police wait on a route ("map:route"); rolled into the profile the first time it is asked for. Save after it.
static func for_route(p: Profile, spec: String, night: bool, rng: RandomNumberGenerator) -> bool:
	if not spec.get_slice(":", 0) in config().maps:
		return false
	if not p.police.has(spec):
		p.police[spec] = rng.randf() < float(config().roll.night if night else config().roll.day)
	return bool(p.police[spec])


## Highest heat level allowed for a single tier: F/D -> 1, C/B -> 2, A/S -> 3.
static func max_heat_for_tier(tier: String) -> int:
	if tier in ["A", "S"]:
		return 3
	if tier in ["C", "B"]:
		return 2
	return 1


## Highest heat level unlocked by the player's profile progression (never exceeds unlocked tier).
static func unlocked_heat(p: Profile, tiers: Dictionary) -> int:
	if p == null:
		return 1
	var order: Array = tiers.get("order", ["F", "D", "C", "B", "A", "S"])
	var best := "F"
	for t in order:
		var ts := str(t)
		if p.licences.has(ts) or Economy.tier_unlocked(p.level, ts, tiers):
			best = ts
	return max_heat_for_tier(best)


## Continuous heat meter (0.0..3.0): rises with active evasion duration and police damage caused by player,
## strictly clamped so heat can never exceed `cap`. Returns {meter, heat}.
static func advance_heat(meter: float, dt: float, evading: bool, damage_gain: float, cap: int) -> Dictionary:
	var hc: Dictionary = config().heat
	var max_m := float(clampi(cap, 0, 3))
	var next_m := meter
	if cap > 0:
		if evading:
			next_m += dt * float(hc.get("evasion_per_s", 0.025))
		if damage_gain > 0.0:
			next_m += damage_gain
	next_m = clampf(next_m, 0.0, max_m)
	var h := clampi(int(floor(next_m)) + (1 if next_m > 0.001 and next_m < 1.0 else 0), 0, cap)
	# Threshold mapping: 0 -> 0, [0.001, 1.0) -> 1, [1.0, 2.0) -> 2, >= 2.0 -> 3
	if next_m <= 0.001:
		h = 0
	elif next_m < 1.0:
		h = 1
	elif next_m < 2.0:
		h = 2
	else:
		h = 3
	h = mini(h, cap)
	return {"meter": next_m, "heat": h}


## The heat a moment later. t: since the start; since: when this heat began; hit: the player just hit a police car.
static func next_heat(heat: int, t: float, since: float, hit: bool, last_lap: bool, most: int = 3) -> int:
	if heat >= most:
		return heat
	var due := t - (since if heat > 0 else 0.0) >= float(config().heat.at_s[heat])
	if due or (heat == 1 and hit) or (heat == 2 and last_lap):
		return heat + 1
	return heat


## Every place (s) on a path where a roadblock or strip may stand: open road, seen from view_m away, no tight corner, off
## bridges, clear of the start and the finish.
static func spots(path: PathSamples, on_bridge: Callable = Callable(), c: Dictionary = config().spot) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var s := float(c.start_m)
	var last := -INF
	while s < path.length - float(c.finish_m):
		if s - last >= float(c.apart_m) and open_at(path, s, c) and not (on_bridge.is_valid() and bool(on_bridge.call(path.pos_at_s(s)))):
			out.append(s)
			last = s
		s += 5.0
	return out


static func open_at(path: PathSamples, s: float, c: Dictionary) -> bool:
	var o := -float(c.view_m)
	while o <= float(c.past_m):
		var at := s + o
		if path.closed or (at >= 0.0 and at < path.length):
			if absf(path.kappas[path.index_at_s(fposmod(at, path.length))]) > 1.0 / float(c.min_radius_m):
				return false
		o += 5.0
	return absf(wrapf(path.heading_at_s(s) - path.heading_at_s(maxf(s - float(c.view_m), 0.0)), -PI, PI)) < float(c.max_turn)


## The free side at s: that of the racing line, so the way through is the way most cars already take. +1 right, -1 left.
static func free_side(path: PathSamples, s: float) -> int:
	var i := path.index_at_s(s)
	var line := path.line_offsets[i] if i < path.line_offsets.size() else 0.0
	return -1 if line < 0.0 else 1


## What stands on the road, across it, for a free side: [from, to] in metres from the centre.
static func blocked(side: int, half_road: float) -> Vector2:
	var edge := half_road - float(config().gap_m)
	return Vector2(-half_road, edge) if side > 0 else Vector2(-edge, half_road)


static func gap_lat(side: int, half_road: float) -> float:
	return side * (half_road - float(config().gap_m) * 0.5)


## The next spot at least `ahead` and at most `far` metres in front of s; -1.0 when there is none.
static func next_spot(list: PackedFloat32Array, s: float, ahead: float, far: float, length: float, closed: bool) -> float:
	var best := -1.0
	var near := far
	for p in list:
		var d := fposmod(p - s, length) if closed else p - s
		if d >= ahead and d <= near:
			near = d
			best = p
	return best
