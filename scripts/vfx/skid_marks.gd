class_name SkidMarks
extends Node3D
## SYS-05 skid marks: a fixed POOL of flat quads reused oldest-first. Nothing is allocated while driving;
## the pool is only (re)built when the quality cap changes. Cap 0 (Low) = no marks at all.

var _pool: Array[MeshInstance3D] = []
var _next := 0
var _t := 0.0
var _mat: StandardMaterial3D
var _mesh: BoxMesh
var _cap := 0


func _init() -> void:
	_mesh = BoxMesh.new()
	_mesh.size = Vector3(1.0, 0.01, 1.0)
	_mat = StandardMaterial3D.new()
	_mat.albedo_color = Color(0.02, 0.02, 0.03, 0.75)
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED


## Pool size from the quality preset (perf.skid_max). Call again when the preset changes.
func set_cap(cap: int) -> void:
	if cap == _cap:
		return
	_cap = cap
	while _pool.size() > cap:
		_pool.pop_back().queue_free()
	while _pool.size() < cap:
		var mi := MeshInstance3D.new()
		mi.mesh = _mesh
		mi.material_override = _mat
		mi.visible = false
		add_child(mi)
		_pool.append(mi)
	_next = 0


func update(car: CarController, dt: float) -> void:
	if _cap == 0:
		return
	var v: Dictionary = Config.feedback.vfx.skid
	_t += dt
	if not car.model.drifting or car.model.speed() < float(v.min_speed_mps) or _t < float(v.interval_s):
		return
	var m := car.model
	var dir := m.vel.normalized()
	var length := m.speed() * _t * 1.15
	var right := Vector2(-dir.y, dir.x)
	var rear := m.pos - Vector2(sin(m.heading), -cos(m.heading)) * float(v.rear_offset_m)
	var side := 0.9
	for i in 2:
		var c: Vector2 = rear + right * side * (-1.0 + 2.0 * i)
		var mi := _pool[_next]
		_next = (_next + 1) % _cap
		mi.transform = Transform3D(Basis(Vector3.UP, atan2(dir.x, dir.y)) * Basis.from_scale(Vector3(float(v.width_m), 1.0, length)), Vector3(c.x, car.position.y + 0.1, c.y))
		mi.visible = true
	_t = 0.0


func clear() -> void:
	for mi in _pool:
		mi.visible = false
