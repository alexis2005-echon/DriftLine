class_name GutterRun
extends RefCounted
## ENV-18 / GDM-40: one car in a gutter, the same code for every car. In the channel the car is held on its line, gains
## speed once and can turn with more grip; steering away, the handbrake, the end or too much speed takes it out.
## Numbers: data/gutters.json. A tick allocates nothing.

var active := -1        # the gutter it rides; -1 = none
var event := ""         # "enter" (with the speed) | "ride" (without) | "miss" | "thrown" | "leave"; the race reads and clears it
var side := 0.0         # +1 the gutter is on the car's right, -1 on its left

var _cfg: Dictionary = GutterFinder.config()
var _enter: Dictionary = _cfg.enter
var _used := -1         # the gutter that has given its speed: no second time on the same pass
var _missed := -1       # the gutter just jolted over
var _seg := 0           # the piece of the line, pts[_seg] to pts[_seg + 1]
var _along := 0.0       # metres into that piece, in the direction of travel
var _dir := 1           # +1 in the order of the points, -1 against it
var _time := 0.0
var _entry := 0.0       # speed on the way in; 0 = this ride gives none
var _off := Vector2.ZERO   # what is left of the way from the car to its line


## Seconds in the gutter being ridden, -1 when in none.
func held() -> float:
	return _time if active >= 0 else -1.0


## A lesson after three missed tries: easier to get into.
func ease() -> void:
	_enter = _enter.duplicate()
	_enter.min_kmh = 25.0
	_enter.max_angle_deg = 20.0
	_enter.wheel_window_m = 0.6


func reset() -> void:
	active = -1
	event = ""
	_used = -1
	_missed = -1


## Looks for a gutter under the inside wheels and takes it when the car is fit to.
func try_enter(model: CarModel, set_: GutterSet, p_steer: float, p_handbrake: bool) -> bool:
	var fwd := Vector2(sin(model.heading), -cos(model.heading))
	var right := Vector2(-fwd.y, fwd.x)
	if _used >= 0 and not set_.near_gutter(_used, model.pos, float(_enter.forget_m)):
		_used = -1
	var speed := model.speed()
	if speed * 3.6 < float(_enter.min_kmh):
		return false
	var wheel := float(_enter.wheel_half_m)
	var window := float(_enter.wheel_window_m)
	var s := 1.0
	var id := set_.under(model.pos + right * wheel, window)
	if id < 0:
		s = -1.0
		id = set_.under(model.pos - right * wheel, window)
	if id < 0:
		_missed = -1
		return false
	var k := set_.seg
	var pts: PackedVector2Array = set_.gutters[id].pts
	var tangent := (pts[k + 1] - pts[k]).normalized()
	var dir := 1 if tangent.dot(model.vel) >= 0.0 else -1
	tangent *= float(dir)
	# only the side the channel is made for: the gutter on the right of a car is away from its road on the right
	if (set_.gutters[id].out[k] as Vector2).dot(right) * s <= 0.0 or p_handbrake or p_steer * s < -float(_enter.away_steer):
		return false
	var limit := cos(deg_to_rad(float(_enter.max_angle_deg)))
	if tangent.dot(model.vel / speed) < limit or tangent.dot(fwd) < limit:
		if _missed != id:
			_missed = id
			model.vel *= 1.0 - float(_cfg.miss_loss)
			event = "miss"
		return false
	var line: PackedVector2Array = set_.gutters[id].out
	var wheels := float(_enter.wheel_half_m)
	var from := (pts[k if dir > 0 else k + 1] as Vector2) - line[k if dir > 0 else k + 1] * wheels
	var to := (pts[k + 1 if dir > 0 else k] as Vector2) - line[k + 1 if dir > 0 else k] * wheels
	var t := clampf((model.pos - from).dot(to - from) / maxf((to - from).length_squared(), 0.0001), 0.0, 1.0)
	if t > 0.95 and (k + dir < 0 or k + dir > pts.size() - 2):
		return false   # at its very end: nothing left to ride
	active = id
	side = s
	_seg = k
	_dir = dir
	_along = from.distance_to(to) * t
	_off = model.pos - from.lerp(to, t)
	_time = 0.0
	_entry = speed if _used != id else 0.0
	event = "enter" if _entry > 0.0 else "ride"
	_used = id
	return true


## Where the middle of the car is when its inside wheels sit at point k of the channel.
func _line(set_: GutterSet, k: int) -> Vector2:
	var g: Dictionary = set_.gutters[active]
	return (g.pts[k] as Vector2) - (g.out[k] as Vector2) * float(_enter.wheel_half_m)


## One tick in the gutter. False when the car is out of it again, and drives as ever this tick.
## `hold` = what steering alone holds sideways on this road (m/s2), without the gutter's extra.
func ride(model: CarModel, set_: GutterSet, p_steer: float, p_handbrake: bool, throttle: float, brake: float, boosting: bool, hold: float, dt: float) -> bool:
	if p_handbrake or p_steer * side < -float(_enter.away_steer):
		_leave()
		return false
	var g: Dictionary = set_.gutters[active]
	var grip := hold * float(_cfg.grip_mult)
	var v := model.speed()
	_time += dt
	var next := v
	if _entry > 0.0:
		next = maxf(next, _entry * (1.0 + float(_cfg.speed_gain) * minf(_time / float(_cfg.speed_gain_s), 1.0)))
	# in a bend the tyres set the limit, not the engine: the throttle only pulls a slow car up to what the road holds
	var pulled := v + model.pull_at(v) * throttle * dt
	next = maxf(next, minf(pulled, sqrt(hold / maxf(float(g.tight), 0.001))))
	if boosting:
		next = maxf(next, v + model.boost_thrust * dt)
	next = maxf(minf(next, model.top_speed * float(_cfg.top_speed_cap)) - brake * dt, 0.0)
	if brake > 0.0:
		_entry = 0.0

	var move := next * dt
	var from := _line(set_, _seg if _dir > 0 else _seg + 1)
	var to := _line(set_, _seg + 1 if _dir > 0 else _seg)
	while _along + move > from.distance_to(to):
		var after := _seg + _dir
		if after < 0 or after > g.pts.size() - 2:
			model.vel = (to - from).normalized() * next
			model.pos = to + _off + model.vel.normalized() * maxf(move - (from.distance_to(to) - _along), 0.0)
			_leave()
			return true   # the end: it keeps its speed, and drives on from here
		move -= from.distance_to(to) - _along
		_along = 0.0
		_seg = after
		from = to
		to = _line(set_, _seg + 1 if _dir > 0 else _seg)
	_along += move
	var way := (to - from).normalized()
	_off *= exp(-float(_enter.settle_per_s) * dt)
	model.pos = from + way * _along + _off
	var thrown := next * next * float(g.k[_seg]) > grip * 1.001
	if thrown:   # too fast for even this grip: out to the far side of the bend
		way = way.rotated(-side * deg_to_rad(float(_enter.throw_deg)))
	model.vel = way * next
	model.heading = atan2(way.x, -way.y)
	model.beta = 0.0
	model.drifting = false
	model.steer = move_toward(model.steer, p_steer, (model.steer_rate if model.steer_rate > 0.0 else model.steer_rise) * dt)
	model.gearbox.follow(next / maxf(model.top_speed, 0.1))
	if thrown:
		_leave()
		event = "thrown"
	return true


func _leave() -> void:
	active = -1
	event = "leave"
