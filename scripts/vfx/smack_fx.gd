class_name SmackFx
extends Node3D
## ENV-17: what a hit thing does on screen. It is taken out of its MultiMesh, a pooled copy flies, topples or splits
## (never more than hits.moving_max at once), and where it comes to rest it goes back into the MultiMesh, so what lies
## there costs no draw call. SmackIndex says what was hit; reset() there puts everything back.

const HIDDEN := Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO)
const CATCH_UP_DT := 1.0 / 15.0   # replay: the step used to bring a jump in time up to date

var _t: Track
var _cfg: Dictionary
var _moved := {}          # [MultiMesh, instance] -> where it stood
var _now := {}            # [MultiMesh, instance] -> where this has put it
var _flying: Array[Dictionary] = []
var _free: Array[MultiMeshInstance3D] = []
var _debris: MultiMesh            # the planks and pieces of what split
var _pieces: Array[Dictionary] = []
var _debris_i := 0
var _dark: Array[MultiMeshInstance3D] = []   # lit kits that lie on the ground: their light is out
var _leaves: Array[CPUParticles3D] = []
var _leaf_i := 0
var _water: CPUParticles3D
var _rng := RandomNumberGenerator.new()
var _manual := false       # a replay moves what flies, in its own time
var _quiet := false        # no leaves or water for what happened before the moment shown
var _next := 0             # replay: the next event of the log


func setup(track: Track) -> void:
	name = "SmackFx"
	_t = track
	_cfg = SmackIndex.config().fx
	_rng.seed = 7
	_t.smacks.knocked.connect(knock)
	_t.smacks.struck.connect(_on_struck)
	_t.smacks.restored.connect(restore)
	set_process(false)


func _max_moving() -> int:
	var caps: Dictionary = SmackIndex.config().hits.moving_max
	# looked up by path: --script runs compile this (through Track) before the autoloads exist
	var prefs := (Engine.get_main_loop() as SceneTree).root.get_node_or_null("Prefs")
	return int(caps.get(str(prefs.get_s("quality")) if prefs != null else "medium", caps.medium))


func moving() -> int:
	return _flying.size()


## Thing `id` was hit by a car going `vel`.
func knock(id: int, vel: Vector2) -> void:
	var index := _t.smacks
	var kit := index.name_of(id)
	var at := index.position_of(id)
	var foot := Vector3(at.x, index.height_of(id), at.y)
	var refs: Array = index.drawn.get(id, [])
	if _t.lamps != null and kit == "street_lamp":
		_t.lamps.darken(at)
	if index.kind(id) == SmackIndex.SOFT:
		for ref: Array in refs:   # flattened where it stands
			var xf := _remember(ref)
			xf.basis = xf.basis * Basis.from_scale(Vector3(1.0, float(_cfg.flatten), 1.0))
			_put(ref, xf)
		if not _quiet:
			_burst(foot + Vector3.UP * 0.6, Color.html(str(_cfg.leaf_colour)))
		return
	var near: Array = []
	for ref: Array in refs:
		var xf := _remember(ref)
		_put(ref, Transform3D(HIDDEN, xf.origin))
		if ref[2] != null:   # the near model; the far box only disappears
			near = ref
	if near.is_empty():
		return
	var start: Transform3D = near[3]
	if _cfg.pieces.has(kit):
		_split(near[0], int(_cfg.pieces[kit]), start, vel)
		return
	_launch(kit, near, start, vel)
	if kit in _cfg.jet and not _quiet:
		_jet(foot)


func _remember(ref: Array) -> Transform3D:
	_moved[[ref[0], int(ref[1])]] = ref[3]
	return ref[3]


func _put(ref: Array, xf: Transform3D) -> void:
	_now[[ref[0], int(ref[1])]] = xf
	(ref[0] as MultiMesh).set_instance_transform(int(ref[1]), xf)


## Where instance `i` of `mm` has been put; `home` while it has not been touched. (A headless run draws nothing.)
func shown(mm: MultiMesh, i: int, home: Transform3D) -> Transform3D:
	return _now.get([mm, i], home)


