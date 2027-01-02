class_name CarKit
extends RefCounted
## CAR-03 placeholder model generator: a shared kit of parts (lofted body, greenhouse, wheels,
## arches, lights, optional wing) driven by one parameter set per body base
## (data/car_models.json). Flat shaded, vertex coloured, a few hundred triangles per car.
## Car forward is -Z, ground is y = 0.

const TIRE := Color(0.03, 0.03, 0.035)   # darker tyres (ENV-07)
const RIM := Color(0.62, 0.64, 0.68)
const GLASS := Color(0.10, 0.13, 0.18)
const DARK := Color(0.05, 0.05, 0.06)
const HEADLIGHT := Color(0.98, 0.95, 0.75)

var _st := SurfaceTool.new()


## Returns a Node3D with meta: tail_mat (brake-light material), length, width, tris, plus the rig (set_rig).
static func build(base: Dictionary, body_color: Color, vis_scale: float = 1.0, stripe: Color = Color(0, 0, 0, 0)) -> Node3D:
	var kit := CarKit.new()
	return kit._build(base, body_color, vis_scale, stripe)


## ENV-12: the parts that move. `body` carries everything that rolls with it; wheel_r is in the root's own units.
static func set_rig(root: Node3D, body: Node3D, front: Array, rear: Node3D, wheel_r: float) -> void:
	root.set_meta("body", body)
	root.set_meta("front_wheels", front)
	root.set_meta("rear_wheels", rear)
	root.set_meta("wheel_r", wheel_r)


