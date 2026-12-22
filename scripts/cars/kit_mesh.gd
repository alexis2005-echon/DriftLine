class_name KitMesh
extends RefCounted
## PCU-05 placeholder body-kit meshes. One generator for all 5 body bases: every part is placed from the
## body base parameters (length, width, clearance, hood/deck/roof heights, wheel radius), i.e. attachment
## points, so a kit fits any body. Cosmetic only. Output is added next to the car hull (car forward = -Z).

const CHROME := Color(0.86, 0.88, 0.93)
const DARK := Color(0.07, 0.07, 0.08)
const NEON := {"street": Color(0.2, 0.8, 1.0), "track": Color(0.7, 0.8, 1.0), "rally": Color(1.0, 0.6, 0.1), "showboat": Color(1.0, 0.15, 0.8)}
const ACCENT := {"street": Color(0.25, 0.65, 0.9), "track": Color(0.92, 0.92, 0.96), "rally": Color(0.95, 0.6, 0.15), "showboat": Color(0.9, 0.25, 0.7)}

var _st := SurfaceTool.new()


## Returns a Node3D holding the kit's mesh(es).
static func build(slot: String, family: String, base: Dictionary, body: Color) -> Node3D:
	var k := KitMesh.new()
	return k._build(slot, family, base, body)


func _tri(a: Vector3, b: Vector3, c: Vector3, col: Color) -> void:
	for v: Vector3 in [a, b, c]:
		_st.set_color(col)
		_st.add_vertex(v)


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	_tri(a, b, c, col)
	_tri(b, d, c, col)


## `shear` is the rise in y per metre of z, so hood parts can follow a sloping GLB hood.
func _box(center: Vector3, size: Vector3, col: Color, shear: float = 0.0) -> void:
	var h := size * 0.5
	var p := func(x: float, y: float, z: float) -> Vector3: return center + Vector3(x * h.x, y * h.y + z * h.z * shear, z * h.z)
	_quad(p.call(-1, 1, -1), p.call(1, 1, -1), p.call(-1, 1, 1), p.call(1, 1, 1), col)
	_quad(p.call(-1, -1, -1), p.call(1, -1, -1), p.call(-1, -1, 1), p.call(1, -1, 1), col)
	_quad(p.call(-1, -1, -1), p.call(-1, 1, -1), p.call(-1, -1, 1), p.call(-1, 1, 1), col)
	_quad(p.call(1, -1, -1), p.call(1, 1, -1), p.call(1, -1, 1), p.call(1, 1, 1), col)
	_quad(p.call(-1, -1, -1), p.call(1, -1, -1), p.call(-1, 1, -1), p.call(1, 1, -1), col)
	_quad(p.call(-1, -1, 1), p.call(1, -1, 1), p.call(-1, 1, 1), p.call(1, 1, 1), col)


func _mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.6
	return m


