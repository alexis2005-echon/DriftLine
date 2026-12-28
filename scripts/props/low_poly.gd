class_name LowPoly
extends RefCounted
## Low-poly parts (boxes, turned shapes, balls, rings) merged into one flat-shaded, vertex-coloured mesh, with a second
## unshaded surface for glowing parts. Used by the garage rooms (UI-23) and the driver character (UI-24). `base` places
## every part added after it; `rot` is in radians, X then Y then Z.

var base := Transform3D.IDENTITY
var _v := PackedVector3Array()      # lit
var _n := PackedVector3Array()
var _c := PackedColorArray()
var _gv := PackedVector3Array()     # glowing
var _gn := PackedVector3Array()
var _gc := PackedColorArray()


static func _at(pos: Vector3, rot: Vector3, scale: Vector3) -> Transform3D:
	return Transform3D(Basis.from_euler(rot, EULER_ORDER_XYZ) * Basis.from_scale(scale), pos)


func _tri(a: Vector3, b: Vector3, c: Vector3, col: Color, s: int) -> void:
	var n := (c - a).cross(b - a)
	if n.length_squared() < 1.0e-14:
		return
	n = n.normalized()
	if s == 1:
		_gv.append_array([a, b, c])
		_gn.append_array([n, n, n])
		_gc.append_array([col, col, col])
	else:
		_v.append_array([a, b, c])
		_n.append_array([n, n, n])
		_c.append_array([col, col, col])


## Corners clockwise as seen from the front.
func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color, glow := false) -> void:
	var s := 1 if glow else 0
	_tri(base * a, base * b, base * c, col, s)
	_tri(base * a, base * c, base * d, col, s)


func box(size: Vector3, pos: Vector3, col: Color, rot := Vector3.ZERO, glow := false) -> void:
	var t := base * _at(pos, rot, Vector3.ONE)
	var h := size * 0.5
	var s := 1 if glow else 0
	for ax in 3:
		for sg: float in [-1.0, 1.0]:
			var u := Vector3.ZERO
			var w := Vector3.ZERO
			var o := Vector3.ZERO
			o[ax] = h[ax] * sg
			u[(ax + 1) % 3] = h[(ax + 1) % 3]
			w[(ax + 2) % 3] = h[(ax + 2) % 3] * sg
			var a := t * (o - u - w)
			var b := t * (o - u + w)
			var c := t * (o + u + w)
			var d := t * (o + u - w)
			_tri(a, b, c, col, s)
			_tri(a, c, d, col, s)


## A profile of (radius, height) points, from the bottom up, turned round Y from `from` over `sweep`.
func turned(profile: PackedVector2Array, seg: int, pos: Vector3, col: Color, rot := Vector3.ZERO, scale := Vector3.ONE, glow := false, from := 0.0, sweep := TAU) -> void:
	var t := base * _at(pos, rot, scale)
	var s := 1 if glow else 0
	for k in seg:
		var a0 := from + sweep * k / seg
		var a1 := from + sweep * (k + 1) / seg
		var d0 := Vector3(sin(a0), 0, cos(a0))
		var d1 := Vector3(sin(a1), 0, cos(a1))
		for i in profile.size() - 1:
			var p := profile[i]
			var q := profile[i + 1]
			var a := t * (d0 * p.x + Vector3.UP * p.y)
			var b := t * (d1 * p.x + Vector3.UP * p.y)
			var c := t * (d1 * q.x + Vector3.UP * q.y)
			var d := t * (d0 * q.x + Vector3.UP * q.y)
			_tri(a, c, b, col, s)
			_tri(a, d, c, col, s)


## r0 = bottom radius, r1 = top radius.
func cyl(r0: float, r1: float, h: float, pos: Vector3, col: Color, seg := 12, rot := Vector3.ZERO, scale := Vector3.ONE, glow := false) -> void:
	turned(PackedVector2Array([Vector2(0, -h * 0.5), Vector2(r0, -h * 0.5), Vector2(r1, h * 0.5), Vector2(0, h * 0.5)]), seg, pos, col, rot, scale, glow)


## Part of a ball: `top` and `bottom` are angles from straight up.
func ball(r: float, pos: Vector3, col: Color, scale := Vector3.ONE, seg := 8, rings := 5, rot := Vector3.ZERO, top := 0.0, bottom := PI, from := 0.0, sweep := TAU) -> void:
	var p := PackedVector2Array()
	for i in rings + 1:
		var a := lerpf(bottom, top, float(i) / rings)
		p.append(Vector2(sin(a), cos(a)) * r)
	turned(p, seg, pos, col, rot, scale, false, from, sweep)


## A ring standing in the XY plane.
func ring(r: float, tube: float, pos: Vector3, col: Color, seg := 14, sides := 6, rot := Vector3.ZERO, glow := false) -> void:
	var t := base * _at(pos, rot, Vector3.ONE)
	var s := 1 if glow else 0
	var at := func(u: float, v: float) -> Vector3: return t * Vector3((r + tube * cos(v)) * cos(u), (r + tube * cos(v)) * sin(u), tube * sin(v))
	for i in seg:
		for k in sides:
			var u0 := TAU * i / seg
			var u1 := TAU * (i + 1) / seg
			var v0 := TAU * k / sides
			var v1 := TAU * (k + 1) / sides
			var a: Vector3 = at.call(u0, v0)
			var b: Vector3 = at.call(u1, v0)
			var c: Vector3 = at.call(u1, v1)
			var d: Vector3 = at.call(u0, v1)
			_tri(a, c, b, col, s)
			_tri(a, d, c, col, s)


func tris() -> int:
	return (_v.size() + _gv.size()) / 3


## The mesh with its materials set: surface 0 lit, surface 1 glowing (when there is any).
func instance(roughness := 0.85) -> MeshInstance3D:
	var m := ArrayMesh.new()
	for s in 2:
		if (_v if s == 0 else _gv).is_empty():
			continue
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = _v if s == 0 else _gv
		arr[Mesh.ARRAY_NORMAL] = _n if s == 0 else _gn
		arr[Mesh.ARRAY_COLOR] = _c if s == 0 else _gc
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.vertex_color_is_srgb = true
		mat.roughness = roughness
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		if s == 1:
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.surface_set_material(m.get_surface_count() - 1, mat)
	var mi := MeshInstance3D.new()
	mi.mesh = m
	return mi
