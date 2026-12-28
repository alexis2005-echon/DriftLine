class_name SetTrain
extends Node3D
## The freight train of a map set: scenery on the "railway" line, with the lights, bell and gates of its crossing.
## It follows the race clock, so a replay shows it where it was. Numbers: data/traffic.json -> train.

const RED := Color("#C8452F")
const WHITE := Color("#F4F6F8")
const DARK := Color("#23272e")
const WHEEL := Color("#14161a")
const YELLOW := Color("#F2B300")
const WAGON_COLOURS: Array[String] = ["#8B4A2F", "#2F6FB3", "#2E8B63", "#7d828c", "#a9503a", "#c9a15a"]

var arrive := INF          # race time at which the head reaches the crossing
var passed := false        # the finish train has had its turn
var cross := Vector2.ZERO
var _track: Track
var _cfg: Dictionary = {}
var _finish := false       # this route gets the train at its finish; others now and then
var _loco: Node3D
var _wagons: Array[MultiMeshInstance3D] = []
var _gates: Array[Node3D] = []
var _lamps: Array[MeshInstance3D] = []
var _bell: AudioStreamPlayer3D
var _horn: AudioStreamPlayer3D
var _ring := 0.0
var _horned := -INF
var _line_y := 0.0


static func config() -> Dictionary:
	return JsonData.load_file("res://data/traffic.json").train


static func on(map_id: String) -> bool:
	return MapSet.of(map_id).has("railway")


## Metres from the head of the locomotive to the end of the last wagon.
static func length_of(cfg: Dictionary) -> float:
	return float(cfg.loco_m) + int(cfg.wagons) * (float(cfg.wagon_m) + float(cfg.gap_m))


## Where the head is at race time t, along the line (x). The finish train runs once; `at` is when it reaches the crossing.
static func head_x(cross_x: float, at: float, t: float, cfg: Dictionary) -> float:
	return cross_x + (t - at) * float(cfg.speed_mps)


## When the next "now and then" train reaches the crossing, seen from time t.
static func next_pass(t: float, cfg: Dictionary) -> float:
	var every := float(cfg.every_s)
	var first := float(cfg.first_s)
	var gone := (length_of(cfg) + float(cfg.far_m)) / float(cfg.speed_mps)
	return first + maxf(ceilf((t - gone - first) / every), 0.0) * every


## Whether the gates are down at time t for a train due at `at`.
static func closed(at: float, t: float, cfg: Dictionary) -> bool:
	return t >= at - float(cfg.warn_s) and t <= at + length_of(cfg) / float(cfg.speed_mps) + 1.0


func setup(track: Track, route_id: String) -> void:
	_track = track
	_cfg = config()
	_finish = route_id == str(_cfg.finish_route)
	var rail: Dictionary = MapSet.of(track.map_id).railway
	var at: Array = rail.crossings[0].at
	cross = Vector2(float(at[0]), float(at[1]))
	_line_y = float(rail.line[0][1])
	_build()
	if not _finish:
		arrive = next_pass(0.0, _cfg)
	show_at(0.0)


## One physics step. `left_m`: the player's metres to the finish; `speed` theirs. A replay passes no cars.
func tick(t: float, left_m: float, speed: float, sims: Array) -> void:
	if _finish:
		var lead := float(_cfg.lead_s)
		if not passed and left_m / maxf(speed, float(_cfg.plan_mps)) <= lead:
			passed = true
			arrive = t + left_m / maxf(speed, float(_cfg.plan_mps))
			arrive = maxf(arrive, t + float(_cfg.warn_s))
	elif t > arrive + (length_of(_cfg) + float(_cfg.far_m)) / float(_cfg.speed_mps):
		arrive = next_pass(t, _cfg)
	show_at(t)
	var front := head_x(cross.x, arrive, t, _cfg)
	var back := front - length_of(_cfg)
	for sim: VehicleSim in sims:   # nothing on a route gets here; a car that does meets a wall
		var p := sim.model.pos
		var out := p.y - _line_y
		var reach := float(_cfg.half_w) + 1.0
		if absf(out) < reach and p.x > back - 1.0 and p.x < front + 1.0:
			sim.hit_solid(Vector2(0.0, 1.0 if out >= 0.0 else -1.0), reach - absf(out))


