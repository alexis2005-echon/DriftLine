class_name RoadTraffic
extends Node
## Big Rework page 4: the one traffic system, for sprints and pursuits. TrafficFlow says how the vehicles drive; this gives
## them bodies and makes them solid for everyone. Numbers: data/traffic.json. Rivals see them through AiField.

signal vehicle_knocked(index: int, is_forklift: bool, vel: Vector2, side: float, origin: Vector2, base_heading: float)
signal cargo_spilled(pos: Vector2)

static var _file := {}   # read once: a race never goes to the disk
var flow := TrafficFlow.new()
var cars: Array[CarController] = []
var skid: SkidMarks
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
var last_hit_index := -1
const HEAVY_KINDS := ["truck", "bus", "container_truck", "semi_truck", "traf_truckA", "traf_truckB", "traf_bus", "traf_container_truck"]
const MAX_CARGO := 12
const CARGO_LIFE_S := 14.0
const CARGO_RADIUS := 0.85
const CARGO_SPILL_COUNT := 6
var _cargo_mm: MultiMeshInstance3D
var _cargo_pool: Array[Dictionary] = []
var _cargo_next := 0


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
	_front = float(s.clear_m) - _every * flow.rng.randf_range(0.25, 0.85)
	for e: float in s.get("only_edges", {}).get(track.map_id, []):
		_allowed.append(MapSet.edge_line(track.map_id, int(e)))
	var pool: Array = s.maps.get(track.map_id, [])
	if pool.is_empty():
		return
	var count := int(s.get("count", 6))
	for i in count:
		var kind := str(pool[flow.rng.randi_range(0, pool.size() - 1)])
		await _add(track.main, kind, car_ids[i % car_ids.size()], flow.rng.randi())
		_send(i)
	show_cars(true)


## The vehicles of a pursuit: each on its own walk over the streets, so they turn at junctions.
func setup_streets(track: Track, track_spec: String, seed_value: int, count: int, car_ids: Array[int]) -> void:
	_begin(track, seed_value)
	var data := TrackGen.track_data(track_spec)
	if data.is_empty() or not data.has("network"):
		return
	var p: Dictionary = _cfg.pursuit
	var pool: Array = p.fleet.get(track.map_id, p.fleet["default"])
	if pool.is_empty():
		return
	for i in count:
		if LoadPacer.due():
			await LoadPacer.frame()
		var walk_seed := flow.rng.randi()
		var pts := PackedVector2Array()
		for q: Array in TrackGen.suspect_walk(track.map_def, walk_seed, float(p.walk_m)):
			pts.append(Vector2(q[0], q[1]))
		var route := PathSamples.new()
		route.from_points(pts, false)
		var kind := str(pool[flow.rng.randi_range(0, pool.size() - 1)])
		await _add(route, kind, car_ids[i % car_ids.size()], flow.rng.randi())
		_start.append(route.length * flow.rng.randf_range(0.08, 0.88))
		flow.place(flow.cars[i], _start[i], 1.0)
	show_cars(true)


func _begin(track: Track, seed_value: int) -> void:
	_track = track
	_cfg = config()
	flow.setup(_cfg, seed_value, track.road_width)
	if seed_value <= 0:
		flow.rng.randomize()
	_audio_players.clear()
	for i in 2:
		var p := AudioStreamPlayer3D.new()
		p.bus = "SFX"
		p.unit_size = 7.0
		p.max_distance = 55.0
		p.volume_db = float(Config.feedback.audio.drive.get("traffic_db", -16.0))
		add_child(p)
		_audio_players.append(p)
	_init_cargo_pool()


