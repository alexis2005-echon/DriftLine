class_name MapLife
extends Node3D
## ENV-04 to ENV-06 map life: steam vents, sprinklers, a dog and ducks, gulls and crows, the windmill blades, a crowd
## that cheers on a big combo, waving flags and drifting cloud shadows. Everything is a capped particle emitter, one
## MultiMesh per kind, or a handful of nodes; it is built after the props from data/life.json and does nothing on Low
## (prop_density under 0.5). Motion is a pure function of time (see bird_pose, walk_pose, crowd_y) so it can be tested.
## Nothing here collides with anything.

var _t := 0.0
var _cheer := 0.0
var _cfg: Dictionary = {}
var _jobs: Array[Dictionary] = []     # {kind, mm, ...} animated every frame
var stats := {"emitters": 0, "birds": 0, "walkers": 0, "crowd": 0, "flags": 0, "clouds": 0, "spinners": 0}


## placed: the props PropPlacer made; landmarks: the Landmarks.find result; perf: Config.physics.perf.
func build(track: Track, placed: Array[Dictionary], landmarks: Array[Dictionary], cfg: Dictionary, perf: Dictionary) -> void:
	_cfg = cfg
	if float(perf.get("prop_density", 1.0)) < 0.5:
		return
	var m: Dictionary = cfg.get("maps", {}).get(track.map_id, {})
	if m.has("steam"):
		_emitters(placed, m.steam, true)
	if m.has("sprinklers"):
		_emitters(placed, m.sprinklers, false)
	if m.has("gulls"):
		_flock(landmarks, m.gulls)
	if m.has("crows"):
		_flock(landmarks, m.crows)
	if m.has("spinner"):
		_spinner(landmarks, m.spinner)
	if m.has("dog"):
		_dog(track, m.dog)
	if m.has("ducks"):
		_ducks(track, m.ducks)
	if m.has("crowd"):
		_crowd(placed, m.crowd)
	if m.has("flags"):
		_flags(placed, m.flags)
	if m.has("clouds"):
		_clouds(track, m.clouds)
	set_process(not _jobs.is_empty())


## A big combo: the crowd jumps for a moment.
func cheer() -> void:
	_cheer = 1.0


# --- pure motion functions (tested) ---------------------------------------------------------------------------

## Bird i of n circling a centre: position (x, y, z) offset and yaw. Staggered around the circle, a little bob.
static func bird_pose(i: int, n: int, t: float, radius: float, height: float, speed: float) -> Dictionary:
	var a := TAU * (float(i) / maxf(n, 1)) + t * speed
	var r := radius * (0.8 + 0.2 * sin(float(i) * 2.1))
	var pos := Vector3(cos(a) * r, height + sin(t * 1.3 + i) * 1.5, sin(a) * r)
	return {"pos": pos, "yaw": -a - PI * 0.5, "bank": sin(t * 6.0 + i) * 0.35}


## A walker pacing a line of length walk_m: position along it (0..walk_m) and the heading sign (+1 out, -1 back).
static func walk_pose(t: float, walk_m: float, speed: float) -> Dictionary:
	var period := 2.0 * walk_m / maxf(speed, 0.01)
	var u := fposmod(t, period) / period
	var d := u * 2.0 * walk_m if u < 0.5 else (2.0 - u * 2.0) * walk_m
	return {"d": d, "dir": 1.0 if u < 0.5 else -1.0}


## Height (m) of crowd blob i: a small bob all the time, a jump while `cheer` (0..1) is on.
static func crowd_y(i: int, t: float, cheer: float, jump_m: float) -> float:
	var bob := absf(sin(t * 3.0 + float(i) * 1.7)) * 0.08
	return bob + cheer * jump_m * absf(sin(t * 9.0 + float(i) * 0.9))


# --- builders ---------------------------------------------------------------------------------------------------

