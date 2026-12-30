class_name WheelStyle
extends RefCounted
## Concave 3D rims & 4 distinct tire profiles (data/wheels.json). Looks only.
## All geometry goes into the wheel's single surface with vertex colors (RGB + COLOR.a material class ID
## for car_trim.gdshader: 0.08 rubber tire, 0.24 rotor/dark hub, 0.56 alloy rim, 0.72 chrome lug/lip).

static var _config: Dictionary = {}


static func config() -> Dictionary:
	if _config.is_empty():
		_config = JsonData.load_file("res://data/wheels.json")
	return _config


## look: {rim: index, color: index, tyre: tyre type}. Does nothing for a car without a wheel rig or a factory look.
static func apply(root: Node3D, look: Dictionary) -> void:
	if not root.has_meta("front_wheels"):
		return
	var rim := clampi(int(look.get("rim", 0)), 0, (config().rims as Array).size() - 1)
	var tyre := str(config().tyre_looks.get(str(look.get("tyre", "")), ""))
	if rim == 0 and tyre == "":
		return
	for w: MeshInstance3D in root.get_meta("front_wheels"):
		w.mesh = _styled(w.mesh, rim, int(look.get("color", 0)), tyre, [signf(w.position.x)])
	var rear := root.get_meta("rear_wheels") as MeshInstance3D
	if rear != null:
		rear.mesh = _styled(rear.mesh, rim, int(look.get("color", 0)), tyre, [-1.0, 1.0])


static func _styled(mesh: Mesh, rim: int, color_i: int, tyre: String, sides: Array) -> ArrayMesh:
	var box := mesh.get_aabb()
	var radius := box.size.y * 0.5
	var mid := Vector3(0.0, box.position.y + radius, box.position.z + box.size.z * 0.5)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var arr := mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var colors: PackedColorArray = arr[Mesh.ARRAY_COLOR]
	var index: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	for t in range(0, index.size(), 3):
		# a picked rim takes the factory rim and hub out; only the rubber (class below 0.155) stays
		if rim > 0 and colors[index[t]].a > 0.155:
			continue
		for i: int in [index[t], index[t + 1], index[t + 2]]:
			st.set_normal(normals[i])
			st.set_color(colors[i])
			st.add_vertex(verts[i])
	for side: float in sides:
		# the tyre of this side: its outer and inner face and the radius of its hole
		var lo := INF
		var hi := -INF
		var hole := INF
		for i in verts.size():
			if colors[i].a > 0.155 or (sides.size() > 1 and signf(verts[i].x) != side):
				continue
			lo = minf(lo, verts[i].x)
			hi = maxf(hi, verts[i].x)
			hole = minf(hole, Vector2(verts[i].y - mid.y, verts[i].z - mid.z).length())
		if lo == INF:
			lo = box.position.x
			hi = box.end.x
			hole = radius * float(config().rim_radius)
		var face := hi if side > 0.0 else lo
		var wall := radius - hole   # the side wall of the tyre
		# 4 distinct tire profiles
		if tyre == "wall":   # drift: stretched sidewall + cyan/teal rim-guard band
			_ring_cls(st, mid, face + side * 0.004, side, hole + wall * 0.45, hole + wall * 0.75, Color.html(str(config().wall_color)), 0.24)
		elif tyre == "chunky":   # offroad: raised tread blocks across the whole tread
			_tread(st, mid, face, lo if side > 0.0 else hi, side, radius)
		elif tyre == "slick":   # sport: two white arcs on the side wall
			for k: int in [0, 1, 2, 3, 8, 9, 10, 11]:
				var a := TAU * k / 16.0
				var b := TAU * (k + 1) / 16.0
				var x := face + side * 0.003
				_quad_cls(st, _point(mid, x, hole + wall * 0.35, a), _point(mid, x, hole + wall * 0.62, a),
					_point(mid, x, hole + wall * 0.62, b), _point(mid, x, hole + wall * 0.35, b), Vector3(side, 0, 0), Color(0.9, 0.92, 0.95), 0.24)
		if rim > 0:
			_rim_3d(st, mid, face + side * 0.006, side, maxf(radius * float(config().rim_radius), hole + 0.004), config().rims[rim], color_i)
	st.index()
	return st.commit()


