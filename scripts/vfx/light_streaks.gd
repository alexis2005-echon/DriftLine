class_name LightStreaks
extends MeshInstance3D
## ENV-14: red ribbons behind the tail lamps of braking cars. One mesh for every car, so one draw call. Shorter than
## max_m, fading along their length, gone fade_s after the brake is let go. Numbers: data/feedback.json -> streaks.

const POINTS := 14

var cars := 0                     # how many cars (from the front of the list) leave streaks; 0 = off
var _cfg: Dictionary = {}
var _trail := {}                  # car -> [left points, right points, strength]
var _mat := StandardMaterial3D.new()
var _mesh := ArrayMesh.new()


func _init() -> void:
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat.vertex_color_use_as_albedo = true
	_mat.disable_fog = true
	_mat.disable_receive_shadows = true
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-5000, -500, -5000), Vector3(10000, 2000, 10000))
	mesh = _mesh


func configure(cfg: Dictionary, quality: String) -> void:
	_cfg = cfg
	cars = int(cfg.get("cars", {}).get(quality, 3))
	visible = cars > 0


func clear() -> void:
	_trail.clear()
	_mesh.clear_surfaces()


## list: the player first, then the others; the nearest cars after the player are used. night 0..1.
func tick(list: Array[CarController], night: float, dt: float) -> void:
	if cars <= 0 or dt <= 0.0:
		return
	var use := list
	if list.size() > cars:
		var me := list[0]
		use = list.slice(1)
		use.sort_custom(func(a: CarController, b: CarController) -> bool:
			return a.model.pos.distance_squared_to(me.model.pos) < b.model.pos.distance_squared_to(me.model.pos))
		use = use.slice(0, cars - 1)
		use.push_front(me)
	for c in _trail.keys():
		if not is_instance_valid(c) or not c in use:
			_trail.erase(c)
	var v := PackedVector3Array()
	var col := PackedColorArray()
	var peak := lerpf(float(_cfg.get("day", 0.4)), 1.0, night)
	for c in use:
		if not _trail.has(c):
			_trail[c] = [PackedVector3Array(), PackedVector3Array(), 0.0]
		var t: Array = _trail[c]
		t[2] = move_toward(float(t[2]), 1.0 if c.sim.braking and c.model.speed() > 5.0 else 0.0, dt / (0.08 if c.sim.braking else float(_cfg.get("fade_s", 0.4))))
		for k in 2:
			var pts: PackedVector3Array = t[k]
			var at := c.tail_lamp(k)
			if not pts.is_empty() and pts[0].distance_to(at) > 6.0:
				pts.clear()   # a respawn
			pts.insert(0, at)
			if pts.size() > POINTS:
				pts.resize(POINTS)
			t[k] = pts
			if t[2] > 0.01:
				_ribbon(v, col, pts, float(t[2]) * peak)
	_mesh.clear_surfaces()
	if v.is_empty():
		return
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_COLOR] = col
	_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_mesh.surface_set_material(0, _mat)


## Two crossed strips (upright and flat), so the ribbon reads from any camera height.
func _ribbon(v: PackedVector3Array, col: PackedColorArray, pts: PackedVector3Array, a: float) -> void:
	var longest := float(_cfg.get("max_m", 6.5))
	var half := float(_cfg.get("width_m", 0.2)) * 0.5
	var run := 0.0
	for i in pts.size() - 1:
		var p := pts[i]
		var q := pts[i + 1]
		var step := p.distance_to(q)
		var f0 := maxf(1.0 - run / longest, 0.0)
		run += step
		var f1 := maxf(1.0 - run / longest, 0.0)
		if f0 <= 0.0 or step < 0.001:
			break
		var flat := (q - p).cross(Vector3.UP).normalized()
		var c0 := Color(1.0, 0.13, 0.06, a * f0 * f0)
		var c1 := Color(1.0, 0.13, 0.06, a * f1 * f1)
		for w: Vector3 in [Vector3.UP, flat]:
			var w0 := w * half * (0.25 + 0.75 * f0)
			var w1 := w * half * (0.25 + 0.75 * f1)
			v.append_array(PackedVector3Array([p + w0, p - w0, q - w1, p + w0, q - w1, q + w1]))
			col.append_array(PackedColorArray([c0, c0, c1, c0, c1, c1]))
