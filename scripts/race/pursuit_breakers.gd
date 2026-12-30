class_name PursuitBreakers
extends Node3D
## Collapsible high-visibility roadside Pursuit Breakers (safety-yellow/black scaffolding gantries).
## Uses exactly 2 MultiMeshInstance3D draw calls across the entire map with a fixed, reused debris pool.

signal triggered(breaker_idx: int, caught_count: int)

const MAX_DEBRIS := 16
const BEAMS_PER_COLLAPSE := 6

var breakers: Array[Dictionary] = []
var _track: Track
var _frame_mm: MultiMeshInstance3D
var _debris_mm: MultiMeshInstance3D
var _debris_pool: Array[Dictionary] = []
var _debris_next := 0


func setup(track: Track, on_bridge: Callable = Callable()) -> void:
	_track = track
	breakers = PursuitBreakerRules.place_spots(track.main, track.road_width, on_bridge)
	_build_meshes()
	reset()


func _build_meshes() -> void:
	if breakers.is_empty():
		return
	# 1. Intact scaffolding gantry frames (high-visibility safety yellow + dark hazard stripes)
	var mb := MeshBuilder.new()
	var yellow := Color("#f5b800")
	var black := Color("#16181d")
	var amber := Color("#ff7714")
	var leg_h := 5.6
	# Support leg sitting on the shoulder trigger spot
	mb.box(Vector3(0.0, leg_h * 0.5, 0.0), Vector3(0.42, leg_h, 0.42), yellow, true)
	mb.box(Vector3(0.0, 1.0, 0.0), Vector3(0.48, 0.55, 0.48), black, true)
	mb.box(Vector3(0.0, 2.2, 0.0), Vector3(0.48, 0.55, 0.48), black, true)
	# Overhead cantilever beam reaching partially across lane (distinctive silhouette at speed)
	mb.box(Vector3(-3.2, leg_h - 0.3, 0.0), Vector3(6.8, 0.46, 0.48), yellow, true)
	mb.box(Vector3(-2.0, leg_h - 0.3, 0.0), Vector3(0.9, 0.50, 0.52), black, true)
	mb.box(Vector3(-4.4, leg_h - 0.3, 0.0), Vector3(0.9, 0.50, 0.52), black, true)
	# Diagonal brace + top amber beacon
	mb.box(Vector3(-1.3, leg_h - 1.3, 0.0), Vector3(2.8, 0.22, 0.22), yellow, true)
	mb.box(Vector3(0.0, leg_h + 0.25, 0.0), Vector3(0.44, 0.34, 0.44), amber, true)
	mb.box(Vector3(-5.8, leg_h + 0.20, 0.0), Vector3(0.38, 0.28, 0.38), amber, true)

	var fmm := MultiMesh.new()
	fmm.transform_format = MultiMesh.TRANSFORM_3D
	fmm.instance_count = breakers.size()
	fmm.mesh = mb.commit(0.0, true)
	_frame_mm = MultiMeshInstance3D.new()
	_frame_mm.name = "PursuitBreakerFrames"
	_frame_mm.multimesh = fmm
	_frame_mm.material_override = MeshBuilder.material()
	add_child(_frame_mm)

	# 2. Pooled collapsing beam debris (1 draw call, fixed MAX_DEBRIS = 16)
	var dmb := MeshBuilder.new()
	dmb.box(Vector3.ZERO, Vector3(3.4, 0.34, 0.36), yellow, true)
	dmb.box(Vector3(0.8, 0.0, 0.0), Vector3(0.75, 0.38, 0.40), black, true)
	dmb.box(Vector3(-0.8, 0.0, 0.0), Vector3(0.75, 0.38, 0.40), black, true)
	var dmm := MultiMesh.new()
	dmm.transform_format = MultiMesh.TRANSFORM_3D
	dmm.instance_count = MAX_DEBRIS
	dmm.mesh = dmb.commit(0.0, true)
	_debris_mm = MultiMeshInstance3D.new()
	_debris_mm.name = "PursuitBreakerDebris"
	_debris_mm.multimesh = dmm
	_debris_mm.material_override = MeshBuilder.material()
	add_child(_debris_mm)

	_debris_pool.clear()
	for i in MAX_DEBRIS:
		_debris_pool.append({"active": false, "pos": Vector2.ZERO, "y": -50.0, "vy": 0.0, "vel": Vector2.ZERO, "yaw": 0.0, "pitch": 0.0, "age": 0.0})
		dmm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ZERO), Vector3(0, -100, 0)))


func reset() -> void:
	_debris_next = 0
	for i in breakers.size():
		var b: Dictionary = breakers[i]
		b.triggered = false
		b.collapse_t = 0.0
		b.clear_t = 0.0
		if _frame_mm != null:
			var p := b.pos as Vector2
			var h := atan2((b.dir as Vector2).x, -(b.dir as Vector2).y)
			var s := float(b.side)
			var basis := Basis(Vector3.UP, -h + (0.0 if s > 0.0 else PI))
			_frame_mm.multimesh.set_instance_transform(i, Transform3D(basis, Vector3(p.x, _track.height_at(p), p.y)))
	for i in _debris_pool.size():
		_debris_pool[i].active = false
		if _debris_mm != null:
			_debris_mm.multimesh.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ZERO), Vector3(0, -100, 0)))


