class_name TrafficFlow
extends RefCounted
## Big Rework page 4: how traffic drives. Each vehicle runs on rails along its own path (the race road, or a walk over the
## streets), `lat` metres right of the way it travels. It keeps its lane, follows what is ahead, stops for a blocked road,
## overtakes, brake-checks a tailgater and pulls over for a siren. Numbers: data/traffic.json.

enum { DRIVE, SIGNAL_OUT, PASS, SIGNAL_BACK, CHECK, PULL }


class Car:
	var path: PathSamples
	var kind := "sedan"
	var s := 0.0
	var dir := 1.0          # +1 along the path, -1 against it
	var lat := 0.0          # right of the way it drives
	var speed := 0.0
	var cruise := 12.5
	var half_w := 0.9
	var half_l := 2.3
	var live := false
	var state := DRIVE
	var t := 0.0            # seconds left (signal, pass) or spent (brake check)
	var roll := 0.0         # seconds stuck behind a slower one
	var follow := 0.0       # seconds the player has been close behind
	var asked := false      # this siren has been answered
	var passing: Car = null
	var push := 0.0         # sideways shove of a contact
	var stun := 0.0         # standing after being hit
	var tipped := false     # knocked over: it stays where it fell
	var pos := Vector2.ZERO
	var fwd := Vector2(0, -1)
	var right := Vector2(1, 0)
	var brake := false
	var signal_side := 0    # -1 left, +1 right, 0 off


var cfg: Dictionary = {}
var cars: Array[Car] = []
var road_half := 7.0
var player_pos := Vector2(INF, INF)
var player_vel := Vector2.ZERO
var rng := RandomNumberGenerator.new()

var _ob_pos := PackedVector2Array()    # everything else on the road: racers, police, roadblocks
var _ob_vel := PackedVector2Array()
var _ob_size := PackedVector2Array()   # half width, half length
var _ob_n := 0
var _sirens := PackedVector2Array()
var _siren_n := 0


func setup(p_cfg: Dictionary, seed_value: int, road_width: float, others: int = 16) -> void:
	cfg = p_cfg
	rng.seed = seed_value
	road_half = road_width * 0.5
	_ob_pos.resize(others)
	_ob_vel.resize(others)
	_ob_size.resize(others)
	_sirens.resize(8)


func add(path: PathSamples, kind: String, half_l: float) -> Car:
	var c := Car.new()
	var k: Dictionary = cfg.kinds.get(kind, {})
	c.path = path
	c.kind = kind
	c.half_l = half_l
	c.half_w = float(k.get("half_w", 0.9))
	c.cruise = float(k.get("speed_mps", 12.5))
	cars.append(c)
	return c


## Puts one on its path, in its lane and at its speed.
func place(c: Car, s: float, dir: float) -> void:
	c.s = s
	c.dir = dir
	c.lat = float(cfg.lane_m)
	c.speed = c.cruise
	c.live = true
	c.state = DRIVE
	c.t = 0.0
	c.roll = 0.0
	c.follow = 0.0
	c.asked = false
	c.passing = null
	c.push = 0.0
	c.stun = 0.0
	c.tipped = false
	c.brake = false
	c.signal_side = 0
	_pose(c)


func clear_others() -> void:
	_ob_n = 0
	_siren_n = 0


func add_other(pos: Vector2, vel: Vector2, half_w: float, half_l: float) -> void:
	if _ob_n >= _ob_pos.size():
		return
	_ob_pos[_ob_n] = pos
	_ob_vel[_ob_n] = vel
	_ob_size[_ob_n] = Vector2(half_w, half_l)
	_ob_n += 1


func add_siren(pos: Vector2) -> void:
	if _siren_n >= _sirens.size():
		return
	_sirens[_siren_n] = pos
	_siren_n += 1


func step(dt: float) -> void:
	for c in cars:
		if c.live and not c.tipped:
			_step(c, dt)


func _step(c: Car, dt: float) -> void:
	var lane := float(cfg.lane_m)
	var want_lat := lane
	var target := c.cruise
	c.brake = false
	_siren(c)
	match c.state:
		DRIVE:
			c.signal_side = 0
			_consider_overtake(c, dt)
			_consider_brake_check(c, dt)
		SIGNAL_OUT:
			c.signal_side = -1
			c.t -= dt
			if c.t <= 0.0:
				if lane_clear(c, float(cfg.overtake.clear_m)):
					c.state = PASS
					c.t = float(cfg.overtake.max_s)
				else:
					_drive(c)
		PASS:
			c.signal_side = -1
			want_lat = -lane
			target = float(cfg.overtake.pass_mps)
			c.t -= dt
			var past := c.passing == null or not c.passing.live \
					or (c.passing.pos - c.pos).dot(c.fwd) < -(c.half_l + c.passing.half_l + 4.0)
			if past or c.t <= 0.0 or _oncoming(c, 35.0):
				c.state = SIGNAL_BACK
		SIGNAL_BACK:
			c.signal_side = 1
			if absf(c.lat - lane) < 0.2:
				_drive(c)
		CHECK:   # two flashes of the brake lights, then it brakes
			var flash := float(cfg.brake_check.flash_s)
			c.t += dt
			if c.t < flash * 4.0:
				c.brake = int(c.t / flash) % 2 == 0
			else:
				c.brake = true
				target = 0.0
				if c.t >= flash * 4.0 + float(cfg.brake_check.brake_s):
					_drive(c)
		PULL:
			c.signal_side = 1
			want_lat = road_half - c.half_w - float(cfg.pull_over.kerb_m)
			target = float(cfg.pull_over.speed_mps)

	target = minf(target, _ahead_limit(c))
	c.stun = maxf(c.stun - dt, 0.0)
	if c.stun > 0.0:
		target = 0.0
	if target < c.speed - 0.3:
		c.brake = c.brake or c.state != CHECK
	var rate := float(cfg.decel_mps2) if target < c.speed else float(cfg.accel_mps2)
	c.speed = move_toward(c.speed, target, rate * dt)
	c.s += c.dir * c.speed * dt
	c.lat = move_toward(c.lat, want_lat, float(cfg.lat_mps) * dt * clampf(c.speed / 4.0, 0.0, 1.0)) + c.push * dt
	c.push = move_toward(c.push, 0.0, 10.0 * dt)
	_pose(c)