func _init_cargo_pool() -> void:
	_cargo_pool.clear()
	_cargo_next = 0
	for i in MAX_CARGO:
		_cargo_pool.append({
			"active": false, "pos": Vector2.ZERO, "vel": Vector2.ZERO,
			"y": 0.0, "vy": 0.0, "yaw": 0.0, "spin": 0.0, "age": 0.0,
		})
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.instance_count = MAX_CARGO
	var log_mesh := CylinderMesh.new()
	log_mesh.top_radius = 0.25
	log_mesh.bottom_radius = 0.27
	log_mesh.height = 2.6
	log_mesh.radial_segments = 8
	log_mesh.rings = 1
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#7a4d28")
	mat.roughness = 0.88
	log_mesh.material = mat
	mm.mesh = log_mesh
	for i in MAX_CARGO:
		mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ZERO), Vector3(0, -100, 0)))
	_cargo_mm = MultiMeshInstance3D.new()
	_cargo_mm.name = "SpilledCargo"
	_cargo_mm.multimesh = mm
	add_child(_cargo_mm)


static func is_rear_quarter_hit(along: float, side: float, half_l: float, half_w: float, impact_speed: float) -> bool:
	return along < -half_l * 0.2 and absf(side) > half_w * 0.3 and impact_speed >= 6.0


func _spawn_cargo(origin: Vector2, truck_fwd: Vector2, truck_right: Vector2, side_sign: float) -> void:
	if _cargo_pool.is_empty():
		return
	var base_yaw := atan2(truck_fwd.x, -truck_fwd.y)
	for k in CARGO_SPILL_COUNT:
		var slot := _cargo_next % MAX_CARGO
		_cargo_next += 1
		var p: Dictionary = _cargo_pool[slot]
		var fan := (float(k) - (CARGO_SPILL_COUNT - 1) * 0.5) * 0.55
		var off := -truck_fwd * (2.2 + k * 0.65) + truck_right * (side_sign * (0.6 + (k % 3) * 0.7))
		p.active = true
		p.pos = origin + off
		p.vel = -truck_fwd * (4.0 + (k % 3) * 1.4) + truck_right * (side_sign * (1.8 + fan))
		p.y = 1.1 + float(k % 2) * 0.35
		p.vy = 2.8 + float(k % 3) * 0.8
		p.yaw = base_yaw + PI * 0.5 + fan * 0.45
		p.spin = (1.8 if k % 2 == 0 else -1.8) * (0.8 + float(k % 3) * 0.3)
		p.age = 0.0
	AudioManager.sfx("wood_crack")
	cargo_spilled.emit(origin)


func active_cargo_count() -> int:
	var n := 0
	for p: Dictionary in _cargo_pool:
		if bool(p.active):
			n += 1
	return n


func cargo_avoid_points() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for p: Dictionary in _cargo_pool:
		if bool(p.active):
			out.append({"pos": p.pos as Vector2, "radius": CARGO_RADIUS, "clear_lat": 0.0})
	return out


func touch_cargo(sim: VehicleSim) -> bool:
	if sim.air.airborne:
		return false
	var hit_any := false
	for p: Dictionary in _cargo_pool:
		if not bool(p.active):
			continue
		var d := sim.model.pos - (p.pos as Vector2)
		var min_d := CARGO_RADIUS + 1.05
		var dist2 := d.length_squared()
		if dist2 < min_d * min_d:
			var dist := sqrt(maxf(dist2, 0.0001))
			var n := d / dist
			sim.hit_solid(n, min_d - dist + 0.04, "cargo")
			hit_any = true
	return hit_any


