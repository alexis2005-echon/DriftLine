class_name RoadTraffic
extends Node
## Big Rework page 4: the one traffic system, for sprints and pursuits. TrafficFlow says how the vehicles drive; this gives
## them bodies and makes them solid for everyone. Numbers: data/traffic.json. Rivals see them through AiField.

static var _file := {}   # read once: a race never goes to the disk
var flow := TrafficFlow.new()
var cars: Array[CarController] = []
var _track: Track
var _cfg: Dictionary = {}
var _road := false           # on the race road (a sprint); otherwise each walks the streets
var _start: Array[float] = []
var _front := 0.0
var _every := 120.0
var _allowed: Array[PackedVector2Array] = []
var _audio_players: Array[AudioStreamPlayer3D] = []
var _horn_cd := 0.0
var _passby_cd := 0.0
const HEAVY_KINDS := ["truck", "bus", "container_truck"]


static func config() -> Dictionary:
	if _file.is_empty():
		_file = JsonData.load_file("res://data/traffic.json")
	return _file


## The vehicles of a sprint: along the race road, half of them coming the other way.
func setup_road(track: Track, car_ids: Array[int], seed_value: int) -> void:
	_begin(track, seed_value)
	_road = true
	var s: Dictionary = _cfg.sprint
	_every = float(s.get("every_m_maps", {}).get(track.map_id, s.every_m))
	_front = float(s.clear_m) - _every * 0.5
	for e: float in s.get("only_edges", {}).get(track.map_id, []):
		_allowed.append(MapSet.edge_line(track.map_id, int(e)))
	var kinds: Array = s.maps.get(track.map_id, [])
	for i in kinds.size():
		await _add(track.main, str(kinds[i]), car_ids[i % car_ids.size()], i + seed_value)
		_send(i)
	show_cars(true)


## The vehicles of a pursuit: each on its own walk over the streets, so they turn at junctions.
func setup_streets(track: Track, track_spec: String, seed_value: int, count: int, car_ids: Array[int]) -> void:
	_begin(track, seed_value)
	var data := TrackGen.track_data(track_spec)
	if data.is_empty() or not data.has("network"):
		return
	var p: Dictionary = _cfg.pursuit
	var kinds: Array = p.fleet.get(track.map_id, p.fleet["default"])
	for i in count:
		if LoadPacer.due():
			await LoadPacer.frame()
		var pts := PackedVector2Array()
		for q: Array in TrackGen.suspect_walk(track.map_def, seed_value + i * 17, float(p.walk_m)):
			pts.append(Vector2(q[0], q[1]))
		var route := PathSamples.new()
		route.from_points(pts, false)
		await _add(route, str(kinds[i % kinds.size()]), car_ids[i % car_ids.size()], i)
		_start.append(route.length * (i + 1) / (count + 2.0))   # spread along the walk
		flow.place(flow.cars[i], _start[i], 1.0)
	show_cars(true)


func _begin(track: Track, seed_value: int) -> void:
	_track = track
	_cfg = config()
	flow.setup(_cfg, seed_value, track.road_width)
	_audio_players.clear()
	for i in 2:
		var p := AudioStreamPlayer3D.new()
		p.bus = "SFX"
		p.unit_size = 7.0
		p.max_distance = 55.0
		p.volume_db = float(Config.feedback.audio.drive.get("traffic_db", -16.0))
		add_child(p)
		_audio_players.append(p)


func _add(path: PathSamples, kind: String, car_id: int, tint: int) -> void:
	if LoadPacer.due():
		await LoadPacer.frame()
	var tints := [Color("#C9CED4"), Color("#D9B23C"), Color("#5F86B8"), Color("#C9473C"), Color("#6E8F6A"), Color("#E6E9ED")]
	var c := CarController.new()
	c.car_id = car_id
	c.vehicle = kind
	c.body_color = tints[(tint * 5 + 1) % tints.size()]
	add_child(c)
	c.setup(_track, c.car_id, false)
	c.tag_on_hud = true   # nobody has a name here
	cars.append(c)
	flow.add(path, kind, c.length_m() * 0.5)


## Puts one back at the front of the queue, unless the road ends before.
func _send(i: int) -> void:
	var s: Dictionary = _cfg.sprint
	_front += _every * flow.rng.randf_range(0.75, 1.25)
	var c := flow.cars[i]
	for k in 200:   # a map may keep its traffic to some of its roads: go on to the next of those
		if _on_allowed(_front) or _front >= _track.main.length - 40.0:
			break
		_front += 30.0
	if _front < _track.main.length - 40.0:
		flow.place(c, _front, 1.0 if i % 2 == 0 else -1.0)
	else:
		c.live = false


func _on_allowed(s: float) -> bool:
	if _allowed.is_empty():
		return true
	var p := _track.main.pos_at_s(s)
	for line in _allowed:
		for i in line.size() - 1:
			if p.distance_squared_to(Geometry2D.get_closest_point_to_segment(p, line[i], line[i + 1])) < 36.0:
				return true
	return false