func _spawn_debris(b: Dictionary) -> void:
	var cc := b.collapse_center as Vector2
	var fwd := b.dir as Vector2
	var right := b.right as Vector2
	var base_yaw := atan2(fwd.x, -fwd.y)
	for k in BEAMS_PER_COLLAPSE:
		var slot := _debris_next % MAX_DEBRIS
		_debris_next += 1
		var d: Dictionary = _debris_pool[slot]
		var spread := (float(k) - (BEAMS_PER_COLLAPSE - 1) * 0.5) * 0.9
		d.active = true
		d.pos = cc + right * (spread * 0.7) - fwd * (k * 0.65)
		d.y = 4.2 + float(k % 2) * 0.8
		d.vy = -1.5
		d.vel = -fwd * (1.2 + float(k % 3) * 0.6) + right * (spread * 0.8)
		d.yaw = base_yaw + (0.35 if k % 2 == 0 else -0.28) * (0.6 + float(k) * 0.12)
		d.pitch = 0.25 * (1.0 if k % 2 == 0 else -1.0)
		d.age = 0.0


func tick(dt: float, player_sim: VehicleSim, police: PoliceChase, rivals: Array, traffic: RoadTraffic) -> void:
	if breakers.is_empty():
		return
	var chasing := police != null and police.heat > 0
	var p_pos := player_sim.model.pos
	var p_spd := player_sim.model.speed()
	for i in breakers.size():
		var b: Dictionary = breakers[i]
		if not bool(b.triggered):
			if chasing and PursuitBreakerRules.check_trigger(b, p_pos, p_spd):
				b.triggered = true
				b.collapse_t = 0.0
				b.clear_t = 0.0
				if _frame_mm != null:
					_frame_mm.multimesh.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ZERO), Vector3(0, -100, 0)))
				_spawn_debris(b)
				AudioManager.sfx("metal_clang")
				var caught := _immobilize_caught(b, police)
				triggered.emit(i, caught)
		else:
			b.collapse_t = float(b.collapse_t) + dt
			b.clear_t = float(b.clear_t) + dt
			if float(b.collapse_t) <= PursuitBreakerRules.COLLAPSE_WINDOW_S:
				_immobilize_caught(b, police)
			if float(b.clear_t) < PursuitBreakerRules.DEBRIS_LIFE_S:
				# Solid debris hits player, rivals, and police
				_hit_car(b, player_sim)
				for r: CarController in rivals:
					_hit_car(b, r.sim)
				if police != null:
					for pi in police.cars.size():
						if police.active(pi):
							_hit_car(b, police.cars[pi].sim)
				if traffic != null:
					traffic.flow.add_other(b.collapse_center as Vector2, Vector2.ZERO, PursuitBreakerRules.DEBRIS_RADIUS_M, 1.8)
	_tick_debris(dt)


func _immobilize_caught(b: Dictionary, police: PoliceChase) -> int:
	if police == null:
		return 0
	var pos_list: Array = []
	var act_list: Array = []
	for pi in police.cars.size():
		pos_list.append(police.cars[pi].model.pos)
		act_list.append(police.active(pi) and not police.is_immobilized(pi))
	var caught := PursuitBreakerRules.caught_police_indices(b, pos_list, act_list)
	for pi in caught:
		police.immobilize(pi, 8.0)
	return caught.size()


func _hit_car(b: Dictionary, sim: VehicleSim) -> void:
	if sim.air.airborne:
		return
	var hit := PursuitBreakerRules.debris_hit(b, sim.model.pos)
	if not hit.is_empty():
		sim.hit_solid(hit.normal as Vector2, float(hit.push), "breaker")


func avoid_points() -> Array[Dictionary]:
	var pts: Array[Dictionary] = []
	for b: Dictionary in breakers:
		if bool(b.triggered) and float(b.clear_t) < PursuitBreakerRules.DEBRIS_LIFE_S:
			pts.append({"pos": b.collapse_center as Vector2, "radius": PursuitBreakerRules.DEBRIS_RADIUS_M, "clear_lat": float(b.clear_lat)})
	return pts


func _tick_debris(dt: float) -> void:
	if _debris_mm == null:
		return
	var mm := _debris_mm.multimesh
	for i in _debris_pool.size():
		var d: Dictionary = _debris_pool[i]
		if not bool(d.active):
			continue
		d.age = float(d.age) + dt
		if float(d.age) >= PursuitBreakerRules.DEBRIS_LIFE_S:
			d.active = false
			mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ZERO), Vector3(0, -100, 0)))
			continue
		var pos := (d.pos as Vector2) + (d.vel as Vector2) * dt
		var vel := (d.vel as Vector2).move_toward(Vector2.ZERO, 9.0 * dt)
		var y := float(d.y)
		var vy := float(d.vy) - 22.0 * dt
		y += vy * dt
		var pitch := float(d.pitch)
		if y <= 0.22:
			y = 0.22
			vy = -vy * 0.20 if absf(vy) > 1.5 else 0.0
			pitch = lerpf(pitch, 0.0, minf(dt * 8.0, 1.0))
		d.pos = pos
		d.vel = vel
		d.y = y
		d.vy = vy
		d.pitch = pitch
		var basis := Basis(Vector3.UP, -float(d.yaw)) * Basis(Vector3.RIGHT, pitch)
		mm.set_instance_transform(i, Transform3D(basis, Vector3(pos.x, _track.height_at(pos) + y, pos.y)))
