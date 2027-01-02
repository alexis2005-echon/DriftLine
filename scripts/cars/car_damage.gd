class_name CarDamage
extends RefCounted
## The dents, scratches and broken glass of one car (data/damage.json), in the manner of GTA IV and V: a hit pushes the
## body in where it landed, buckles the metal round it, and hits on one spot add up. Looks only; health.json decides what a
## crash does to the driving. The mesh is never rebuilt: the shaders bend it (car_dents.gdshaderinc), so a crash costs no
## frame time. Every hit is logged with its time, so a replay shows each dent from the moment it happened.

const MAX := 8
const SHADER := "res://assets/shaders/vehicle_dents.gdshader"
const TEXTURE := "res://assets/textures/car_damage.png"
const LOG_MAX := 64

static var clock := 0.0          # race time now (RaceRecording.begin)
static var kept := {}            # car id -> log: what the player's car looked like after its last race, this session
static var _config := {}

var hits: Array[Dictionary] = []  # {t, x, z (towards what was hit, in the car's frame: right, ahead), mps}
var dents: Array[Dictionary] = [] # {at, push, width, raw}
var _half := Vector2(0.9, 2.1)    # half width and length of the body, model units
var _high := 1.3
var _mats: Array[ShaderMaterial] = []
var _lazy: Array[MeshInstance3D] = []   # decals share one material until the car is hit
var _tail: ShaderMaterial
var _first := 0                   # hits that were there before the race
var _shown := -1                  # how many hits of the log are on the car (replay)
var _seen_clock := 0.0
var started := false


static func config() -> Dictionary:
	if _config.is_empty():
		_config = JsonData.load_file("res://data/damage.json")
	return _config


## Takes hold of a built car (CarModels or VehicleModels). Call after CarFar.fit, which reads the original materials.
func fit(root: Node3D) -> void:
	var s := maxf(root.scale.x, 0.01)
	_half = Vector2(float(root.get_meta("width", 1.8)), float(root.get_meta("length", 4.4))) * 0.5 / s
	_high = float(root.get_meta("roof_y", 1.35)) / s
	var tail: Variant = root.get_meta("tail_mat", null)
	var bars: Array = root.get_meta("bar", [])
	var wheels: Array = (root.get_meta("front_wheels", []) as Array).duplicate()
	if root.has_meta("rear_wheels") and root.get_meta("rear_wheels") != null:
		wheels.append(root.get_meta("rear_wheels"))
	var wheel_mat := {}   # body trim and wheels share a material; wheels must stay round
	var made := {}
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi.name == &"Far" or mi.mesh == null:
			continue
		if mi.name == &"Decals":
			_lazy.append(mi)
			continue
		var wheel := mi in wheels
		for k in range(-1, mi.mesh.get_surface_count()):
			var mat: Material = mi.material_override if k < 0 else mi.get_surface_override_material(k)
			if mat == null:
				continue
			var new: Material = null
			if wheel:
				if mat is ShaderMaterial and _dents_in(mat):
					if not wheel_mat.has(mat):
						wheel_mat[mat] = mat.duplicate()
					new = wheel_mat[mat]
			elif mat is ShaderMaterial and _dents_in(mat):
				made[mat] = mat
			elif mat is StandardMaterial3D and not mat in bars and (mat as StandardMaterial3D).transparency == BaseMaterial3D.TRANSPARENCY_DISABLED:
				if not made.has(mat):
					made[mat] = _stand_in(mat)
				new = made[mat]
				if mat == tail:
					_tail = new
			if new == null:
				continue
			if k < 0:
				mi.material_override = new
			else:
				mi.set_surface_override_material(k, new)
	for m: ShaderMaterial in made.values():
		_mats.append(m)
		m.set_shader_parameter("damage_tex", load(TEXTURE))


static func _dents_in(mat: Material) -> bool:
	var sh := (mat as ShaderMaterial).shader
	return sh != null and sh.code.contains("car_dents.gdshaderinc")


static func _stand_in(from: StandardMaterial3D) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(SHADER)
	m.set_shader_parameter("tint", from.albedo_color)
	m.set_shader_parameter("from_vertices", from.vertex_color_use_as_albedo)
	m.set_shader_parameter("rough", from.roughness)
	m.set_shader_parameter("rim_light", from.rim if from.rim_enabled else 0.0)
	if from.emission_enabled:
		m.set_shader_parameter("glow", from.emission)
		m.set_shader_parameter("power", from.emission_energy_multiplier)
	m.next_pass = from.next_pass
	return m


## The tail lamps' brightness: their own material is only the record of it once this car can dent.
func glow(energy: float) -> void:
	if _tail != null:
		_tail.set_shader_parameter("power", energy)


## A crash. towards: where the other thing was, in the car's frame (x right, y ahead). mps: the speed it took.
func hit(towards: Vector2, mps: float) -> void:
	if mps < float(config().min_mps) or towards.length_squared() < 0.0001:
		return
	var d := towards.normalized()
	if not hits.is_empty() and hits.size() > _first:
		var last := hits[-1]
		var apart := maxf(absf(clock - float(last.t)), float(Engine.get_physics_frames() - int(last.get("frame", 0))) / Engine.physics_ticks_per_second)
		if apart < float(config().again_s) and Vector2(last.x, last.z).dot(d) > 0.3:
			if mps <= float(last.mps):
				return
			hits.pop_back()   # the same crash, told better
	hits.append({"t": clock, "x": d.x, "z": d.y, "mps": mps, "frame": Engine.get_physics_frames()})
	if hits.size() > LOG_MAX:
		hits.remove_at(0)
		_first = maxi(_first - 1, 0)
	_rebuild(hits.size())