func _tick_cargo(dt: float) -> void:
	if _cargo_mm == null:
		return
	var mm := _cargo_mm.multimesh
	var gy_base := 0.0
	for i in _cargo_pool.size():
		var p: Dictionary = _cargo_pool[i]
		if not bool(p.active):
			mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ZERO), Vector3(0, -100, 0)))
			continue
		p.age = float(p.age) + dt
		if float(p.age) >= CARGO_LIFE_S:
			p.active = false
			mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ZERO), Vector3(0, -100, 0)))
			continue
		var pos := p.pos as Vector2
		var vel := p.vel as Vector2
		pos += vel * dt
		vel = vel.move_toward(Vector2.ZERO, 10.5 * dt)
		var y := float(p.y)
		var vy := float(p.vy) - 18.0 * dt
		y += vy * dt
		if y <= 0.27:
			y = 0.27
			vy = -vy * 0.28 if absf(vy) > 1.2 else 0.0
		p.pos = pos
		p.vel = vel
		p.y = y
		p.vy = vy
		p.yaw = float(p.yaw) + float(p.spin) * dt * clampf(vel.length() / 4.0, 0.0, 1.0)
		if _track != null:
			gy_base = _track.height_at(pos)
		var b := Basis(Vector3.UP, -float(p.yaw)) * Basis(Vector3.RIGHT, PI * 0.5)
		mm.set_instance_transform(i, Transform3D(b, Vector3(pos.x, gy_base + y, pos.y)))
		flow.add_other(pos, Vector2.ZERO, 0.9, 1.2)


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
	c.set_draw_distance(float(Config.physics.get("perf", {}).get("traffic_m", 330.0)))
	cars.append(c)
	flow.add(path, kind, c.length_m() * 0.5)


## Puts one back at the front of the queue, unless the road ends before.
func _send(i: int) -> void:
	_front += _every * flow.rng.randf_range(0.55, 1.55)
	var c := flow.cars[i]
	for k in 200:   # a map may keep its traffic to some of its roads: go on to the next of those
		if _on_allowed(_front) or _front >= _track.main.length - 40.0:
			break
		_front += 30.0
	if _front < _track.main.length - 40.0:
		var dir := 1.0 if flow.rng.randf() < 0.5 else -1.0
		flow.place(c, _front, dir)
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
	_tick_cargo(dt)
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
	var cr: Dictionary = _cfg.get("crash", {})
	var rock_s := maxf(float(cr.get("solid_rock_s", 0.8)), 0.01)
	var rock_rad := deg_to_rad(float(cr.get("solid_rock_deg", 7.0)))
	for i in cars.size():
		var c := flow.cars[i]
		if not c.live:
			cars[i].visible = false
			cars[i].set_hazard_smoke(false)
			continue
		var loose := c.state == TrafficFlow.LOOSE
		var heading := c.heading if loose else atan2(c.fwd.x, -c.fwd.y) + clampf(c.push * 0.05, -0.35, 0.35)
		var vel := c.vel if loose else c.fwd * c.speed
		cars[i].sim.braking = c.brake
		cars[i].show_pose(c.pos, heading, vel, 0.0, RaceRecording.BRAKE if c.brake else 0, 1.0, cut)
		if loose:
			cars[i].position.y += c.hop_y
			cars[i].show_blinker(2 if c.hazard else 0)
			cars[i].set_hazard_smoke(c.hazard)
		else:
			cars[i].set_hazard_smoke(false)
			cars[i].show_blinker(c.signal_side)
		if c.rock_t > 0.0 and not UiTheme.reduced_motion:
			var amt := sin(c.rock_t * 22.0) * (c.rock_t / rock_s) * rock_rad
			cars[i].rotation.z += amt
			cars[i].rotation.x += amt * 0.35
		if c.tipped:
			var pose := SetHazards.tip_pose(c.tip_t, c.tip_vel, c.tip_side)
			var pp := SetHazards.clamp_to_road(_track, c.tip_origin + (pose.offset as Vector2))
			c.pos = pp
			var gy := _track.height_at(pp)
			cars[i].position.x = pp.x
			cars[i].position.y = gy + float(pose.y)
			cars[i].position.z = pp.y
			cars[i].rotation = Vector3(0.0, -(c.tip_heading + float(pose.yaw)), float(pose.roll))
			_set_load_visible(cars[i], false)
			if bool(pose.grinding) and c.tip_t >= c.tip_spark_cd:
				c.tip_spark_cd = c.tip_t + 0.08
				cars[i].spark_burst(Color.html(str(Config.feedback.get("sparks", {}).get("wall", "#FFF4C2"))))
				if skid != null:
					skid.scrape(pp, gy, c.tip_vel)
		else:
			_set_load_visible(cars[i], not c.spilled)