## Puts the train, gates, lamps and sounds where they belong at time t.
func show_at(t: float) -> void:
	var front := head_x(cross.x, arrive, t, _cfg) if arrive != INF else -INF
	var length := length_of(_cfg)
	var far := float(_cfg.far_m)
	var seen := arrive != INF and front > cross.x - far and front - length < cross.x + far
	_loco.visible = seen
	for w in _wagons:
		w.visible = seen
	if seen:
		var loco_m := float(_cfg.loco_m)
		_loco.position = _on_line(front - loco_m * 0.5)
		var count := [0, 0]
		for i in int(_cfg.wagons):
			var x := front - loco_m - (i + 0.5) * (float(_cfg.wagon_m) + float(_cfg.gap_m))
			var kind := i % 2
			_wagons[kind].multimesh.set_instance_transform(count[kind], Transform3D(Basis.IDENTITY, _on_line(x)))
			count[kind] += 1
	var down := arrive != INF and closed(arrive, t, _cfg)
	var share := clampf((t - arrive + float(_cfg.warn_s)) / 2.0, 0.0, 1.0) if down else 0.0
	for gate in _gates:
		gate.rotation.z = lerpf(deg_to_rad(82.0), 0.0, share)
	for i in _lamps.size():
		_lamps[i].visible = down and int(t * 2.5) % 2 == i % 2
	if not is_inside_tree():
		return
	if down and t >= _ring:
		_ring = t + 0.55
		_bell.play()
	elif t < _ring - 1.0:
		_ring = t
	if arrive != INF and arrive != _horned and t >= arrive - 4.0 and t < arrive:
		_horned = arrive
		_horn.play()
	if seen:
		_horn.position = _loco.position + Vector3.UP * 3.0


func _on_line(x: float) -> Vector3:
	var p := Vector2(x, _line_y)
	var terrain := _track.terrain
	var y: float = terrain.height_at(x, _line_y) if terrain != null and terrain.in_bounds(x, _line_y) else _track.height_at(cross)
	return Vector3(p.x, y + 0.1, p.y)


func _build() -> void:
	var mat := MeshBuilder.material()
	_loco = _node(_loco_mesh(), mat, "Locomotive")
	for kind in 2:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = false
		mm.mesh = _wagon_mesh(kind)
		mm.instance_count = ceili(int(_cfg.wagons) * 0.5) if kind == 0 else int(_cfg.wagons) / 2
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "Wagons%d" % kind
		mmi.multimesh = mm
		mmi.material_override = mat
		mmi.custom_aabb = AABB(Vector3(-2000, -50, _line_y - 6.0), Vector3(6000, 200, 12.0))
		add_child(mmi)
		_wagons.append(mmi)
	_build_crossing(mat)
	_bell = _speaker("crossing_bell", 14.0, 260.0)
	_bell.position = Vector3(cross.x, _track.height_at(cross) + 3.0, cross.y)
	_horn = _speaker("train_horn", 40.0, 700.0)
	_horn.position = _bell.position


func _speaker(sound: String, unit: float, far: float) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.stream = AudioManager.load_sound(sound)
	p.bus = "SFX"   # follows the sound settings
	p.unit_size = unit
	p.max_distance = far
	add_child(p)
	return p


