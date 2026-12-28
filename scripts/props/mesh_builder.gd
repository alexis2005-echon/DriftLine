class_name MeshBuilder
extends RefCounted
## Tiny low-poly mesh builder with vertex colours and baked ambient occlusion (ENV-02 furniture, ENV-03 prop kits).
## Primitives only: box, cylinder / cone, pyramid, flat quad. Every primitive counts its triangles in `tris`.
## Origin and pivot are the caller's: kits put y = 0 on the ground and face +Z.

var tris := 0
var _v := PackedVector3Array()
var _c := PackedColorArray()
var _material: StandardMaterial3D

const FLAT := "flat"


## One shared vertex-colour material (one material per kit).
static func material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 1.0
	return m


func _tri(a: Vector3, b: Vector3, c: Vector3, col: Color) -> void:
	_v.append(a)
	_v.append(b)
	_v.append(c)
	_c.append(col)
	_c.append(col)
	_c.append(col)
	tris += 1


func tri(a: Vector3, b: Vector3, c: Vector3, col: Color) -> void:
	_tri(a, b, c, col)


func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	_tri(a, b, c, col)
	_tri(a, c, d, col)


## A box turned about its own centre by `basis`.
func box_turned(center: Vector3, size: Vector3, col: Color, basis: Basis) -> void:
	var from := _v.size()
	box(Vector3.ZERO, size, col)
	for i in range(from, _v.size()):
		_v[i] = center + basis * _v[i]


## A ball of radius r, squashed to y_scale in height; `colours` go round it in equal sectors.
func ball(center: Vector3, r: float, y_scale: float, segments: int, rings: int, colours: Array[Color]) -> void:
	var at := func(seg: int, ring: int) -> Vector3:
		var lat := PI * (float(ring) / rings - 0.5)
		var lon := TAU * seg / segments
		return center + Vector3(cos(lat) * cos(lon), sin(lat) * y_scale, cos(lat) * sin(lon)) * r
	for i in segments:
		var col := colours[i * colours.size() / segments]
		for j in rings:
			var a: Vector3 = at.call(i, j)
			var b: Vector3 = at.call(i, j + 1)
			var c: Vector3 = at.call(i + 1, j + 1)
			var d: Vector3 = at.call(i + 1, j)
			if j + 1 < rings:
				_tri(a, b, c, col)
			if j > 0:
				_tri(a, c, d, col)


## Box centred at `center`. The bottom face is skipped (it sits on the ground) unless `bottom` is true.
func box(center: Vector3, size: Vector3, col: Color, bottom: bool = false) -> void:
	var h := size * 0.5
	var p := [
		center + Vector3(-h.x, -h.y, -h.z), center + Vector3(h.x, -h.y, -h.z), center + Vector3(h.x, h.y, -h.z), center + Vector3(-h.x, h.y, -h.z),
		center + Vector3(-h.x, -h.y, h.z), center + Vector3(h.x, -h.y, h.z), center + Vector3(h.x, h.y, h.z), center + Vector3(-h.x, h.y, h.z),
	]
	quad(p[4], p[5], p[6], p[7], col)   # front (+Z)
	quad(p[1], p[0], p[3], p[2], col)   # back
	quad(p[0], p[4], p[7], p[3], col)   # left
	quad(p[5], p[1], p[2], p[6], col)   # right
	quad(p[7], p[6], p[2], p[3], col)   # top
	if bottom:
		quad(p[0], p[1], p[5], p[4], col)


## Frustum from y0 (radius r0) to y0 + h (radius r1), centred on (x, z). r1 = 0 is a cone. The top cap is added when r1 > 0.
func prism(x: float, z: float, y0: float, h: float, r0: float, r1: float, sides: int, col: Color) -> void:
	for i in sides:
		var a0 := TAU * i / sides
		var a1 := TAU * (i + 1) / sides
		var b0 := Vector3(x + cos(a0) * r0, y0, z + sin(a0) * r0)
		var b1 := Vector3(x + cos(a1) * r0, y0, z + sin(a1) * r0)
		var t0 := Vector3(x + cos(a0) * r1, y0 + h, z + sin(a0) * r1)
		var t1 := Vector3(x + cos(a1) * r1, y0 + h, z + sin(a1) * r1)
		if r1 > 0.0001:
			quad(b0, t0, t1, b1, col)
			_tri(Vector3(x, y0 + h, z), t1, t0, col)
		else:
			_tri(b0, Vector3(x, y0 + h, z), b1, col)


## Four-sided pyramid (or roof) over a w x d base, apex at height h.
func pyramid(center: Vector3, w: float, d: float, h: float, col: Color) -> void:
	var hw := w * 0.5
	var hd := d * 0.5
	var a := center + Vector3(-hw, 0, -hd)
	var b := center + Vector3(hw, 0, -hd)
	var c := center + Vector3(hw, 0, hd)
	var e := center + Vector3(-hw, 0, hd)
	var t := center + Vector3(0, h, 0)
	_tri(a, b, t, col)
	_tri(b, c, t, col)
	_tri(c, e, t, col)
	_tri(e, a, t, col)


## Prop material (ENV-03): vertex colours, with parts of alpha < 1 glowing by `glow` (lamps on at dusk and night).
static func prop_material(glow: float, family: int = 0) -> ShaderMaterial:
	return EnvMaterials.prop(glow, family)


## Finished mesh. AO: vertices near the ground darken by up to ao_strength (baked, no light needed at run time).
func commit(ao_strength: float = 0.35, flat: bool = false) -> ArrayMesh:
	var top := 0.001
	for v in _v:
		top = maxf(top, v.y)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	if flat:
		st.set_smooth_group(-1)   # hard edges, as modelled (GLB kits)
	for i in _v.size():
		var k := clampf(_v[i].y / top, 0.0, 1.0)
		var c := _c[i]
		var f := 1.0 - ao_strength * (1.0 - k)
		st.set_color(Color(c.r * f, c.g * f, c.b * f, c.a))
		st.add_vertex(_v[i])
	st.generate_normals()
	return st.commit()


## Bounding height of everything added (m).
func height() -> float:
	var top := 0.0
	for v in _v:
		top = maxf(top, v.y)
	return top