## back_s / player_s: distance along the race road of the last car that matters and of the player (sprints only).
## Fill flow's other cars and sirens before the call.
func tick(dt: float, back_s: float, player_s: float) -> void:
	flow.step(dt)
	if _road:
		var s: Dictionary = _cfg.sprint
		_front += float(_cfg.kinds.sedan.speed_mps) * dt
		for i in flow.cars.size():
			var c := flow.cars[i]
			if not c.live:
				continue
			var ran_out := c.s > _track.main.length - 8.0 if c.dir > 0.0 else c.s < 8.0
			if ran_out:
				c.live = false
			elif c.s < back_s - float(s.gone_m):
				_front = maxf(_front, player_s + float(s.ahead_m) - _every)
				_send(i)
	else:
		for i in flow.cars.size():
			if flow.cars[i].s > flow.cars[i].path.length - 30.0:
				flow.place(flow.cars[i], _start[i], 1.0)   # end of the walk: go round again
	show_cars(false)
	_tick_audio(dt)


func _tick_audio(dt: float) -> void:
	_horn_cd = maxf(_horn_cd - dt, 0.0)
	_passby_cd = maxf(_passby_cd - dt, 0.0)
	if _audio_players.is_empty() or AudioManager.is_race_paused():
		for p in _audio_players:
			p.stop()
		return
	var ppos := flow.player_pos
	var pvel := flow.player_vel
	var nearest := []
	for i in flow.cars.size():
		var c := flow.cars[i]
		if not c.live:
			continue
		var dist2 := c.pos.distance_squared_to(ppos)
		if dist2 < 55.0 * 55.0:
			nearest.append([dist2, i])
			var d := sqrt(dist2)
			var rel_v := (pvel - c.fwd * c.speed).length()
			if d < 7.5 and rel_v > 14.0 and _passby_cd <= 0.0:
				_passby_cd = 1.6
				AudioManager.sfx("passby_vehicle")
				if _horn_cd <= 0.0 and d < 4.5 and pvel.dot(c.fwd) < -5.0:
					_horn_cd = 3.5
					AudioManager.sfx("horn_truck" if c.kind in HEAVY_KINDS else "horn_car")
	nearest.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	for slot in _audio_players.size():
		var p := _audio_players[slot]
		if slot >= nearest.size():
			p.stop()
			continue
		var idx: int = nearest[slot][1]
		var tc := flow.cars[idx]
		var sname := "traffic_truck_loop" if tc.kind in HEAVY_KINDS else "traffic_car_loop"
		var stream := AudioManager.load_sound(sname)
		if stream == null:
			p.stop()
			continue
		if p.stream != stream:
			p.stream = stream
		p.global_position = cars[idx].global_position
		p.pitch_scale = clampf(0.8 + tc.speed * 0.025, 0.75, 1.35)
		if not p.playing:
			p.play()


func stop_audio() -> void:
	for p in _audio_players:
		p.stop()


## A roadblock goes up at s: whatever nobody can see near it is taken off the road.
func clear_at(s: float, seen_from: float) -> void:
	for c in flow.cars:
		if c.live and absf(c.s - s) < float(_cfg.sprint.block_clear_m) + 40.0 and c.s - seen_from > 150.0:
			c.live = false


func show_cars(cut: bool) -> void:
	for i in cars.size():
		var c := flow.cars[i]
		if not c.live:
			cars[i].visible = false
			continue
		var heading := atan2(c.fwd.x, -c.fwd.y) + clampf(c.push * 0.05, -0.35, 0.35)
		cars[i].sim.braking = c.brake
		cars[i].show_pose(c.pos, heading, c.fwd * c.speed, 0.0, RaceRecording.BRAKE if c.brake else 0, 1.0, cut)
		cars[i].show_blinker(c.signal_side)
		if c.tipped:
			cars[i].rotation.z = 1.4
			cars[i].position.y += 0.7


## Whether a car runs into one of them. It is slowed and pushed off; true on the tick it happens.
func touch(sim: VehicleSim) -> bool:
	for c in flow.cars:
		if not c.live:
			continue
		var d := sim.model.pos - c.pos
		var along := d.dot(c.fwd)
		var side := d.dot(c.right)
		var over_long := c.half_l + 2.1 - absf(along)
		var over_side := c.half_w + 0.9 - absf(side)
		if sim.air.airborne or over_long <= 0.0 or over_side <= 0.0:
			continue
		var out := c.right * (1.0 if side >= 0.0 else -1.0)
		if over_long < over_side:   # nose or tail first
			out = c.fwd * (1.0 if along >= 0.0 else -1.0)
		if str(_cfg.kinds.get(c.kind, {}).get("weight", "")) == "light":   # it tips over instead of standing like a wall
			if c.tipped:
				continue
			c.tipped = true
			c.speed = 0.0
			SetHazards.tip(sim)
			return true
		sim.model.pos += out * minf(minf(over_long, over_side), 0.35)
		if sim.traffic_cd > 0.0:
			continue
		sim.traffic_cd = 0.8
		var closing := (sim.model.vel - c.fwd * c.speed).length()
		sim.hurt("traffic", closing)
		sim.model.vel = sim.model.vel * (1.0 - float(_cfg.slow)) + out * 2.5
		c.push = -signf(side) * 4.0 if over_long >= over_side else 0.0
		c.stun = 1.0
		sim.car_bumps += 1
		sim.wall_event = "bump"
		sim.scorer.on_wall_hit()
		if _horn_cd <= 0.0:
			_horn_cd = 3.0
			AudioManager.sfx("horn_truck" if c.kind in HEAVY_KINDS else "horn_car")
		return true
	return false
