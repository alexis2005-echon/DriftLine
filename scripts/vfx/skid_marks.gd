class_name SkidMarks
extends Node3D
## SYS-05 skid marks, ENV-02 persistence: ONE MultiMesh ring buffer (one draw call), oldest mark replaced first.
## Nothing is allocated while driving; the buffer is only rebuilt when the quality cap changes. Cap 0 (Low) = none.
## High keeps the marks for the whole lap (perf.skid_persist -> skid_persist_max instances); Medium recycles a short ring.

var _mmi: MultiMeshInstance3D
var _mm: MultiMesh
var _next := 0
var _filled := 0
var _since := {}   # car -> seconds since its last mark: several cars can share one buffer
var _mat: StandardMaterial3D
var _cap := 0
var last_length := 0.0   # metres covered by the newest drift mark


func _init() -> void:
	_mat = StandardMaterial3D.new()
	_mat.albedo_color = Color(0.02, 0.02, 0.03, 0.75)
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED


## Pool size from the quality preset: the long lap buffer when skid_persist is on, else skid_max.
static func cap_for(perf: Dictionary) -> int:
	if bool(perf.get("skid_persist", false)):
		return int(perf.get("skid_persist_max", perf.get("skid_max", 0)))
	return int(perf.get("skid_max", 0))


## Number of marks currently shown.
func marks() -> int:
	return _filled


## Pool size from the quality preset. Call again when the preset changes.
func set_cap(cap: int) -> void:
	if cap == _cap:
		return
	_cap = cap
	_next = 0
	_filled = 0
	_since.clear()
	if _mmi != null:
		_mmi.queue_free()
		_mmi = null
		_mm = null
	if cap <= 0:
		return
	var box := BoxMesh.new()
	box.size = Vector3(1.0, 0.01, 1.0)
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.mesh = box
	_mm.instance_count = cap
	_mm.visible_instance_count = 0
	_mm.custom_aabb = AABB(Vector3(-4000, -200, -4000), Vector3(8000, 600, 8000))
	_mmi = MultiMeshInstance3D.new()
	_mmi.multimesh = _mm
	_mmi.material_override = _mat
	_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mmi)


## Starts a fresh lap: forget the marks.
func clear() -> void:
	_next = 0
	_filled = 0
	_since.clear()
	if _mm != null:
		_mm.visible_instance_count = 0


## Paint-scrape mark where two cars touched (ENV-07, optional in the plan): one short dark streak along the contact.
func scrape(pos: Vector2, y: float, dir: Vector2) -> void:
	if _cap == 0 or _mm == null:
		return
	var d := dir.normalized() if dir.length() > 0.01 else Vector2.UP
	_mm.set_instance_transform(_next, Transform3D(Basis(Vector3.UP, atan2(d.x, d.y)) * Basis.from_scale(Vector3(0.45, 1.0, 2.6)), Vector3(pos.x, y + 0.03, pos.y)))
	_next = (_next + 1) % _cap
	_filled = mini(_filled + 1, _cap)
	_mm.visible_instance_count = _filled


func update(car: CarController, dt: float) -> void:
	if _cap == 0:
		return
	var v: Dictionary = Config.feedback.vfx.skid
	# capped, so the first mark of a drift does not stretch back to the one before it
	var since := minf(float(_since.get(car, 0.0)) + dt, float(v.interval_s) + dt)
	_since[car] = since
	var fx := DriftScorer.fx_strength(car.model.slip_deg(), car.model.drifting, Config.feedback.vfx.drift_fx)
	if car.sim.air.airborne or fx <= 0.0 or car.model.speed() < float(v.min_speed_mps) or since < float(v.interval_s):
		return
	var m := car.model
	var dir := m.vel.normalized()
	var length := m.speed() * since * 1.15
	last_length = length
	var right := Vector2(-dir.y, dir.x)
	var rear := m.pos - Vector2(sin(m.heading), -cos(m.heading)) * float(v.rear_offset_m)
	var side := 0.9
	for i in 2:
		var c: Vector2 = rear + right * side * (-1.0 + 2.0 * i)
		# lying on the slope, a little above the road under the rear wheels
		var tilt := car.rotation.x
		var y := car.position.y - tan(tilt) * float(v.rear_offset_m) + 0.03
		_mm.set_instance_transform(_next, Transform3D(Basis(Vector3.UP, atan2(dir.x, dir.y)) * Basis(Vector3.RIGHT, -tilt) * Basis.from_scale(Vector3(float(v.width_m) * fx, 1.0, length)), Vector3(c.x, y, c.y)))
		_next = (_next + 1) % _cap
		_filled = mini(_filled + 1, _cap)
	_mm.visible_instance_count = _filled
	_since[car] = 0.0