func _drive(c: Car) -> void:
	c.state = DRIVE
	c.t = 0.0
	c.roll = 0.0
	c.passing = null


func _pose(c: Car) -> void:
	var h := c.path.heading_at_s(c.s)
	var along := Vector2(sin(h), -cos(h))
	c.fwd = along * c.dir
	c.right = Vector2(-c.fwd.y, c.fwd.x)
	c.pos = c.path.pos_at_s(c.s) + c.right * c.lat


## Free metres from c's nose to a thing of this size at p; INF when it is not in the way.
func _gap(c: Car, p: Vector2, half_w: float, half_l: float) -> float:
	var d := p - c.pos
	var along := d.dot(c.fwd)
	if along <= 0.0 or absf(d.dot(c.right)) > c.half_w + half_w:
		return INF
	return along - c.half_l - half_l


## The fastest it may drive for what is ahead: it closes up, matches, and stops behind what stands.
func _ahead_limit(c: Car) -> float:
	var limit := INF
	var stop := float(cfg.stop_gap_m)
	var follow := float(cfg.follow_m)
	for o in cars:
		if o == c or not o.live or o == c.passing:
			continue
		var g := _gap(c, o.pos, o.half_w, o.half_l)
		if g < 40.0:
			limit = minf(limit, maxf(o.speed * maxf(o.fwd.dot(c.fwd), 0.0) + (g - follow) * 0.8, 0.0) if g > stop else 0.0)
	for i in _ob_n:
		var g := _gap(c, _ob_pos[i], _ob_size[i].x, _ob_size[i].y)
		if g < 40.0:
			limit = minf(limit, maxf(_ob_vel[i].dot(c.fwd) + (g - stop) * 0.8, 0.0))
	return limit


## Nothing for `dist` metres in the other lane (nor anything standing there).
func lane_clear(c: Car, dist: float) -> bool:
	var across := -2.0 * float(cfg.lane_m)
	var probe := c.pos + c.right * across
	for o in cars:
		if o == c or not o.live:
			continue
		var d := o.pos - probe
		var along := d.dot(c.fwd)
		if along > -8.0 and along < dist and absf(d.dot(c.right)) < 2.5:
			return false
	for i in _ob_n:
		var d := _ob_pos[i] - probe
		var along := d.dot(c.fwd)
		if along > -12.0 and along < dist and absf(d.dot(c.right)) < 2.5 + _ob_size[i].x:
			return false
	return true


func _oncoming(c: Car, dist: float) -> bool:
	for o in cars:
		if o != c and o.live and o.fwd.dot(c.fwd) < 0.0:
			var d := o.pos - c.pos
			var along := d.dot(c.fwd)
			if along > 0.0 and along < dist and absf(d.dot(c.right)) < 3.0:
				return true
	return false


## The slower vehicle it is stuck behind, or null.
func _slower_ahead(c: Car) -> Car:
	for o in cars:
		if o != c and o.live and o.fwd.dot(c.fwd) > 0.5 and o.cruise < c.cruise - 0.4:
			if _gap(c, o.pos, o.half_w, o.half_l) < float(cfg.follow_m) * 2.0:
				return o
	return null


func _consider_overtake(c: Car, dt: float) -> void:
	var slow := _slower_ahead(c)
	if slow == null:
		c.roll = 0.0
		return
	c.roll += dt
	if c.roll < float(cfg.overtake.every_s):
		return
	c.roll = 0.0
	if rng.randf() < float(cfg.overtake.chance) and lane_clear(c, float(cfg.overtake.clear_m)):
		c.passing = slow
		c.state = SIGNAL_OUT
		c.t = float(cfg.overtake.signal_s)


func _consider_brake_check(c: Car, dt: float) -> void:
	var d := player_pos - c.pos
	var along := d.dot(c.fwd)
	var behind := along < 0.0 and along > -(float(cfg.brake_check.near_m) + c.half_l + 2.1) and absf(d.dot(c.right)) < 2.0 \
			and player_vel.dot(c.fwd) > 0.0
	c.follow = c.follow + dt if behind else 0.0
	if c.follow < float(cfg.brake_check.after_s):
		return
	c.follow = 0.0
	if c.state == DRIVE and rng.randf() < float(cfg.brake_check.chance):
		c.state = CHECK
		c.t = 0.0


func _siren(c: Car) -> void:
	var near := float(cfg.pull_over.near_m)
	var d := INF
	for i in _siren_n:
		d = minf(d, c.pos.distance_to(_sirens[i]))
	if d > near + 10.0:
		c.asked = false
		if c.state == PULL:
			_drive(c)
	elif d < near and not c.asked:
		c.asked = true
		if rng.randf() < float(cfg.pull_over.chance):
			c.state = PULL
			c.passing = null