func _emitters(placed: Array[Dictionary], def: Dictionary, steam: bool) -> void:
	var picks: Array[Dictionary] = []
	for p in placed:
		if p.kit == def.kit:
			picks.append(p)
	var n := mini(int(def.max), picks.size())
	for k in n:
		var p: Dictionary = picks[int(float(k) * picks.size() / maxf(n, 1))]   # spread along the list
		var e := CPUParticles3D.new()
		e.amount = int(def.amount)
		e.lifetime = 1.8 if steam else 0.8
		e.local_coords = false
		e.position = Vector3(p.pos.x, p.y + (0.8 if steam else 0.3), p.pos.y)
		e.direction = Vector3(0, 1, 0)
		e.spread = 12.0 if steam else 28.0
		e.initial_velocity_min = 1.0 if steam else 3.2
		e.initial_velocity_max = 2.0 if steam else 4.4
		e.gravity = Vector3(0, 0.3, 0) if steam else Vector3(0, -9.8, 0)
		e.scale_amount_min = 0.5 if steam else 0.05
		e.scale_amount_max = 1.2 if steam else 0.09
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color(1, 1, 1, 0.3) if steam else Color(0.75, 0.9, 1.0, 0.85)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		if steam:
			var sm := SphereMesh.new()
			sm.radius = 0.5
			sm.height = 1.0
			sm.radial_segments = 6
			sm.rings = 3
			sm.material = mat
			e.mesh = sm
		else:
			var bm := BoxMesh.new()
			bm.size = Vector3.ONE
			bm.material = mat
			e.mesh = bm
		e.visibility_range_end = 220.0
		add_child(e)
		stats.emitters += 1


func _landmark(landmarks: Array[Dictionary], id: String) -> Dictionary:
	for l in landmarks:
		if str(l.id) == id:
			return l
	return {}


func _multimesh(mesh: Mesh, count: int, mat: Material, with_colors: bool = false) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = with_colors
	mm.mesh = mesh
	mm.instance_count = count
	mm.custom_aabb = AABB(Vector3(-4000, -100, -4000), Vector3(8000, 600, 8000))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)
	return mm


func _flock(landmarks: Array[Dictionary], def: Dictionary) -> void:
	var lm := _landmark(landmarks, str(def.around))
	if lm.is_empty():
		return
	var n := int(def.count)
	var mm := _multimesh(PropKits.mesh(str(def.kit)), n, MeshBuilder.prop_material(0.0), true)
	var col := Color.html(str(def.color))
	for i in n:
		mm.set_instance_color(i, col)
	_jobs.append({"kind": "flock", "mm": mm, "n": n, "centre": Vector3(lm.pos.x, lm.y, lm.pos.y), "radius": float(def.radius_m), "height": float(def.height_m), "speed": float(def.speed)})
	stats.birds += n


func _spinner(landmarks: Array[Dictionary], def: Dictionary) -> void:
	var lm := _landmark(landmarks, str(def.landmark))
	if lm.is_empty():
		return
	var len_m := float(def.blade_len_m)
	var half := len_m * 0.5
	var mb := MeshBuilder.new()
	var timber := Color("#4e3624")
	var canvas := Color("#F4EFE2")
	# Four lattice-framed sail arms: dark timber spar + offset canvas lattice slats
	for i in 4:
		var a := i * PI * 0.5
		var b := Basis(Vector3.FORWARD, a)
		mb.box_turned(b * Vector3(0.0, half * 0.54, 0.0), Vector3(0.18, half * 0.96, 0.12), timber, b)
		mb.box_turned(b * Vector3(0.46, half * 0.58, 0.02), Vector3(0.66, half * 0.72, 0.06), canvas, b)
		for r in 3:
			var ry := half * (0.34 + r * 0.22)
			mb.box_turned(b * Vector3(0.46, ry, 0.06), Vector3(0.76, 0.08, 0.08), timber.darkened(0.08), b)
	mb.prism(0.0, 0.0, -0.22, 0.44, 0.48, 0.36, 6, Color("#3B4350"))
	var mi := MeshInstance3D.new()
	mi.mesh = mb.commit(0.0, true)
	mi.material_override = MeshBuilder.prop_material(0.0)
	var off: Array = def.offset
	var yaw := float(lm.yaw)
	mi.position = Vector3(lm.pos.x, lm.y, lm.pos.y) + Basis(Vector3.UP, yaw) * Vector3(float(off[0]), float(off[1]), float(off[2]))
	mi.rotation.y = yaw
	add_child(mi)
	_jobs.append({"kind": "spin", "node": mi, "turns": float(def.turns_per_s)})
	stats.spinners += 1