func _launch(kit: String, ref: Array, start: Transform3D, vel: Vector2) -> void:
	if _flying.size() >= _max_moving():
		_land(0)   # the oldest one comes to rest at once
	var src: MultiMesh = ref[0]
	var node: MultiMeshInstance3D = _free.pop_back() if not _free.is_empty() else null
	if node == null:
		node = MultiMeshInstance3D.new()
		node.multimesh = MultiMesh.new()
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
	var mm := node.multimesh
	mm.instance_count = 0
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = src.use_colors
	mm.mesh = src.mesh
	mm.instance_count = 1
	if src.use_colors:
		mm.set_instance_color(0, src.get_instance_color(int(ref[1])))
	var lit: bool = kit in _cfg.lit
	node.material_override = EnvMaterials.prop(0.0, EnvMaterials.family_of(kit)) if lit else ref[2]
	mm.set_instance_transform(0, start)
	node.visible = true
	var dir := Vector3(vel.x, 0.0, vel.y)
	var side := dir.normalized().cross(Vector3.UP)
	var fly := {"node": node, "xf": start, "ref": ref, "kit": kit, "t": 0.0, "topple": kit in _cfg.topple, "lit": lit, "base": start,
		"vel": dir * float(_cfg.carry) + Vector3.UP * float(_cfg.up) * _rng.randf_range(0.7, 1.2) + side * float(_cfg.side) * _rng.randf_range(-1.0, 1.0),
		# the spin and the fall go the way the car was going
		"axis": Vector3.UP.cross(dir).normalized() if dir.length() > 0.1 else Vector3.RIGHT,
		"spin": float(_cfg.spin) * _rng.randf_range(0.6, 1.2)}
	_flying.append(fly)
	set_process(not _manual)


func _process(dt: float) -> void:
	step(dt)


## True while something is still in the air.
func busy() -> bool:
	return not _flying.is_empty() or _pieces.any(func(p: Dictionary) -> bool: return not p.rest)


func step(dt: float) -> void:
	var i := 0
	while i < _flying.size():
		var f := _flying[i]
		f.t += dt
		var xf: Transform3D = f.xf
		var done := false
		if f.topple:
			var k: float = minf(f.t / float(_cfg.topple_s), 1.0)
			xf = Transform3D(Basis(f.axis, PI * 0.5 * k * k) * (f.base as Transform3D).basis, (f.base as Transform3D).origin)
			done = k >= 1.0
		else:
			f.vel.y -= float(_cfg.gravity) * dt
			var middle: Vector3 = xf.origin + xf.basis.y * _half_height(f.node)
			xf.basis = Basis(f.axis, f.spin * dt) * xf.basis
			middle += f.vel * dt
			xf.origin = middle - xf.basis.y * _half_height(f.node)
			var ground := _t.height_at(Vector2(middle.x, middle.z))
			if middle.y < ground + 0.25 and f.vel.y < 0.0:
				xf.origin.y += ground + 0.25 - middle.y
				f.vel.y = -f.vel.y * float(_cfg.bounce)
				f.vel.x *= float(_cfg.friction)
				f.vel.z *= float(_cfg.friction)
				f.spin *= float(_cfg.friction)
				done = f.vel.length() < float(_cfg.rest_mps)
			done = done or f.t >= float(_cfg.rest_after_s)
		f.xf = xf
		(f.node as MultiMeshInstance3D).multimesh.set_instance_transform(0, xf)
		if done:
			_land(i)
		else:
			i += 1
	_move_pieces(dt)
	set_process(not _manual and busy())


# --- replay: the recorded knocks are played back, nothing is simulated again -------------------------------------------

## A replay takes over (true) or hands back (false).
func drive(on: bool) -> void:
	_manual = on
	set_process(not on and busy())


## The world as it was at time `t`, from the log of a RaceRecording (t, id, velocity x, y).
func seek_log(log_: PackedFloat32Array, t: float) -> void:
	restore()
	_rng.seed = 7
	_next = 0
	_quiet = true
	var at := -INF
	while _next * 4 < log_.size() and log_[_next * 4] <= t:
		_run(log_[_next * 4] - at)
		at = log_[_next * 4]
		_event(log_)
	_run(t - at)
	_quiet = false


## Playing forward: `dt` seconds of the recording have passed and it now stands at `t`.
func play_log(log_: PackedFloat32Array, t: float, dt: float) -> void:
	step(dt)
	while _next * 4 < log_.size() and log_[_next * 4] <= t:
		_event(log_)


