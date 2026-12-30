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


## Triangular gable roof (ridge along X, sloped planes along +/-Z, gable ends on +/-X). Optional Y rotation in radians. 6 tris.
func gable(center: Vector3, w: float, d: float, h: float, col: Color, end_col: Color, ry: float = 0.0) -> void:
	var hw := w * 0.5
	var hd := d * 0.5
	var from := _v.size()
	var l0 := Vector3(-hw, 0, -hd)
	var l1 := Vector3(-hw, 0, hd)
	var lt := Vector3(-hw, h, 0)
	var r0 := Vector3(hw, 0, -hd)
	var r1 := Vector3(hw, 0, hd)
	var rt := Vector3(hw, h, 0)
	quad(l1, r1, rt, lt, col)
	quad(r0, l0, lt, rt, col.darkened(0.08))
	_tri(l0, l1, lt, end_col)
	_tri(r1, r0, rt, end_col)
	var basis := Basis(Vector3.UP, ry) if absf(ry) > 0.0001 else Basis.IDENTITY
	for i in range(from, _v.size()):
		_v[i] = center + basis * _v[i]


## Four-slope gambrel barn roof (ridge along X). Optional Y rotation in radians. 16 tris.
func gambrel(center: Vector3, w: float, d: float, h: float, col: Color, end_col: Color, ry: float = 0.0) -> void:
	var hw := w * 0.5
	var hd := d * 0.5
	var knee_z := hd * 0.58
	var knee_y := h * 0.62
	var from := _v.size()
	var p := [
		Vector3(-hw, 0, -hd), Vector3(-hw, knee_y, -knee_z), Vector3(-hw, h, 0), Vector3(-hw, knee_y, knee_z), Vector3(-hw, 0, hd),
		Vector3(hw, 0, -hd), Vector3(hw, knee_y, -knee_z), Vector3(hw, h, 0), Vector3(hw, knee_y, knee_z), Vector3(hw, 0, hd),
	]
	quad(p[4], p[9], p[8], p[3], col.darkened(0.08))
	quad(p[3], p[8], p[7], p[2], col)
	quad(p[2], p[7], p[6], p[1], col.darkened(0.04))
	quad(p[1], p[6], p[5], p[0], col.darkened(0.12))
	_tri(p[0], p[1], p[4], end_col)
	_tri(p[1], p[3], p[4], end_col)
	_tri(p[1], p[2], p[3], end_col)
	_tri(p[5], p[9], p[6], end_col)
	_tri(p[6], p[9], p[8], end_col)
	_tri(p[6], p[8], p[7], end_col)
	var basis := Basis(Vector3.UP, ry) if absf(ry) > 0.0001 else Basis.IDENTITY
	for i in range(from, _v.size()):
		_v[i] = center + basis * _v[i]


## Faceted low-poly foliage clump (5-sided dome with deterministic jitter, darker underside, sunlit crown). 15 tris.
func clump(center: Vector3, r: float, y_scale: float, col_lo: Color, col_hi: Color, seed_val: int = 0) -> void:
	var sides := 5
	var h := float(seed_val) * 1.37
	var top := center + Vector3(sin(h) * r * 0.07, r * y_scale * 0.90, cos(h * 1.3) * r * 0.07)
	var lo_ring: Array[Vector3] = []
	var hi_ring: Array[Vector3] = []
	for i in sides:
		var a := TAU * i / sides + 0.16 * sin(h + i * 2.1)
		var jr := r * (0.88 + 0.18 * absf(sin(h * 1.7 + i * 3.1)))
		lo_ring.append(center + Vector3(cos(a) * jr, -r * y_scale * 0.35, sin(a) * jr))
		var a2 := a + TAU / (sides * 2.0)
		var jr2 := r * (0.60 + 0.14 * absf(cos(h * 1.3 + i * 2.9)))
		hi_ring.append(center + Vector3(cos(a2) * jr2, r * y_scale * 0.38 + 0.06 * r * y_scale * cos(h + i * 1.9), sin(a2) * jr2))
	for i in sides:
		var j := (i + 1) % sides
		quad(lo_ring[i], lo_ring[j], hi_ring[j], hi_ring[i], col_lo.lerp(col_hi, 0.35 if i % 2 == 0 else 0.18))
		_tri(hi_ring[i], hi_ring[j], top, col_hi)