func _free_lawn_spot(track: Track, min_off: float, max_off: float, seed_value: int) -> Variant:
	var pl := PropPlacer.new()
	pl.setup(track, JsonData.load_file("res://data/props.json"))
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for k in 400:
		var path := track.ref_path
		var i := rng.randi() % path.count
		var tg := path.tangents[i]
		var p := path.points[i] + Vector2(-tg.y, tg.x) * (1.0 if rng.randf() < 0.5 else -1.0) * (track.road_width * 0.5 + rng.randf_range(min_off, max_off))
		if pl.valid(p, {"max_slope_deg": 10.0}):
			return p
	return null


func _dog(track: Track, def: Dictionary) -> void:
	var spot: Variant = _free_lawn_spot(track, 12.0, 40.0, 4242)
	if spot == null:
		return
	var mm := _multimesh(PropKits.mesh(str(def.kit)), 1, MeshBuilder.prop_material(0.0))
	_jobs.append({"kind": "walk", "mm": mm, "origin": spot, "track": track, "walk": float(def.walk_m), "speed": float(def.speed), "yaw": 0.7})
	stats.walkers += 1


func _ducks(track: Track, def: Dictionary) -> void:
	var tr := track.terrain
	# the pond: the water cell nearest to a road within 80 m
	var best: Variant = null
	var best_d := 80.0
	for path: PathSamples in track.world_roads:
		for i in range(0, path.count, 4):
			for a in 12:
				var p: Vector2 = path.points[i] + Vector2(cos(TAU * a / 12.0), sin(TAU * a / 12.0)) * 30.0
				if tr.in_bounds(p.x, p.y) and tr.is_water(p.x, p.y):
					var d := path.points[i].distance_to(p)
					if d < best_d:
						best_d = d
						best = p
	if best == null:
		return
	var n := int(def.count)
	var mm := _multimesh(PropKits.mesh(str(def.kit)), n, MeshBuilder.prop_material(0.0))
	_jobs.append({"kind": "ducks", "mm": mm, "n": n, "centre": best, "radius": float(def.radius_m), "track": track})
	stats.walkers += n


func _crowd(placed: Array[Dictionary], def: Dictionary) -> void:
	var stands: Array[Dictionary] = []
	for p in placed:
		if p.kit == def.grandstand:
			stands.append(p)
	if stands.is_empty():
		return
	var per := int(def.per_stand)
	var total := stands.size() * per
	var mm := _multimesh(PropKits.mesh(str(def.kit)), total, MeshBuilder.prop_material(0.0), true)
	var tints := PropKits.tints(str(def.kit))
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	var locals: Array[Vector3] = []
	var cols := 9
	for j in per:
		var tier := j / cols
		var col := j % cols
		locals.append(Vector3(-3.5 + col * 0.875, 0.7 * (tier + 1), -1.3 + 0.9 * tier + 0.25))
	var items: Array[Transform3D] = []
	for s in stands:
		var basis := Basis(Vector3.UP, float(s.yaw)) * Basis.from_scale(Vector3.ONE * float(s.scale))
		for l in locals:
			items.append(Transform3D(basis, Vector3(s.pos.x, s.y, s.pos.y) + basis * l))
	for i in total:
		mm.set_instance_color(i, tints[rng.randi() % tints.size()])
	_jobs.append({"kind": "crowd", "mm": mm, "items": items, "n": total})
	stats.crowd = total