func _event(log_: PackedFloat32Array) -> void:
	var k := _next * 4
	_next += 1
	var id := int(log_[k + 1])
	if id < 0:
		restore()
	elif id < _t.smacks.size():
		knock(id, Vector2(log_[k + 2], log_[k + 3]))


func _run(seconds: float) -> void:
	var left := minf(seconds, float(_cfg.rest_after_s) + CATCH_UP_DT)
	while left > 0.0 and busy():
		step(minf(left, CATCH_UP_DT))
		left -= CATCH_UP_DT


func _half_height(node: MultiMeshInstance3D) -> float:
	return node.multimesh.mesh.get_aabb().size.y * 0.5


## Flying thing `i` lies down where it is and goes back into its MultiMesh.
func _land(i: int) -> void:
	var f: Dictionary = _flying.pop_at(i)
	var node: MultiMeshInstance3D = f.node
	var xf: Transform3D = f.xf
	if not f.topple:
		var aabb := node.multimesh.mesh.get_aabb()
		var scale := (f.base as Transform3D).basis.get_scale().x
		var yaw := Basis(Vector3.UP, _rng.randf() * TAU)
		var tall := aabb.size.y > maxf(aabb.size.x, aabb.size.z)   # a tall thing ends on its side
		var basis := yaw * (Basis(Vector3.RIGHT, PI * 0.5) if tall else Basis()) * Basis.from_scale(Vector3.ONE * scale)
		var middle := xf * aabb.get_center()
		var half := (aabb.size.z if tall else aabb.size.y) * scale * 0.5
		middle.y = _t.height_at(Vector2(middle.x, middle.z)) + half
		xf = Transform3D(basis, middle - basis * aabb.get_center())
	if f.lit:
		node.multimesh.set_instance_transform(0, xf)
		_dark.append(node)   # it stays as its own node: the MultiMesh it came from glows
		return
	_put(f.ref, xf)
	node.visible = false
	_free.append(node)


func _split(src: MultiMesh, n: int, at: Transform3D, vel: Vector2) -> void:
	if _debris == null:
		_debris = MultiMesh.new()
		_debris.transform_format = MultiMesh.TRANSFORM_3D
		_debris.use_colors = true
		var box := BoxMesh.new()
		box.size = Vector3.ONE
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		box.material = mat
		_debris.mesh = box
		_debris.instance_count = int(_cfg.debris_max)
		for i in _debris.instance_count:
			_debris.set_instance_transform(i, Transform3D(HIDDEN, Vector3.ZERO))
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "Debris"
		mmi.multimesh = _debris
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)
	var aabb := src.mesh.get_aabb()
	var along := aabb.size.x >= aabb.size.z
	var piece := Vector3(aabb.size.x / n, aabb.size.y * 0.7, maxf(aabb.size.z, 0.08)) if along else Vector3(maxf(aabb.size.x, 0.08), aabb.size.y * 0.7, aabb.size.z / n)
	piece = Vector3(maxf(piece.x * 0.8, 0.08), maxf(piece.y, 0.08), maxf(piece.z * 0.8, 0.08))
	var colours: PackedColorArray = src.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
	for k in n:
		var off := (k + 0.5) / n - 0.5
		var local := aabb.get_center() + (Vector3(off * aabb.size.x, 0, 0) if along else Vector3(0, 0, off * aabb.size.z))
		var basis := at.basis.orthonormalized()
		var col: Color = colours[(k * 7919) % colours.size()] if not colours.is_empty() else Color(0.6, 0.45, 0.3)
		var slot := _debris_i
		_debris_i = (_debris_i + 1) % _debris.instance_count
		_pieces = _pieces.filter(func(p: Dictionary) -> bool: return p.i != slot)
		var p := {"i": slot, "pos": at * local, "basis": basis, "size": piece * at.basis.get_scale().x, "rest": false,
			"vel": Vector3(vel.x, 0.0, vel.y) * float(_cfg.carry) * _rng.randf_range(0.4, 1.0) + Vector3(_rng.randf_range(-1, 1), 1.0, _rng.randf_range(-1, 1)) * float(_cfg.up) * 0.7,
			"axis": Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1)).normalized()}
		_pieces.append(p)
		_debris.set_instance_color(slot, col)
		_debris.set_instance_transform(slot, Transform3D(basis * Basis.from_scale(p.size), p.pos))
	set_process(not _manual)