static func _rim_3d(st: SurfaceTool, mid: Vector3, x_lip: float, side: float, r: float, design: Dictionary, color_i: int) -> void:
	var colors: Array = config().colors
	var col := Color.html(str(colors[clampi(color_i, 0, colors.size() - 1)].color))
	var dark := Color(0.06, 0.062, 0.07)
	var rotor_col := Color(0.32, 0.34, 0.37)
	var caliper_col := Color(0.82, 0.14, 0.12)
	var dish_depth := r * 0.20
	var x_bowl := x_lip - side * dish_depth
	var x_rotor := x_lip - side * (dish_depth + 0.024)

	# Dark inner wheel barrel back & brake rotor disc
	_ring_cls(st, mid, x_rotor - side * 0.01, side, 0.0, r * 0.88, dark, 0.24)
	_ring_cls(st, mid, x_rotor, side, r * 0.22, r * 0.68, rotor_col, 0.56)
	# Painted brake caliper tucked behind spokes (upper-rear arc)
	for k: int in [2, 3, 4]:
		var a: float = TAU * float(k) / 16.0
		var b: float = TAU * float(k + 1) / 16.0
		_quad_cls(st,
			_point(mid, x_rotor + side * 0.014, r * 0.42, a),
			_point(mid, x_rotor + side * 0.014, r * 0.72, a),
			_point(mid, x_rotor + side * 0.014, r * 0.72, b),
			_point(mid, x_rotor + side * 0.014, r * 0.42, b),
			Vector3(side, 0, 0), caliper_col, 0.24)

	# Concave angled outer rim barrel lip (outer edge -> inner seat)
	var r_lip_in := r * 0.84
	for k in 16:
		var a := TAU * k / 16.0
		var b := TAU * (k + 1) / 16.0
		var p0 := _point(mid, x_lip, r, a)
		var p1 := _point(mid, x_lip, r, b)
		var p2 := _point(mid, x_lip - side * dish_depth * 0.55, r_lip_in, b)
		var p3 := _point(mid, x_lip - side * dish_depth * 0.55, r_lip_in, a)
		var n := ((p1 - p0).cross(p3 - p0)).normalized()
		if n.x * side < 0.0:
			n = -n
		_quad_cls(st, p0, p1, p2, p3, n, col.lightened(0.08), 0.72)

	# Outer rim lip face
	_ring_cls(st, mid, x_lip + side * 0.002, side, r * 0.90, r, col.lightened(0.12), 0.72)

	if design.has("holes"):
		_ring_cls(st, mid, x_lip - side * dish_depth * 0.42, side, 0.0, r_lip_in, col, 0.56)
		for k in int(design.holes):
			var at := _point(mid, x_lip - side * (dish_depth * 0.42 - 0.004), r * 0.56, TAU * k / float(design.holes))
			_ring_cls(st, at, at.x, side, 0.0, r * 0.11, dark, 0.24)
	else:
		var s: Array = design.spokes
		var pairs: Array = [-float(s[4]) * 0.5, float(s[4]) * 0.5] if float(s[4]) != 0.0 else [0.0]
		for k in int(s[0]):
			var base := TAU * k / float(s[0])
			for p: float in pairs:
				var turn := signf(p) if float(s[3]) != 0.0 else 0.0
				var a0 := base + deg_to_rad(p * (1.0 if float(s[3]) == 0.0 else 0.0))
				var a1 := a0 + deg_to_rad(float(s[3]) * turn)
				_spoke_concave(st, mid, x_bowl + side * 0.008, x_lip - side * 0.008, side, r * 0.16, r * 0.87, a0, a1, r * float(s[1]), r * float(s[2]), col)

	# Recessed hub cap & subtle chrome lug ring
	_ring_cls(st, mid, x_bowl + side * 0.012, side, 0.0, r * 0.20, col.darkened(0.12), 0.56)
	_ring_cls(st, mid, x_bowl + side * 0.016, side, r * 0.08, r * 0.14, Color(0.84, 0.86, 0.90), 0.72)


## Blocks standing off the tread, from one face of the tyre to the other.
static func _tread(st: SurfaceTool, mid: Vector3, face: float, back: float, side: float, radius: float) -> void:
	var col := Color.html(str(config().tread_color))
	var n := int(config().tread_blocks)
	var inner := back - side * 0.005
	var outer := face + side * 0.015
	for k in n:
		var a := TAU * k / n
		var b := a + TAU / n * 0.55
		var p0 := _point(mid, inner, radius * 1.055, a)
		var p1 := _point(mid, outer, radius * 1.055, a)
		var p2 := _point(mid, outer, radius * 1.055, b)
		var p3 := _point(mid, inner, radius * 1.055, b)
		var up := (p1 - Vector3(outer, mid.y, mid.z)).normalized()
		_quad_cls(st, p0, p1, p2, p3, up, col, 0.08)
		_quad_cls(st, p1, _point(mid, outer, radius * 0.90, a), _point(mid, outer, radius * 0.90, b), p2, Vector3(side, 0, 0), col, 0.08)


static func _point(mid: Vector3, x: float, radius: float, a: float) -> Vector3:
	return Vector3(x, mid.y + cos(a) * radius, mid.z + sin(a) * radius)


static func _ring_cls(st: SurfaceTool, mid: Vector3, x: float, side: float, r0: float, r1: float, col: Color, cls_a: float) -> void:
	for k in 16:
		var a := TAU * k / 16.0
		var b := TAU * (k + 1) / 16.0
		_quad_cls(st, _point(mid, x, r0, a), _point(mid, x, r1, a), _point(mid, x, r1, b), _point(mid, x, r0, b), Vector3(side, 0, 0), col, cls_a)


static func _spoke_concave(st: SurfaceTool, mid: Vector3, x0: float, x1: float, side: float, r0: float, r1: float, a0: float, a1: float, w0: float, w1: float, col: Color) -> void:
	var h0 := w0 * 0.5 / maxf(r0 + w0, 0.01)
	var h1 := w1 * 0.5 / maxf(r1, 0.01)
	var p0 := _point(mid, x0, r0, a0 - h0)
	var p1 := _point(mid, x1, r1, a1 - h1)
	var p2 := _point(mid, x1, r1, a1 + h1)
	var p3 := _point(mid, x0, r0, a0 + h0)
	var slope := ((p1 - p0).cross(p3 - p0)).normalized()
	var n := Vector3(side, 0, 0).lerp(slope if slope.x * side >= 0.0 else -slope, 0.35).normalized()
	_quad_cls(st, p0, p1, p2, p3, n, col, 0.56)


static func _quad_cls(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, normal: Vector3, col: Color, cls_a: float) -> void:
	var vc := Color(col.r, col.g, col.b, cls_a)
	# front faces are clockwise seen from where the normal points, whichever side of the car asked
	if (c - a).cross(b - d).dot(normal) < 0.0:
		var swap := b
		b = d
		d = swap
	for v: Vector3 in [a, b, c, a, c, d]:
		st.set_normal(normal)
		st.set_color(vc)
		st.add_vertex(v)