func _flags(placed: Array[Dictionary], def: Dictionary) -> void:
	var poles: Array[Dictionary] = []
	for p in placed:
		if p.kit == def.pole:
			poles.append(p)
	if poles.is_empty():
		return
	var size: Array = def.size_m
	var q := QuadMesh.new()
	q.size = Vector2(float(size[0]), float(size[1]))
	q.subdivide_width = 6
	q.subdivide_depth = 0
	q.center_offset = Vector3(float(size[0]) * 0.5, 0.0, 0.0)   # u = 0 is the pole side
	var sm := ShaderMaterial.new()
	sm.shader = load("res://assets/shaders/flag.gdshader")
	var mm := _multimesh(q, poles.size(), sm)
	for i in poles.size():
		var p: Dictionary = poles[i]
		var basis := Basis(Vector3.UP, float(p.yaw) + PI * 0.5)
		mm.set_instance_transform(i, Transform3D(basis, Vector3(p.pos.x, p.y + float(def.top_m) - 0.5, p.pos.y)))
	stats.flags = poles.size()


func _clouds(track: Track, def: Dictionary) -> void:
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(0, 0, 0, 0.45), Color(0, 0, 0, 0.0)])
	g.offsets = PackedFloat32Array([0.0, 1.0])
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 64
	tex.height = 64
	var size := float(def.size_m)
	var size_m := track.terrain.size_m
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in int(def.count):
		var d := Decal.new()
		d.size = Vector3(size, 400.0, size)
		d.texture_albedo = tex
		d.cull_mask = 1
		d.position = Vector3(rng.randf() * size_m.x, 100.0, rng.randf() * size_m.y)
		add_child(d)
		_jobs.append({"kind": "cloud", "node": d, "speed": float(def.speed_mps), "bounds": size_m, "dir": Vector2(0.8, 0.6).normalized()})
		stats.clouds += 1


# --- animation --------------------------------------------------------------------------------------------------------

func _process(dt: float) -> void:
	_t += dt
	_cheer = maxf(_cheer - dt * 0.5, 0.0)
	var reduced := UiTheme.reduced_motion
	for job in _jobs:
		match job.kind:
			"flock":
				var mm: MultiMesh = job.mm
				for i in int(job.n):
					var bp := bird_pose(i, int(job.n), _t, float(job.radius), float(job.height), float(job.speed))
					var b := Basis(Vector3.UP, float(bp.yaw)) * Basis(Vector3(0, 0, 1), float(bp.bank))
					mm.set_instance_transform(i, Transform3D(b, job.centre + bp.pos))
			"spin":
				if not reduced:
					(job.node as Node3D).rotation.z = _t * TAU * float(job.turns)
			"walk":
				var wp := walk_pose(_t, float(job.walk), float(job.speed))
				var fwd := Vector2(sin(float(job.yaw)), cos(float(job.yaw)))
				var p: Vector2 = job.origin + fwd * float(wp.d)
				var y: float = (job.track as Track).terrain.height_at(p.x, p.y)
				var yaw := float(job.yaw) + (0.0 if float(wp.dir) > 0.0 else PI)
				(job.mm as MultiMesh).set_instance_transform(0, Transform3D(Basis(Vector3.UP, yaw), Vector3(p.x, y, p.y)))
			"ducks":
				var mm2: MultiMesh = job.mm
				for i in int(job.n):
					var a := TAU * i / float(job.n) + _t * 0.15
					var r := float(job.radius) * (0.5 + 0.3 * float(i % 2))
					var p2: Vector2 = job.centre + Vector2(cos(a), sin(a)) * r
					var y2: float = (job.track as Track).terrain.water_level
					mm2.set_instance_transform(i, Transform3D(Basis(Vector3.UP, -a - PI * 0.5), Vector3(p2.x, y2, p2.y)))
			"crowd":
				var mm3: MultiMesh = job.mm
				var jump := float(_cfg.get("cheer_jump_m", 0.45))
				var cheer := 0.0 if reduced else _cheer
				var items: Array[Transform3D] = job.items
				for i in int(job.n):
					var tf := items[i]
					tf.origin.y += crowd_y(i, _t, cheer, jump) if not reduced else 0.0
					mm3.set_instance_transform(i, tf)
			"cloud":
				var node: Decal = job.node
				node.position.x += job.dir.x * float(job.speed) * dt
				node.position.z += job.dir.y * float(job.speed) * dt
				var b: Vector2 = job.bounds
				node.position.x = fposmod(node.position.x, b.x)
				node.position.z = fposmod(node.position.z, b.y)
