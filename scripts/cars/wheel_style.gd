class_name WheelStyle
extends RefCounted
## Big Rework page 8: the chosen rim and the look of the tyres on a car's wheels (data/wheels.json). Looks only. The new
## triangles go into the wheel's own surface as vertex colours, so a styled car costs no extra draw call.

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
	if rim == 0 and (tyre == "" or tyre == "slick"):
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
	for i: int in (arr[Mesh.ARRAY_INDEX] as PackedInt32Array):
		st.set_normal(normals[i])
		st.set_color(colors[i])
		st.add_vertex(verts[i])
	for side: float in sides:
		var face := box.end.x if side > 0.0 else box.position.x
		if tyre == "wall":
			_ring(st, mid, face + side * 0.004, side, radius * 0.76, radius * 0.9, Color.html(str(config().wall_color)))
		elif tyre == "chunky":
			_tread(st, mid, face, side, radius)
		if rim > 0:
			_rim(st, mid, face + side * 0.008, side, radius * float(config().rim_radius), config().rims[rim], color_i)
	st.index()
	return st.commit()


static func _rim(st: SurfaceTool, mid: Vector3, x: float, side: float, r: float, design: Dictionary, color_i: int) -> void:
	var colors: Array = config().colors
	var col := Color.html(str(colors[clampi(color_i, 0, colors.size() - 1)].color))
	var dark := Color(0.05, 0.05, 0.06)
	_ring(st, mid, x, side, 0.0, r, dark)
	_ring(st, mid, x + side * 0.004, side, r * 0.84, r, col)
	if design.has("holes"):
		_ring(st, mid, x + side * 0.004, side, 0.0, r * 0.84, col)
		for k in int(design.holes):
			var at := _point(mid, x + side * 0.007, r * 0.58, TAU * k / float(design.holes))
			_ring(st, at, at.x, side, 0.0, r * 0.11, dark)
	else:
		var s: Array = design.spokes
		var pairs: Array = [-float(s[4]) * 0.5, float(s[4]) * 0.5] if float(s[4]) != 0.0 else [0.0]
		for k in int(s[0]):
			var base := TAU * k / float(s[0])
			for p: float in pairs:
				var turn := signf(p) if float(s[3]) != 0.0 else 0.0
				var a0 := base + deg_to_rad(p * (1.0 if float(s[3]) == 0.0 else 0.0))
				var a1 := a0 + deg_to_rad(float(s[3]) * turn)
				_spoke(st, mid, x + side * 0.006, side, r * 0.12, r * 0.88, a0, a1, r * float(s[1]), r * float(s[2]), col)
	_ring(st, mid, x + side * 0.009, side, 0.0, r * 0.18, col)


## Blocks standing off the tread, over the outer part of the tyre.
static func _tread(st: SurfaceTool, mid: Vector3, face: float, side: float, radius: float) -> void:
	var col := Color.html(str(config().tread_color))
	var n := int(config().tread_blocks)
	var inner := face - side * 0.12
	var outer := face + side * 0.012
	for k in n:
		var a := TAU * k / n
		var b := a + TAU / n * 0.55
		var p0 := _point(mid, inner, radius * 1.05, a)
		var p1 := _point(mid, outer, radius * 1.05, a)
		var p2 := _point(mid, outer, radius * 1.05, b)
		var p3 := _point(mid, inner, radius * 1.05, b)
		var up := (p1 - Vector3(outer, mid.y, mid.z)).normalized()
		_quad(st, p0, p1, p2, p3, up, col)
		_quad(st, p1, _point(mid, outer, radius * 0.9, a), _point(mid, outer, radius * 0.9, b), p2, Vector3(side, 0, 0), col)


## A point on the wheel's face: `radius` from the axle at angle a, in the plane at x.
static func _point(mid: Vector3, x: float, radius: float, a: float) -> Vector3:
	return Vector3(x, mid.y + cos(a) * radius, mid.z + sin(a) * radius)


static func _ring(st: SurfaceTool, mid: Vector3, x: float, side: float, r0: float, r1: float, col: Color) -> void:
	for k in 16:
		var a := TAU * k / 16.0
		var b := TAU * (k + 1) / 16.0
		_quad(st, _point(mid, x, r0, a), _point(mid, x, r1, a), _point(mid, x, r1, b), _point(mid, x, r0, b), Vector3(side, 0, 0), col)


static func _spoke(st: SurfaceTool, mid: Vector3, x: float, side: float, r0: float, r1: float, a0: float, a1: float, w0: float, w1: float, col: Color) -> void:
	var h0 := w0 * 0.5 / maxf(r0 + w0, 0.01)
	var h1 := w1 * 0.5 / maxf(r1, 0.01)
	_quad(st, _point(mid, x, r0, a0 - h0), _point(mid, x, r1, a1 - h1), _point(mid, x, r1, a1 + h1), _point(mid, x, r0, a0 + h0), Vector3(side, 0, 0), col)


static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, normal: Vector3, col: Color) -> void:
	for v: Vector3 in [a, b, c, a, c, d]:
		st.set_normal(normal)
		st.set_color(col)
		st.add_vertex(v)