func _node(mesh: Mesh, mat: Material, label: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = label
	mi.mesh = mesh
	mi.material_override = mat
	add_child(mi)
	return mi


## The gates and lamps on both sides of the line, across the road that crosses it.
func _build_crossing(mat: Material) -> void:
	var half := _track.road_width * 0.5
	for side: float in [-1.0, 1.0]:   # north and south of the rails; the arm reaches across from the right-hand side
		var z := cross.y + side * 4.4
		var x := cross.x - side * (half + 0.9)
		var y := _track.height_at(Vector2(x, z))
		var post := MeshBuilder.new()
		post.box(Vector3(0, 1.6, 0), Vector3(0.22, 3.2, 0.22), DARK)
		post.box(Vector3(0, 3.1, 0), Vector3(1.5, 0.22, 0.1), WHITE)
		post.box(Vector3(0, 2.6, 0), Vector3(1.0, 0.5, 0.14), DARK)
		var p := _node(post.commit(0.2), mat, "CrossingPost")
		p.position = Vector3(x, y, z)
		var arm := MeshBuilder.new()
		var reach := half + 0.6
		for k in 8:
			arm.box(Vector3(side * reach * (k + 0.5) / 8.0, 0.0, 0.0), Vector3(reach / 8.0, 0.16, 0.12), RED if k % 2 == 0 else WHITE)
		var gate := Node3D.new()
		gate.position = Vector3(x, y + 1.15, z + side * 0.25)
		add_child(gate)
		var mi := MeshInstance3D.new()
		mi.mesh = arm.commit(0.0)
		mi.material_override = mat
		gate.add_child(mi)
		_gates.append(gate)
		for k in 2:
			var lamp := MeshInstance3D.new()
			var ball := BoxMesh.new()
			ball.size = Vector3(0.34, 0.34, 0.2)
			lamp.mesh = ball
			var red := StandardMaterial3D.new()
			red.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			red.albedo_color = Color(1.0, 0.16, 0.1)
			lamp.material_override = red
			lamp.position = Vector3(x + (k - 0.5) * 0.55, y + 2.6, z)
			add_child(lamp)
			_lamps.append(lamp)


func _loco_mesh() -> ArrayMesh:
	var mb := MeshBuilder.new()
	var half := float(_cfg.loco_m) * 0.5
	mb.box(Vector3(0, 0.9, 0), Vector3(half * 2.0, 0.5, 2.8), DARK)
	mb.box(Vector3(-1.5, 2.4, 0), Vector3(half * 2.0 - 5.0, 2.5, 2.3), RED)
	mb.box(Vector3(half - 2.6, 2.7, 0), Vector3(3.4, 3.1, 2.9), RED)
	mb.box(Vector3(half - 0.88, 3.4, 0), Vector3(0.06, 0.9, 2.5), Color("#4a6a80"))
	mb.box(Vector3(half - 0.45, 1.8, 0), Vector3(0.9, 1.3, 2.4), YELLOW)
	mb.box(Vector3(half - 2.6, 4.34, 0), Vector3(3.8, 0.18, 3.0), DARK)
	mb.box(Vector3(half + 0.02, 1.9, 0), Vector3(0.05, 0.3, 0.9), Color(1.0, 0.95, 0.7, 0.25))
	mb.box(Vector3(-1.5, 2.0, 0), Vector3(half * 2.0 - 4.6, 0.25, 2.36), WHITE)
	for x: float in [-half + 1.4, -half + 3.0, half - 3.0, half - 1.4]:
		for z: float in [-1.0, 1.0]:
			mb.box(Vector3(x, 0.45, z), Vector3(1.1, 0.9, 0.28), WHEEL)
	return mb.commit(0.2)


## kind 0: a box wagon; 1: a tank wagon.
func _wagon_mesh(kind: int) -> ArrayMesh:
	var mb := MeshBuilder.new()
	var half := float(_cfg.wagon_m) * 0.5
	mb.box(Vector3(0, 0.95, 0), Vector3(half * 2.0, 0.3, 2.7), DARK)
	if kind == 0:
		var col := Color.html(WAGON_COLOURS[0])
		mb.box(Vector3(0, 2.45, 0), Vector3(half * 2.0 - 0.4, 2.7, 2.8), col)
		mb.box(Vector3(0, 2.45, 0), Vector3(2.4, 2.5, 2.86), col.darkened(0.2))
		mb.box(Vector3(0, 3.85, 0), Vector3(half * 2.0 - 0.3, 0.14, 2.9), col.darkened(0.35))
	else:
		var col := Color.html(WAGON_COLOURS[3])
		mb.box(Vector3(0, 2.3, 0), Vector3(half * 2.0 - 1.0, 2.0, 1.7), col)
		mb.box(Vector3(0, 2.3, 0), Vector3(half * 2.0 - 1.0, 1.3, 2.5), col)
		mb.box(Vector3(0, 3.45, 0), Vector3(1.2, 0.35, 1.0), DARK)
	for x: float in [-half + 1.3, -half + 2.6, half - 2.6, half - 1.3]:
		for z: float in [-1.0, 1.0]:
			mb.box(Vector3(x, 0.45, z), Vector3(0.9, 0.9, 0.24), WHEEL)
	return mb.commit(0.2)
