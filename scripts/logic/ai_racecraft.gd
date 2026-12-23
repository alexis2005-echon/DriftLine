class_name AiRacecraft
extends RefCounted
## SYS-03 how a rival treats the cars around it: follow without contact, pick a side and pass, hold its width alongside,
## and (tiers A and S) one defending move per straight. Pure; numbers in data/ai.json -> racecraft.

var look_m := 14.0
var look_s := 1.2
var block_m := 2.6          # a car this close sideways is in the way
var pass_sep_m := 3.2
var side_min_m := 2.8       # centres when alongside (collision circles touch at 2.0 m)
var side_len_m := 5.5       # "alongside" along the road
var follow_gap_m := 7.0
var follow_gain := 0.8
var clear_m := 6.0          # this far past the other car, merge back
var room_lost_s := 0.5      # hysteresis before giving up a side
var straight_kappa := 0.01
var defend_range_m := 14.0

var aggression := 0.5
var may_defend := false
var target := -1            # the car being passed
var side := 0               # +1 right of it, -1 left
var speed_cap := INF
var pace := 0.0             # the speed this car would do on an empty road
var _lost := 0.0
var _defending := false
var _defended := false
var _defend_lat := 0.0


func configure(cfg: Dictionary) -> void:
	look_m = float(cfg.get("look_m", look_m))
	look_s = float(cfg.get("look_s", look_s))
	block_m = float(cfg.get("block_m", block_m))
	pass_sep_m = float(cfg.get("pass_sep_m", pass_sep_m))
	side_min_m = float(cfg.get("side_min_m", side_min_m))
	side_len_m = float(cfg.get("side_len_m", side_len_m))
	follow_gap_m = float(cfg.get("follow_gap_m", follow_gap_m))
	follow_gain = float(cfg.get("follow_gain", follow_gain))
	clear_m = float(cfg.get("clear_m", clear_m))
	room_lost_s = float(cfg.get("room_lost_s", room_lost_s))
	straight_kappa = float(cfg.get("straight_kappa", straight_kappa))
	defend_range_m = float(cfg.get("defend_range_m", defend_range_m))


## Which side of a car to pass on: +1 right, -1 left, 0 no room. limit: furthest from the centre; inside: the side of
## the next corner's apex (+1 right, -1 left, 0 straight ahead), taken first when it has room.
static func choose_side(other_lat: float, limit: float, sep: float, inside: int) -> int:
	var right := other_lat + sep <= limit
	var left := other_lat - sep >= -limit
	if inside > 0 and right:
		return 1
	if inside < 0 and left:
		return -1
	if right and left:
		return 1 if other_lat <= 0.0 else -1   # the side with more space
	return 1 if right else (-1 if left else 0)


## Speed that closes on the car ahead down to the wanted gap and then matches it.
static func follow_speed(other_speed: float, gap: float, want_gap: float, gain: float) -> float:
	return maxf(other_speed + (gap - want_gap) * gain, 0.0)


## The sideways place (from the centre) this car wants, given the place it would take on an empty road (base) and the
## signed curvature coming up. Also sets speed_cap (INF when nothing is in the way).
func plan(field: AiField, me: int, base: float, kappa: float, limit: float, dt: float) -> float:
	var my_lat := field.lat[me]
	var spd := field.speed[me]
	var look := maxf(look_m, spd * look_s)
	var want := base
	speed_cap = INF
	if target >= 0:
		var g := field.gap(me, target)
		var fits := absf(field.lat[target] + side * pass_sep_m) <= limit + 0.3
		_lost = 0.0 if fits else _lost + dt
		if g < -clear_m or g > look + 10.0 or _lost > room_lost_s:
			target = -1
	if target < 0:
		var ahead := -1
		var near := look
		for j in field.count:
			var g := field.gap(me, j)
			if j != me and g > 0.0 and g < near and minf(absf(field.lat[j] - my_lat), absf(field.lat[j] - base)) < block_m:
				ahead = j
				near = g
		if ahead >= 0 and maxf(spd, pace) > field.speed[ahead] + lerpf(1.5, 0.0, aggression):
			var inside := 0 if absf(kappa) < straight_kappa else (1 if kappa > 0.0 else -1)
			var pick := choose_side(field.lat[ahead], limit, pass_sep_m, inside)
			if pick != 0:
				target = ahead
				side = pick
				_lost = 0.0
	if target >= 0:
		want = clampf(field.lat[target] + side * pass_sep_m, -limit, limit)
	elif may_defend:
		want = _defend(field, me, want, kappa)
	var gap_wanted := follow_gap_m * lerpf(1.2, 0.85, aggression)
	for j in field.count:
		if j == me:
			continue
		var g := field.gap(me, j)
		var other := field.lat[j]
		if absf(g) < side_len_m:
			var away := signf(my_lat - other)
			if away == 0.0:
				away = 1.0 if me > j else -1.0
			if (want - other) * away < side_min_m:
				want = clampf(other + away * side_min_m, -limit, limit)
				if g > 0.0 and absf(want - other) < side_min_m - 0.3:
					speed_cap = minf(speed_cap, maxf(field.speed[j] - 2.0, 4.0))   # squeezed at the edge: drop back, never stop
		if g > 0.0 and g < look and (absf(other - my_lat) < block_m or (absf(other - want) < block_m and g < gap_wanted * 1.5)):
			speed_cap = minf(speed_cap, follow_speed(field.speed[j], g, gap_wanted, follow_gain))
	return want


## One move towards a faster car close behind, once per straight; a corner ends it.
func _defend(field: AiField, me: int, base: float, kappa: float) -> float:
	if absf(kappa) >= straight_kappa:
		_defending = false
		_defended = false
		return base
	if not _defended:
		var chaser := -1
		for j in field.count:
			if j == me:
				continue
			var g := field.gap(me, j)
			if absf(g) < side_len_m:
				return base   # someone is alongside: no swerving
			if g < 0.0 and g > -defend_range_m and field.speed[j] > field.speed[me] + 1.0:
				chaser = j
		if chaser >= 0:
			_defending = true
			_defended = true
			_defend_lat = field.lat[chaser]
	return lerpf(base, _defend_lat, 0.8) if _defending else base