## A car that comes to the race damaged: as it was left, or (from a save) with as much damage as its health says.
func start(car_id: int, lost: float) -> void:
	started = true
	if lost <= 0.0:
		return
	hits = look_for(car_id, lost)
	_first = hits.size()
	_rebuild(_first)


## Sound again: repaired, or a fresh start.
func clear() -> void:
	hits = []
	_first = 0
	_rebuild(0)


## Every tick of a race: when the clock jumps back the race was started again, and its dents are gone.
func watch() -> void:
	if clock < _seen_clock - 0.5 and hits.size() > _first:
		hits = hits.slice(0, _first)
		_rebuild(_first)
	_seen_clock = clock


## Replay: the car as it was at time t.
func show_at(t: float) -> void:
	var n := _first
	while n < hits.size() and float(hits[n].t) <= t:
		n += 1
	if n != _shown:
		_rebuild(n)


static func look_for(car_id: int, lost: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if lost <= 0.0:
		return out
	if kept.has(car_id):
		out.assign((kept[car_id] as Array).duplicate(true))
		return out
	var rng := RandomNumberGenerator.new()
	rng.seed = car_id * 7919 + 13
	for i in clampi(ceili(lost / float(config().kept)), 1, MAX):
		var a := rng.randf_range(-0.9, 0.9) + (PI if rng.randf() < 0.3 else 0.0)   # mostly the front, some the rear
		out.append({"t": -1.0, "x": sin(a), "z": cos(a), "mps": rng.randf_range(5.0, 11.0) + lost * 0.08})
	return out


## Damage on a car in a menu.
static func dress(root: Node3D, car_id: int, lost: float) -> void:
	if lost <= 0.0:
		return
	var d := CarDamage.new()
	d.fit(root)
	d.start(car_id, lost)


func _rebuild(n: int) -> void:
	_shown = n
	dents = []
	for i in n:
		_add(hits[i], i)
	_send()


func _add(h: Dictionary, i: int) -> void:
	var c := config()
	var mps := float(h.mps)
	var hard := clampf((mps - float(c.dent_mps)) / (float(c.full_mps) - float(c.dent_mps)), 0.0, 1.0)
	var d := Vector2(h.x, h.z)
	# the face that was hit is the one the blow points at most; how far along it, from the angle. Each hit lands a little
	# differently, and the same way every time
	var side := absf(d.x) > absf(d.y)
	var drift := fposmod(sin(float(i) * 12.9898 + mps * 7.233 + d.x * 3.1) * 43758.5453, 1.0) * 2.0 - 1.0
	var p := Vector2.ZERO
	if side:
		p = Vector2(signf(d.x) * _half.x, clampf(d.y / absf(d.x) + drift * 0.25, -0.95, 0.95) * _half.y)
	else:
		p = Vector2(clampf(d.x / absf(d.y) + drift * 0.35, -0.9, 0.9) * _half.x, signf(d.y) * _half.y)
	var deep := 0.012 if mps < float(c.dent_mps) else lerpf(float(c.depth_m[0]), float(c.depth_m[1]), sqrt(hard)) * (float(c.side_share) if side else 1.0)
	var width := float(c.scratch_width_m) if mps < float(c.dent_mps) else lerpf(float(c.width_m[0]), float(c.width_m[1]), hard)
	var raw := clampf(0.38 + hard * 0.75, 0.0, 1.0)
	# forward is -Z in the model
	var at := Vector3(p.x, clampf(_high * 0.42, 0.4, 0.95) + drift * 0.06, -p.y)
	var into := Vector3(-d.x, -0.12, d.y).normalized() * deep
	for o: Dictionary in dents:
		if (o.at as Vector3).distance_to(at) < float(c.merge_m):
			var sum: Vector3 = o.push + into
			o.push = sum.limit_length(float(c.deepest_m) * (float(c.side_share) if side else 1.0))
			o.width = maxf(o.width, width)
			o.raw = minf(maxf(o.raw, raw) + 0.12, 1.0)
			return
	if dents.size() >= MAX:   # no room: the lightest goes
		var least := 0
		for k in dents.size():
			if (dents[k].push as Vector3).length() < (dents[least].push as Vector3).length():
				least = k
		if (dents[least].push as Vector3).length() > deep:
			return
		dents.remove_at(least)
	dents.append({"at": at, "push": into, "width": width, "raw": raw})


func _send() -> void:
	var at := PackedVector4Array()
	var push := PackedVector4Array()
	at.resize(MAX)
	push.resize(MAX)
	for i in dents.size():
		var o := dents[i]
		at[i] = Vector4(o.at.x, o.at.y, o.at.z, o.width)
		push[i] = Vector4(o.push.x, o.push.y, o.push.z, o.raw)
	if not dents.is_empty():
		for mi in _lazy:
			if is_instance_valid(mi) and mi.material_override is ShaderMaterial and _dents_in(mi.material_override):
				mi.material_override = mi.material_override.duplicate()
				_mats.append(mi.material_override)
			elif is_instance_valid(mi) and mi.mesh != null:
				var own := mi.get_active_material(0)
				if own is ShaderMaterial and _dents_in(own):
					var copy := own.duplicate() as ShaderMaterial
					mi.material_override = copy
					_mats.append(copy)
		_lazy.clear()
	for m in _mats:
		m.set_shader_parameter("dent_count", dents.size())
		m.set_shader_parameter("dent_at", at)
		m.set_shader_parameter("dent_push", push)