## Chamfered Jersey barrier profile along X (flared foot, sloped waist, narrow top). 18–22 tris.
func jersey(center: Vector3, length: float, h: float, base_w: float, top_w: float, col: Color, stripe_col: Color = Color(0, 0, 0, 0)) -> void:
	var hl := length * 0.5
	var hb := base_w * 0.5
	var hm := lerpf(base_w, top_w, 0.58) * 0.5
	var ht := top_w * 0.5
	var y_foot := h * 0.22
	var y_waist := h * 0.42
	var p: Array[Vector3] = [
		center + Vector3(-hl, 0.0, -hb), center + Vector3(-hl, y_foot, -hb), center + Vector3(-hl, y_waist, -hm), center + Vector3(-hl, h, -ht),
		center + Vector3(-hl, h, ht), center + Vector3(-hl, y_waist, hm), center + Vector3(-hl, y_foot, hb), center + Vector3(-hl, 0.0, hb),
	]
	var dx := Vector3(length, 0.0, 0.0)
	var shades := [col.darkened(0.14), col.darkened(0.06), col, col.lightened(0.08), col, col.darkened(0.06), col.darkened(0.14)]
	for i in 7:
		quad(p[i], p[i] + dx, p[i + 1] + dx, p[i + 1], shades[i])
	# End caps (3 quads each simplified from 8-point profile)
	for side_off: Vector3 in [Vector3.ZERO, dx]:
		var flip := side_off.x > 0.0
		var c0 := p[0] + side_off
		var c1 := p[1] + side_off
		var c2 := p[2] + side_off
		var c3 := p[3] + side_off
		var c4 := p[4] + side_off
		var c5 := p[5] + side_off
		var c6 := p[6] + side_off
		var c7 := p[7] + side_off
		var ec := col.darkened(0.10)
		if flip:
			quad(c7, c6, c1, c0, ec)
			quad(c6, c5, c2, c1, ec)
			quad(c5, c4, c3, c2, ec)
		else:
			quad(c0, c1, c6, c7, ec)
			quad(c1, c2, c5, c6, ec)
			quad(c2, c3, c4, c5, ec)
	if stripe_col.a > 0.01:
		var sy0 := h * 0.68
		var sy1 := h * 0.90
		var sz0 := lerpf(hm, ht, (sy0 - y_waist) / maxf(h - y_waist, 0.01)) + 0.01
		var sz1 := lerpf(hm, ht, (sy1 - y_waist) / maxf(h - y_waist, 0.01)) + 0.01
		for sgn: float in [-1.0, 1.0]:
			quad(center + Vector3(-hl * 0.85, sy0, sgn * sz0), center + Vector3(hl * 0.85, sy0, sgn * sz0),
				center + Vector3(hl * 0.85, sy1, sgn * sz1), center + Vector3(-hl * 0.85, sy1, sgn * sz1), stripe_col)


## Hollow ring/tyre lying flat on XZ, base at center.y, height h. 6*sides tris (bottom hidden).
func ring(center: Vector3, r_outer: float, r_inner: float, h: float, sides: int, col: Color) -> void:
	for i in sides:
		var a0 := TAU * i / sides
		var a1 := TAU * (i + 1) / sides
		var c0 := cos(a0)
		var s0 := sin(a0)
		var c1 := cos(a1)
		var s1 := sin(a1)
		var ob0 := center + Vector3(c0 * r_outer, 0.0, s0 * r_outer)
		var ob1 := center + Vector3(c1 * r_outer, 0.0, s1 * r_outer)
		var ot0 := center + Vector3(c0 * r_outer, h, s0 * r_outer)
		var ot1 := center + Vector3(c1 * r_outer, h, s1 * r_outer)
		var ib0 := center + Vector3(c0 * r_inner, 0.0, s0 * r_inner)
		var ib1 := center + Vector3(c1 * r_inner, 0.0, s1 * r_inner)
		var it0 := center + Vector3(c0 * r_inner, h, s0 * r_inner)
		var it1 := center + Vector3(c1 * r_inner, h, s1 * r_inner)
		quad(ob0, ot0, ot1, ob1, col)
		quad(ib1, it1, it0, ib0, col.darkened(0.22))
		quad(ot0, it0, it1, ot1, col.lightened(0.08))


## A drooping leaf blade: out and up from `from` in the direction `yaw`, then down to a pointed tip. 3 tris.
func blade(from: Vector3, yaw: float, length: float, width: float, rise: float, droop: float, col: Color) -> void:
	var out := Vector3(sin(yaw), 0.0, cos(yaw))
	var side := Vector3(out.z, 0.0, -out.x) * width * 0.5
	var bend := from + out * length * 0.5 + Vector3.UP * rise
	quad(from - side * 0.5, from + side * 0.5, bend + side, bend - side, col)
	_tri(bend - side, bend + side, from + out * length + Vector3.UP * (rise - droop), col.lightened(0.10))


## Tapered 4-sided bar/branch prism from a to b with width w0 at a and w1 at b. 8 tris.
func bar(a: Vector3, b: Vector3, w0: float, w1: float, col: Color) -> void:
	var d := b - a
	var length := d.length()
	if length < 0.001:
		return
	var f := d / length
	var up_ref := Vector3.UP if absf(f.y) < 0.92 else Vector3.RIGHT
	var x := f.cross(up_ref).normalized()
	var y := x.cross(f).normalized()
	var c0 := [a + (x + y) * w0 * 0.5, a + (-x + y) * w0 * 0.5, a + (-x - y) * w0 * 0.5, a + (x - y) * w0 * 0.5]
	var c1 := [b + (x + y) * w1 * 0.5, b + (-x + y) * w1 * 0.5, b + (-x - y) * w1 * 0.5, b + (x - y) * w1 * 0.5]
	for k in 4:
		var n := (k + 1) % 4
		quad(c0[k], c0[n], c1[n], c1[k], col.lightened(0.06) if k == 0 else col)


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