func _move_pieces(dt: float) -> void:
	for p: Dictionary in _pieces:
		if p.rest:
			continue
		p.vel.y -= float(_cfg.gravity) * dt
		p.pos += p.vel * dt
		p.basis = Basis(p.axis, float(_cfg.spin) * dt) * (p.basis as Basis)
		var ground := _t.height_at(Vector2(p.pos.x, p.pos.z))
		var flat: float = minf(p.size.x, p.size.z) * 0.5
		if p.pos.y <= ground + flat and p.vel.y < 0.0:
			p.pos.y = ground + flat
			p.vel = Vector3(p.vel.x, -p.vel.y * float(_cfg.bounce), p.vel.z) * float(_cfg.friction)
			if p.vel.length() < float(_cfg.rest_mps):
				p.rest = true
				# a plank ends lying on its flat side
				p.basis = Basis(Vector3.UP, _rng.randf() * TAU) * Basis(Vector3.RIGHT, PI * 0.5)
				p.pos.y = ground + minf(p.size.z, p.size.x) * 0.5
		_debris.set_instance_transform(p.i, Transform3D((p.basis as Basis) * Basis.from_scale(p.size), p.pos))


func _on_struck(id: int) -> void:
	var kit := _t.smacks.name_of(id)
	if kit == "tree" or kit.begins_with("tree_"):   # leaves fall, the tree stays
		var at := _t.smacks.position_of(id)
		_burst(Vector3(at.x, _t.smacks.height_of(id) + 3.0, at.y), Color.html(str(_cfg.leaf_colour)))


func _particles(amount: int, colour: Color, up: float, spread: float, life: float, quad: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.one_shot = true
	p.explosiveness = 0.9
	p.local_coords = false
	p.amount = amount
	p.lifetime = life
	p.direction = Vector3.UP
	p.spread = spread
	p.initial_velocity_min = up * 0.5
	p.initial_velocity_max = up
	p.gravity = Vector3(0, -float(_cfg.gravity) * 0.5, 0)
	var m := BoxMesh.new()
	m.size = Vector3.ONE * quad
	var mat := StandardMaterial3D.new()
	mat.albedo_color = colour
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.material = mat
	p.mesh = m
	add_child(p)
	return p


func _burst(at: Vector3, colour: Color) -> void:
	if _leaves.size() < 3:
		_leaves.append(_particles(int(_cfg.leaves), colour, 4.0, 70.0, 0.9, 0.14))
		_leaf_i = _leaves.size() - 1
	else:
		_leaf_i = (_leaf_i + 1) % _leaves.size()
	var p := _leaves[_leaf_i]
	((p.mesh as BoxMesh).material as StandardMaterial3D).albedo_color = colour
	p.position = at
	p.restart()
	p.emitting = true


## A broken hydrant: a jet of water from where it stood.
func _jet(at: Vector3) -> void:
	if _water == null:
		_water = _particles(48, Color.html(str(_cfg.water_colour)), 9.0, 8.0, 0.8, 0.12)
		_water.one_shot = false
		_water.explosiveness = 0.0
	_water.position = at
	_water.restart()
	_water.emitting = true
	var jet := _water
	get_tree().create_timer(float(_cfg.water_s), false).timeout.connect(func() -> void:
		if is_instance_valid(jet) and jet.position == at:
			jet.emitting = false)


## Everything back where it stood.
func restore() -> void:
	for key: Array in _moved:
		(key[0] as MultiMesh).set_instance_transform(key[1], _moved[key])
	_moved.clear()
	_now.clear()
	for f in _flying:
		(f.node as MultiMeshInstance3D).visible = false
		_free.append(f.node)
	_flying.clear()
	for node in _dark:
		node.visible = false
		_free.append(node)
	_dark.clear()
	_pieces.clear()
	if _debris != null:
		for i in _debris.instance_count:
			_debris.set_instance_transform(i, Transform3D(HIDDEN, Vector3.ZERO))
	for p in _leaves:
		p.emitting = false
	if _water != null:
		_water.emitting = false
	if _t.lamps != null:
		_t.lamps.darken(Vector2.INF)
	set_process(false)