static func _set_load_visible(car: Node3D, on: bool) -> void:
	for ch in car.get_children():
		if ch.has_meta("load"):
			var lm := ch.get_meta("load") as Node3D
			if is_instance_valid(lm):
				lm.visible = on


## Whether a car runs into one of them. Separates full overlap so fast oncoming cars never pass through.
func touch(sim: VehicleSim) -> bool:
	var cr: Dictionary = _cfg.get("crash", {})
	for i in flow.cars.size():
		var c := flow.cars[i]
		if not c.live:
			continue
		var d := sim.model.pos - c.pos
		var along := d.dot(c.fwd)
		var side := d.dot(c.right)
		var over_long := c.half_l + 2.1 - absf(along)
		var over_side := c.half_w + 0.9 - absf(side)
		if sim.air.airborne or over_long <= 0.0 or over_side <= 0.0:
			continue
		if sim.ghost_t > 0.0:
			sim.ghost_overlap = true
			continue
		var depth := minf(over_long, over_side)
		var out := c.right * (1.0 if side >= 0.0 else -1.0)
		if over_long < over_side:   # nose or tail first
			out = c.fwd * (1.0 if along >= 0.0 else -1.0)
		if c.light:   # forklift tips over instead of standing like a wall
			if c.tipped:
				continue
			last_hit_index = i
			var h_vel := sim.model.vel
			var fwd := h_vel.normalized() if h_vel.length() > 0.5 else Vector2(sin(sim.model.heading), -cos(sim.model.heading))
			var p_right := Vector2(-fwd.y, fwd.x)
			var side_away := 1.0 if (c.pos - sim.model.pos).dot(p_right) >= 0.0 else -1.0
			c.tipped = true
			c.speed = 0.0
			c.vel = Vector2.ZERO
			c.tip_t = 0.0
			c.tip_origin = c.pos
			c.tip_heading = atan2(c.fwd.x, -c.fwd.y)
			c.tip_vel = h_vel
			c.tip_side = side_away
			c.tip_spark_cd = 0.0
			SetHazards.tip(sim)
			if i < cars.size():
				_set_load_visible(cars[i], false)
				cars[i].spark_burst(Color.html(str(Config.feedback.get("sparks", {}).get("wall", "#FFF4C2"))))
			if _track != null:
				var smfx := _track.get_node_or_null("SmackFx") as SmackFx
				if smfx != null:
					smfx.burst_pallet(Vector3(c.pos.x, _track.height_at(c.pos) + 0.3, c.pos.y), h_vel)
			vehicle_knocked.emit(i, true, h_vel, side_away, c.tip_origin, c.tip_heading)
			return true
		if c.solid:
			sim.model.pos += out * (depth + 0.02)
			var c_vel := c.fwd * c.speed
			var closing := -(sim.model.vel - c_vel).dot(out)
			var p_fwd_s := Vector2(sin(sim.model.heading), -cos(sim.model.heading))
			var is_side_solid := over_side < over_long and absf(out.dot(p_fwd_s)) < 0.65 and sim.model.vel.dot(c.fwd) >= 0.0
			if is_side_solid:
				# Sideswiping a heavy truck/bus: scrape along its side without dead-stopping.
				if closing > 0.0:
					sim.model.vel += out * (1.0 + float(cr.get("solid_bounce", 0.12)) * 0.5) * closing
				sim.model.vel *= 0.985
				var p_right_s := Vector2(-p_fwd_s.y, p_fwd_s.x)
				sim.sideswipe_t = maxf(sim.sideswipe_t, 0.22)
				sim.sideswipe_side = -1.0 if out.dot(p_right_s) > 0.0 else 1.0
				sim.sideswipe_intensity = clampf(sim.model.speed() / 25.0, 0.3, 1.0)
			else:
				if closing > 0.0:
					sim.model.vel += out * (1.0 + float(cr.get("solid_bounce", 0.12))) * closing
				var slide_sign := 1.0 if side > 0.02 else (-1.0 if side < -0.02 else (-1.0 if sim.track != null and sim.main_side() > 0.0 else 1.0))
				sim.add_shove(c.right * slide_sign * float(cr.get("solid_slide_mps", 6.0)), float(cr.get("solid_slide_s", 0.6)))
			# Semi-truck rear quarter panel hit spills cargo onto the road!
			if c.spillable and not c.spilled and is_rear_quarter_hit(along, side, c.half_l, c.half_w, maxf(closing, sim.model.speed())):
				c.spilled = true
				if i < cars.size():
					_set_load_visible(cars[i], false)
				_spawn_cargo(c.pos - c.fwd * c.half_l * 0.55, c.fwd, c.right, 1.0 if side >= 0.0 else -1.0)
			if sim.traffic_cd > 0.0:
				continue
			last_hit_index = i
			sim.traffic_cd = 0.35 if is_side_solid else 0.8
			c.stun = float(cr.get("solid_brake_s", 1.5))
			c.rock_t = float(cr.get("solid_rock_s", 0.8))
			c.rock_dir = -out
			sim.last_closing = maxf(closing, 0.0)
			sim.last_impact_kind = "sideswipe" if is_side_solid else "traffic_heavy"
			sim.last_hit_dir = -out
			if not is_side_solid and VehicleSim.is_major_crash(sim.last_closing, out, p_fwd_s, "traffic_heavy", sim.major_crash_cd, sim.ghost_t, sim.immobilize_t):
				sim.major_crash_pending = true
				sim.major_crash_pos = (sim.model.pos + c.pos) * 0.5
			sim.hurt("scrape" if is_side_solid else "traffic", sim.last_closing)
			sim.car_bumps += 1
			sim.wall_event = "bump"
			sim.scorer.on_wall_hit()
			if i < cars.size():
				cars[i].spark_burst(Color.html(str(Config.feedback.get("sparks", {}).get("bump", "#FFFFFF"))))
				cars[i].contact_flash()
				cars[i].wobble_hit(-out, sim.last_closing)
				cars[i].take_dent(out, sim.last_closing * 0.6)
			return true
		# Loose-able traffic car (both on first hit AND on repeated hits while LOOSE):
		# Always preserve full mass-based momentum exchange so traffic never feels weightless.
		var was_loose := c.state == TrafficFlow.LOOSE
		var c_vel := c.vel if was_loose else c.fwd * c.speed
		var closing := maxf(-(sim.model.vel - c_vel).dot(out), 0.0)
		var total_m := maxf(sim.mass + c.mass, 0.01)
		var m_ratio := c.mass / total_m   # share of impulse taken by the player/attacker
		c.pos -= out * (depth + 0.02)
		flow.clamp_loose(c)
		_separate_player_if_overlapping(sim, c, out)
		var spd := sim.model.speed()
		var p_fwd := sim.model.vel.normalized() if spd > 0.5 else Vector2(sin(sim.model.heading), -cos(sim.model.heading))
		var p_right := Vector2(-p_fwd.y, p_fwd.x)
		var angle_cos := absf(out.dot(p_fwd))   # 1.0 = head-on/rear-end, 0.0 = pure side contact
		var is_sideswipe := over_side < over_long and angle_cos < 0.65 and sim.model.vel.dot(c.fwd) >= 0.0
		var e := float(cr.get("restitution", 0.10))
		var exchange := (1.0 + e) * closing
		if is_sideswipe:
			# Sideswipe: push and scrape both cars laterally without stopping the player or launching traffic.
			var p_lat_push := minf(exchange * m_ratio, 3.0)
			var c_lat_push := minf(exchange * (1.0 - m_ratio), 4.5)
			sim.model.vel += out * p_lat_push
			sim.model.vel *= 0.988
			sim.sideswipe_t = maxf(sim.sideswipe_t, 0.22)
			sim.sideswipe_side = -1.0 if out.dot(p_right) > 0.0 else 1.0
			sim.sideswipe_intensity = clampf((closing + spd * 0.2) / 22.0, 0.25, 1.0)
			if was_loose:
				c.vel += (-out) * c_lat_push
				c.speed = c.vel.length()
				c.rest_t = 0.0
			else:
				var push_dir := (-out).dot(c.right)
				c.push = clampf(c.push + signf(push_dir) * clampf(c_lat_push * 1.2, 1.5, 5.0), -6.0, 6.0)
		else:
			# Solid, weighty impact scaled by speed, impact angle, and vehicle weight.
			var max_loss := lerpf(0.20, float(cr.get("max_loss", 0.35)) * 1.45, angle_cos)
			var player_loss := minf(exchange * m_ratio, max_loss * spd)
			var c_take := exchange - player_loss
			sim.model.vel += out * player_loss
			var throw_sign := 1.0 if (c.pos - sim.model.pos).dot(p_right) >= 0.0 else -1.0
			var side_scale := 0.45 if was_loose else 1.0
			var side_throw := p_right * throw_sign * (float(cr.get("side_base_mps", 3.5)) + float(cr.get("side_per_closing", 0.09)) * closing) * side_scale / maxf(c.mass, 0.5)
			var new_c_vel := c_vel + (-out) * c_take + side_throw
			if was_loose:
				c.vel = new_c_vel
				c.speed = new_c_vel.length()
				c.spin_base_h = c.heading
				c.spin_init_spd = maxf(c.speed, 1.0)
				c.rest_t = 0.0
				c.hazard = false
			else:
				flow.knock_loose(c, new_c_vel, closing, throw_sign)
				vehicle_knocked.emit(i, false, c.vel, throw_sign, c.pos, c.spin_base_h)
		if c.hit_cd > 0.0 or (sim.traffic_cd > 0.0 and not was_loose):
			continue
		last_hit_index = i
		c.hit_cd = 0.28
		sim.traffic_cd = 0.25 if is_sideswipe else 0.45
		sim.last_closing = closing
		sim.last_impact_kind = "sideswipe" if is_sideswipe else "traffic"
		sim.last_hit_dir = -out
		if not is_sideswipe and VehicleSim.is_major_crash(closing, out, p_fwd, "traffic", sim.major_crash_cd, sim.ghost_t, sim.immobilize_t):
			sim.major_crash_pending = true
			sim.major_crash_pos = (sim.model.pos + c.pos) * 0.5
		sim.hurt("scrape" if is_sideswipe else "traffic", closing)
		sim.car_bumps += 1
		sim.wall_event = "bump"
		sim.scorer.on_wall_hit()
		if i < cars.size():
			cars[i].spark_burst(Color.html(str(Config.feedback.get("sparks", {}).get("bump", "#FFFFFF"))))
			cars[i].contact_flash()
			cars[i].wobble_hit(-out, closing)
			cars[i].take_dent(out, closing * 0.8)
		return true
	return false


func _separate_player_if_overlapping(sim: VehicleSim, c: TrafficFlow.Car, out: Vector2) -> void:
	var d := sim.model.pos - c.pos
	var over_long := c.half_l + 2.1 - absf(d.dot(c.fwd))
	var over_side := c.half_w + 0.9 - absf(d.dot(c.right))
	if over_long > 0.0 and over_side > 0.0:
		sim.model.pos += out * (minf(over_long, over_side) + 0.02)