static func triangle_count(root: Node) -> int:
	var n := 0
	for ch in root.find_children("*", "MeshInstance3D", true, false):
		if (ch as MeshInstance3D).mesh:
			var mesh := (ch as MeshInstance3D).mesh
			for s in mesh.get_surface_count():
				var arr := mesh.surface_get_arrays(s)
				var idx: Variant = arr[Mesh.ARRAY_INDEX]
				if idx != null and (idx as PackedInt32Array).size() > 0:
					n += (idx as PackedInt32Array).size() / 3
				else:
					n += (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	return n


func _tri(a: Vector3, b: Vector3, c: Vector3, col: Color) -> void:
	for v: Vector3 in [a, b, c]:
		_st.set_color(col)
		_st.add_vertex(v)


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	_tri(a, b, c, col)
	_tri(b, d, c, col)


func _fan(center: Vector3, ring: PackedVector3Array, col: Color) -> void:
	for i in ring.size():
		_tri(center, ring[i], ring[(i + 1) % ring.size()], col)


func _loft(rings: Array, color_fn: Callable) -> void:
	for s in rings.size() - 1:
		var r0: PackedVector3Array = rings[s]
		var r1: PackedVector3Array = rings[s + 1]
		for e in r0.size():
			var e2 := (e + 1) % r0.size()
			_quad(r0[e], r0[e2], r1[e], r1[e2], color_fn.call(s, e))


func _box(center: Vector3, size: Vector3, col: Color) -> void:
	var h := size * 0.5
	var p := func(x: float, y: float, z: float) -> Vector3: return center + Vector3(x * h.x, y * h.y, z * h.z)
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
	m.roughness = 0.28          # glossy paint highlight (ENV-07)
	m.metallic_specular = 0.65
	return m


func _hull_ring(z: float, hw: float, y_bot: float, y_top: float) -> PackedVector3Array:
	var y_low := lerpf(y_bot, y_top, 0.30)
	var y_belt := lerpf(y_bot, y_top, 0.68)
	return PackedVector3Array([
		Vector3(-hw * 0.92, y_bot, z), Vector3(hw * 0.92, y_bot, z),
		Vector3(hw * 0.99, y_low, z), Vector3(hw, y_belt, z),
		Vector3(hw * 0.85, y_top, z), Vector3(-hw * 0.85, y_top, z),
		Vector3(-hw, y_belt, z), Vector3(-hw * 0.99, y_low, z)])


func _build(b: Dictionary, body: Color, vis_scale: float, stripe: Color = Color(0, 0, 0, 0)) -> Node3D:
	var L := float(b.length)
	var hw := float(b.width) * 0.5
	var y0 := float(b.clearance)
	var nose_h := float(b.nose_h)
	var hood_h := float(b.hood_h)
	var deck_h := float(b.deck_h)
	var roof_h := float(b.roof_h)
	var cf := float(b.cabin_front) * L
	var cb := float(b.cabin_back) * L
	var wr := float(b.wheel_r)
	var ww := float(b.wheel_w)
	var belly := body.darkened(0.55)
	var lights := SurfaceTool.new()

	_st.begin(Mesh.PRIMITIVE_TRIANGLES)

	# --- lofted hull (tapered nose, rounded-ish shoulders) ----------------------
	var stations := [
		[-0.50 * L, hw * 0.66, nose_h - 0.10],
		[-0.465 * L, hw * 0.92, lerpf(nose_h, hood_h, 0.55)],
		[-0.36 * L, hw, hood_h],
		[cf, hw, hood_h],
		[cb, hw, deck_h],
		[0.46 * L, hw * 0.97, deck_h],
		[0.50 * L, hw * 0.86, deck_h - 0.07],
	]
	var hull: Array = []
	for s in stations:
		hull.append(_hull_ring(s[0], s[1], y0, maxf(s[2], y0 + 0.25)))
	_loft(hull, func(_s: int, e: int) -> Color: return belly if e == 0 else (body if e != 1 and e != 5 else body.darkened(0.12)))
	var cap_f: PackedVector3Array = hull[0]
	var cap_r: PackedVector3Array = hull[hull.size() - 1]
	_fan(Vector3(0, (y0 + nose_h) * 0.5, -0.50 * L), cap_f, body.darkened(0.2))
	_fan(Vector3(0, (y0 + deck_h) * 0.5, 0.50 * L), cap_r, body.darkened(0.2))

	# --- greenhouse ----------------------------------------------------------------
	var rf := float(b.roof_front) * L
	var rb := float(b.roof_back) * L
	var base_f := hood_h - 0.02
	var base_b := deck_h - 0.02
	var cw_b := hw * 0.86
	var cw_t := hw * 0.64
	var cab_rings: Array = [
		_cab_ring(cf, cw_b, cw_b, base_f, base_f),
		_cab_ring(rf, cw_b, cw_t, lerpf(base_f, base_b, 0.25), roof_h),
		_cab_ring(rb, cw_b, cw_t, lerpf(base_f, base_b, 0.7), roof_h),
		_cab_ring(cb, cw_b, cw_b, base_b, base_b),
	]
	_loft(cab_rings, func(s: int, e: int) -> Color:
		if e == 0:
			return DARK
		if e == 2:
			return body.lightened(0.05) if s == 1 else GLASS
		return GLASS)

	# --- livery stripe (garage paint): a flat centre strip over hood, roof and boot lid -----------------
	if stripe.a > 0.0:
		var sw := hw * 0.14
		var yh0 := lerpf(nose_h, hood_h, 0.55) + 0.02
		var yh1 := hood_h + 0.02
		_quad(Vector3(-sw, yh0, -0.455 * L), Vector3(sw, yh0, -0.455 * L), Vector3(-sw, yh1, cf), Vector3(sw, yh1, cf), stripe)
		_quad(Vector3(-sw, roof_h + 0.012, rf), Vector3(sw, roof_h + 0.012, rf), Vector3(-sw, roof_h + 0.012, rb), Vector3(sw, roof_h + 0.012, rb), stripe)
		_quad(Vector3(-sw, deck_h + 0.015, cb), Vector3(sw, deck_h + 0.015, cb), Vector3(-sw, deck_h + 0.015, 0.47 * L), Vector3(sw, deck_h + 0.015, 0.47 * L), stripe)

	# --- dark arch discs (the wheels are their own meshes, below) -------------------
	for fz in [-0.31, 0.31]:
		for sx in [-1.0, 1.0]:
			_arch(Vector3(sx * (hw + 0.012), wr, fz * L), sx, wr * 1.22)

	# --- grille, wing, rear wing struts (headlights are their own controllable mesh below) ---
	_quad(Vector3(-hw * 0.45, y0 + 0.08, -0.5 * L - 0.005), Vector3(hw * 0.45, y0 + 0.08, -0.5 * L - 0.005),
		Vector3(-hw * 0.45, nose_h - 0.12, -0.5 * L - 0.005), Vector3(hw * 0.45, nose_h - 0.12, -0.5 * L - 0.005), DARK)
	if int(b.spoiler) == 1:
		_box(Vector3(0, deck_h + 0.42, 0.455 * L), Vector3(hw * 1.8, 0.05, 0.42), body.darkened(0.35))
		for sx in [-0.55, 0.55]:
			_box(Vector3(sx * hw, deck_h + 0.2, 0.455 * L), Vector3(0.07, 0.4, 0.16), DARK)

	_st.generate_normals()
	var mesh := _st.commit()
	var root := Node3D.new()
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _mat()
	mi.name = "Body"
	root.add_child(mi)

	# --- wheels: two front ones about their own axle, the rear pair as one mesh (ENV-12) ------
	var wheel_x := hw - ww * 0.5 + 0.03
	var fl := _wheel_node("Wheel_FL", mi.material_override, Vector3(-wheel_x, wr, -0.31 * L), [[0.0, -1.0]], wr, ww)
	var fr := _wheel_node("Wheel_FR", mi.material_override, Vector3(wheel_x, wr, -0.31 * L), [[0.0, 1.0]], wr, ww)
	var rear := _wheel_node("Wheels_R", mi.material_override, Vector3(0, wr, 0.31 * L), [[-wheel_x, -1.0], [wheel_x, 1.0]], wr, ww)
	for w: MeshInstance3D in [fl, fr, rear]:
		root.add_child(w)
	set_rig(root, mi, [fl, fr], rear, wr)

	# --- tail lights as their own emissive mesh (brake lights) -------------------------
	lights.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ztl: float = 0.475 * L
	var ytl: float = deck_h - 0.035
	for sx in [-1.0, 1.0]:
		var a := Vector3(sx * hw * 0.50, ytl, ztl - 0.12)
		var c := Vector3(sx * hw * 0.84, ytl, ztl - 0.12)
		var d := Vector3(sx * hw * 0.50, ytl - 0.02, ztl + 0.2)
		var e := Vector3(sx * hw * 0.84, ytl - 0.02, ztl + 0.2)
		for v: Vector3 in [a, c, d, c, e, d]:
			lights.add_vertex(v)
	lights.generate_normals()
	var tail_mat := StandardMaterial3D.new()
	tail_mat.albedo_color = Color(0.5, 0.0, 0.0)
	tail_mat.emission_enabled = true
	tail_mat.emission = Color(1.0, 0.1, 0.05)
	tail_mat.emission_energy_multiplier = 0.4
	tail_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var lmi := MeshInstance3D.new()
	lmi.mesh = lights.commit()
	lmi.material_override = tail_mat
	mi.add_child(lmi)

	# --- head lights as their own controllable mesh ------------------------------------
	var hst := SurfaceTool.new()
	hst.begin(Mesh.PRIMITIVE_TRIANGLES)
	var zf: float = -0.455 * L
	var yt: float = lerpf(nose_h, hood_h, 0.55) + 0.012
	var head_lamps: Array[Vector3] = []
	for sx in [-1.0, 1.0]:
		var a := Vector3(sx * hw * 0.52, yt, zf - 0.22)
		var c := Vector3(sx * hw * 0.84, yt, zf - 0.22)
		var d := Vector3(sx * hw * 0.52, yt + 0.03, zf + 0.12)
		var e := Vector3(sx * hw * 0.84, yt + 0.03, zf + 0.12)
		for v: Vector3 in [a, c, d, c, e, d]:
			hst.add_vertex(v)
		head_lamps.append(Vector3(sx * hw * 0.68, yt + 0.015, zf - 0.18) * vis_scale)
	hst.generate_normals()
	var head_mat := CarGlb.make_head_material()
	var hmi := MeshInstance3D.new()
	hmi.name = "HeadLamps"
	hmi.mesh = hst.commit()
	hmi.material_override = head_mat
	mi.add_child(hmi)

	root.scale = Vector3.ONE * vis_scale
	root.set_meta("tail_mat", tail_mat)
	root.set_meta("head_mat", head_mat)
	root.set_meta("head_lamps", head_lamps)
	root.set_meta("length", L * vis_scale)
	root.set_meta("width", float(b.width) * vis_scale)
	root.set_meta("roof_y", roof_h * vis_scale)
	root.set_meta("tris", triangle_count(root))
	return root


## `wheels` = [x offset from the node, side] each.
func _wheel_node(node_name: String, mat: Material, at: Vector3, wheels: Array, r: float, w: float) -> MeshInstance3D:
	_st = SurfaceTool.new()
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for wh: Array in wheels:
		_wheel(Vector3(wh[0], 0.0, 0.0), wh[1], r, w)
	_st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = _st.commit()
	mi.material_override = mat
	mi.position = at
	return mi


func _cab_ring(z: float, hw_b: float, hw_t: float, y_b: float, y_t: float) -> PackedVector3Array:
	return PackedVector3Array([Vector3(-hw_b, y_b, z), Vector3(hw_b, y_b, z), Vector3(hw_t, y_t, z), Vector3(-hw_t, y_t, z)])


func _wheel(c: Vector3, side: float, r: float, w: float) -> void:
	var n := 14
	var out_x := c.x + side * w * 0.5
	var in_x := c.x - side * w * 0.5
	var ring_o := PackedVector3Array()
	var ring_i := PackedVector3Array()
	var rim_o := PackedVector3Array()
	for i in n:
		var a := TAU * i / n
		var dy := cos(a)
		var dz := sin(a)
		ring_o.append(Vector3(out_x, c.y + dy * r, c.z + dz * r))
		ring_i.append(Vector3(in_x, c.y + dy * r, c.z + dz * r))
		rim_o.append(Vector3(out_x + side * 0.01, c.y + dy * r * 0.62, c.z + dz * r * 0.62))
	for i in n:
		var j := (i + 1) % n
		_quad(ring_o[i], ring_o[j], ring_i[i], ring_i[j], TIRE)       # tread
		_quad(ring_o[i], ring_o[j], rim_o[i] - Vector3(side * 0.01, 0, 0), rim_o[j] - Vector3(side * 0.01, 0, 0), TIRE)  # sidewall
	_fan(Vector3(out_x + side * 0.01, c.y, c.z), rim_o, RIM)


func _arch(c: Vector3, side: float, r: float) -> void:
	var n := 14
	var ring := PackedVector3Array()
	for i in n:
		var a := TAU * i / n
		ring.append(Vector3(c.x, c.y + cos(a) * r, c.z + sin(a) * r))
	_fan(c, ring, DARK)