func _build(slot: String, fam: String, b: Dictionary, body: Color) -> Node3D:
	var L := float(b.length)
	var hw := float(b.width) * 0.5
	var y0 := float(b.clearance)
	var hood := float(b.hood_h)
	var slope := float(b.get("hood_slope", 0.0))   # measured on GLB cars, flat on the placeholder
	var deck := float(b.deck_h)
	var roof := float(b.roof_h)
	var wr := float(b.wheel_r)
	var zf := float(b.get("axle_front", -0.31 * L))
	var zr := float(b.get("axle_rear", 0.31 * L))
	var acc: Color = ACCENT[fam]
	var root := Node3D.new()
	var emissive := slot == "neon"
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	match slot:
		"front_bumper":
			match fam:
				"street":
					_box(Vector3(0, y0 + 0.08, -L * 0.5 - 0.04), Vector3(hw * 1.8, 0.08, 0.25), DARK)
				"track":
					_box(Vector3(0, y0 + 0.04, -L * 0.5 - 0.22), Vector3(hw * 2.0, 0.05, 0.6), DARK)
					for sx in [-1.0, 1.0]:
						_box(Vector3(sx * hw * 0.95, y0 + 0.22, -L * 0.5 + 0.15), Vector3(0.04, 0.26, 0.34), acc)
				"rally":
					_box(Vector3(0, y0 + 0.15, -L * 0.5 - 0.02), Vector3(hw * 1.4, 0.3, 0.12), Color(0.3, 0.3, 0.32))
					for sx in [-1.0, 1.0]:
						_box(Vector3(sx * hw * 0.5, hood + slope * (-L * 0.5 + 0.55 - (-0.36 * L + float(b.cabin_front) * L) * 0.5), -L * 0.5 + 0.55), Vector3(0.34, 0.18, 0.16), Color(1.0, 0.9, 0.5))
				_:
					_box(Vector3(0, y0 + 0.2, -L * 0.5 - 0.1), Vector3(hw * 2.04, 0.36, 0.3), CHROME)
					_box(Vector3(0, y0 + 0.42, -L * 0.5 - 0.1), Vector3(hw * 2.04, 0.05, 0.3), acc)
		"rear_bumper":
			match fam:
				"street":
					_box(Vector3(0, y0 + 0.1, L * 0.5 + 0.04), Vector3(hw * 1.6, 0.12, 0.2), DARK)
				"track":
					_box(Vector3(0, y0 + 0.1, L * 0.5 + 0.05), Vector3(hw * 1.8, 0.14, 0.3), DARK)
					for sx in [-1.0, 1.0]:
						_box(Vector3(sx * hw * 0.9, y0 + 0.28, L * 0.5 - 0.05), Vector3(0.04, 0.24, 0.3), acc)
				"rally":
					_box(Vector3(0, y0 + 0.24, L * 0.5 + 0.06), Vector3(hw * 1.9, 0.34, 0.15), Color(0.3, 0.3, 0.32))
					_box(Vector3(hw * 0.55, y0 + 0.2, L * 0.5 + 0.2), Vector3(0.1, 0.1, 0.12), Color(0.9, 0.15, 0.1))
				_:
					_box(Vector3(0, y0 + 0.26, L * 0.5 + 0.1), Vector3(hw * 2.04, 0.4, 0.26), CHROME)
					for sx in [-1.0, 1.0]:
						_box(Vector3(sx * hw * 0.5, y0 + 0.14, L * 0.5 + 0.3), Vector3(0.16, 0.16, 0.2), Color(0.6, 0.62, 0.66))
		"side_skirts":
			for sx in [-1.0, 1.0]:
				var x: float = sx * (hw + 0.02)
				match fam:
					"street":
						_box(Vector3(x, y0 + 0.1, 0), Vector3(0.06, 0.12, L * 0.34), DARK)
					"track":
						_box(Vector3(x, y0 + 0.1, 0), Vector3(0.07, 0.13, L * 0.34), DARK)
						for i in 3:
							_box(Vector3(x + sx * 0.05, y0 + 0.17, (i - 1) * L * 0.09), Vector3(0.04, 0.12, 0.14), acc)
					"rally":
						for wz in [zf, zr]:
							_box(Vector3(x, wr * 0.7, wz + wr * 1.35), Vector3(0.04, wr * 0.9, 0.3), DARK)
					_:
						_box(Vector3(x, y0 + 0.13, 0), Vector3(0.12, 0.2, L * 0.36), CHROME)
		"wide_body":
			var depth := {"street": 0.12, "track": 0.18, "rally": 0.15, "showboat": 0.3}[fam] as float
			var col: Color = body.darkened(0.12) if fam != "showboat" else body.lightened(0.15)
			for sx in [-1.0, 1.0]:
				for wz in [zf, zr]:
					_box(Vector3(sx * (hw + depth * 0.5), wr * 2.0 + 0.04, wz), Vector3(depth, 0.14, wr * 2.9), col)
					for e in [-1.0, 1.0]:
						_box(Vector3(sx * (hw + depth * 0.5), wr * 1.1, wz + e * wr * 1.4), Vector3(depth, wr * 1.9, 0.1), col)
		"spoiler":
			match fam:
				"street":
					_box(Vector3(0, deck + 0.06, L * 0.455), Vector3(hw * 1.6, 0.06, 0.3), body.darkened(0.2))
				"track":
					_box(Vector3(0, deck + 0.55, L * 0.46), Vector3(hw * 1.9, 0.06, 0.45), acc)
					for sx in [-0.6, 0.6]:
						_box(Vector3(sx * hw, deck + 0.28, L * 0.46), Vector3(0.06, 0.5, 0.14), DARK)
					for sx in [-1.0, 1.0]:
						_box(Vector3(sx * hw * 0.95, deck + 0.55, L * 0.46), Vector3(0.04, 0.2, 0.5), DARK)
				"rally":
					_box(Vector3(0, roof - 0.02, float(b.roof_back) * L + 0.1), Vector3(hw * 1.2, 0.05, 0.25), DARK)
				_:
					_box(Vector3(0, deck + 0.95, L * 0.47), Vector3(hw * 2.3, 0.08, 0.7), acc)
					for sx in [-0.55, 0.55]:
						_box(Vector3(sx * hw, deck + 0.48, L * 0.47), Vector3(0.1, 0.95, 0.2), CHROME)
					for sx in [-1.0, 1.0]:
						_box(Vector3(sx * hw * 1.15, deck + 0.95, L * 0.47), Vector3(0.05, 0.32, 0.72), CHROME)
		"hood_roof":
			var hood_z := (-0.36 * L + float(b.cabin_front) * L) * 0.5
			var roof_z := (float(b.roof_front) + float(b.roof_back)) * 0.5 * L
			match fam:
				"street":
					_box(Vector3(0, hood + 0.02, hood_z), Vector3(hw * 0.6, 0.03, 0.5), DARK, slope)
				"track":
					for sx in [-1.0, 1.0]:
						_box(Vector3(sx * hw * 0.35, hood + 0.02, hood_z), Vector3(hw * 0.3, 0.03, 0.5), DARK, slope)
					_box(Vector3(0, roof + 0.1, roof_z), Vector3(0.04, 0.2, L * 0.2), acc)
				"rally":
					_box(Vector3(0, roof + 0.12, roof_z), Vector3(0.46, 0.2, 0.5), DARK)
					_box(Vector3(0, roof + 0.1, float(b.roof_front) * L + 0.1), Vector3(hw * 1.2, 0.14, 0.16), DARK)
					for i in 4:
						_box(Vector3((i - 1.5) * hw * 0.28, roof + 0.12, float(b.roof_front) * L + 0.02), Vector3(0.16, 0.16, 0.1), Color(1.0, 0.92, 0.55))
				_:
					for sx in [-1.0, 1.0]:
						_box(Vector3(sx * hw * 0.22, hood + 0.025, hood_z), Vector3(0.1, 0.02, L * 0.3), CHROME, slope)
						_box(Vector3(sx * hw * 0.22, roof + 0.025, roof_z), Vector3(0.1, 0.02, L * 0.2), CHROME)
		"neon":
			var c: Color = NEON[fam]
			var y := y0 - 0.04
			for sx in [-1.0, 1.0]:
				_box(Vector3(sx * (hw + 0.06), y, 0), Vector3(0.1, 0.03, L * 0.82), c)
			_box(Vector3(0, y, -L * 0.5 - 0.06), Vector3(hw * 2.0, 0.03, 0.1), c)
			_box(Vector3(0, y, L * 0.5 + 0.06), Vector3(hw * 2.0, 0.03, 0.1), c)
			if fam == "showboat":
				_box(Vector3(0, y, 0), Vector3(hw * 1.6, 0.03, L * 0.5), c)
	_st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = _st.commit()
	if emissive:
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.emission_enabled = true
		m.emission = NEON[fam]
		m.emission_energy_multiplier = 2.5
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		mi.material_override = m
	else:
		mi.material_override = _mat()
	root.add_child(mi)
	return root
