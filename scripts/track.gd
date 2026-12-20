class_name Track
extends Node3D
## Phase 1 placeholder track: closed Catmull-Rom spline sampled at uniform spacing,
## flat road + checker ground built from vertex-coloured quads (flat shaded, no textures).
## The same samples drive the auto-brake look-ahead (stand-in for the MAP-02 racing line).

const ROAD_Y := 0.05
const LINE_Y := 0.08

var points := PackedVector2Array()    # sample positions (x, z)
var tangents := PackedVector2Array()
var kappas := PackedFloat32Array()    # signed curvature (1/m) per sample
var ds := 2.0
var road_width := 14.0
var count := 0
var length := 0.0


func load_from(data: Dictionary) -> void:
	road_width = float(data.get("road_width", 14.0))
	build_samples(data.get("control_points", []), float(data.get("sample_spacing_m", 2.0)))
	_build_meshes()


static func catmull_rom(p0: Vector2, p1: Vector2, p2: Vector2, p3: Vector2, t: float) -> Vector2:
	var t2 := t * t
	var t3 := t2 * t
	return 0.5 * ((2.0 * p1) + (p2 - p0) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (3.0 * p1 - p0 - 3.0 * p2 + p3) * t3)


func build_samples(ctrl: Array, spacing: float) -> void:
	var n := ctrl.size()
	var cp: Array[Vector2] = []
	for c: Array in ctrl:
		cp.append(Vector2(c[0], c[1]))
	var dense := PackedVector2Array()
	for j in n:
		var p0 := cp[(j - 1 + n) % n]
		var p1 := cp[j]
		var p2 := cp[(j + 1) % n]
		var p3 := cp[(j + 2) % n]
		for k in 40:
			dense.append(catmull_rom(p0, p1, p2, p3, k / 40.0))
	var m := dense.size()
	var cum := PackedFloat32Array()
	cum.resize(m + 1)
	for i in m:
		cum[i + 1] = cum[i] + dense[i].distance_to(dense[(i + 1) % m])
	length = cum[m]
	count = maxi(8, roundi(length / spacing))
	ds = length / count
	points.resize(count)
	var seg := 0
	for k in count:
		var target := k * ds
		while seg < m - 1 and cum[seg + 1] < target:
			seg += 1
		var seg_len := cum[seg + 1] - cum[seg]
		var f := (target - cum[seg]) / seg_len if seg_len > 0.0 else 0.0
		points[k] = dense[seg].lerp(dense[(seg + 1) % m], f)
	tangents.resize(count)
	for i in count:
		tangents[i] = (points[(i + 1) % count] - points[(i - 1 + count) % count]).normalized()
	kappas.resize(count)
	for i in count:
		var a := tangents[(i - 2 + count) % count]
		var b := tangents[(i + 2) % count]
		kappas[i] = a.angle_to(b) / (4.0 * ds)


func min_radius() -> float:
	var k := 0.0
	for v in kappas:
		k = maxf(k, absf(v))
	return INF if k <= 0.0 else 1.0 / k


func start_pose() -> Dictionary:
	var t := tangents[0]
	return {"pos": points[0], "heading": atan2(t.x, -t.y)}


func nearest_index(p: Vector2, hint: int = -1, window: int = 40) -> int:
	if hint < 0:
		return _nearest_full(p)
	var best := hint
	var bd := INF
	for o in range(-window, window + 1):
		var i := posmod(hint + o, count)
		var d := points[i].distance_squared_to(p)
		if d < bd:
			bd = d
			best = i
	if bd > 3600.0:
		return _nearest_full(p)
	return best


func _nearest_full(p: Vector2) -> int:
	var best := 0
	var bd := INF
	for i in count:
		var d := points[i].distance_squared_to(p)
		if d < bd:
			bd = d
			best = i
	return best


func lateral_distance(p: Vector2, idx: int) -> float:
	return points[idx].distance_to(p)


func max_abs_curvature_ahead(idx: int, distance: float) -> float:
	return AutoBrake.max_abs_curvature(kappas, idx, ceili(distance / ds) + 1)


# --- mesh -------------------------------------------------------------------

func _pt(i: int, off: float, y: float) -> Vector3:
	var t := tangents[i]
	var n := Vector2(-t.y, t.x)
	var p := points[i] + n * off
	return Vector3(p.x, y, p.y)


func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	for v: Vector3 in [a, b, c, b, d, c]:
		st.set_color(col)
		st.set_normal(Vector3.UP)
		st.add_vertex(v)


func _strip(st: SurfaceTool, off_a: float, off_b: float, y: float, col: Color, dash: bool) -> void:
	for i in count:
		if dash and (i / 3) % 2 == 1:
			continue
		var j := (i + 1) % count
		_quad(st, _pt(i, off_a, y), _pt(i, off_b, y), _pt(j, off_a, y), _pt(j, off_b, y), col)


func _material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 1.0
	return m


func _build_meshes() -> void:
	var hw := road_width * 0.5
	var road := SurfaceTool.new()
	road.begin(Mesh.PRIMITIVE_TRIANGLES)
	_strip(road, -hw, hw, ROAD_Y, Color(0.20, 0.21, 0.24), false)
	_strip(road, hw - 0.9, hw - 0.5, LINE_Y, Color(0.92, 0.92, 0.88), false)
	_strip(road, -hw + 0.5, -hw + 0.9, LINE_Y, Color(0.92, 0.92, 0.88), false)
	_strip(road, -0.15, 0.15, LINE_Y, Color(0.95, 0.80, 0.25), true)
	# start line across the road at sample 0..1
	_quad(road, _pt(0, -hw, LINE_Y), _pt(0, hw, LINE_Y), _pt(1, -hw, LINE_Y), _pt(1, hw, LINE_Y), Color(1, 1, 1))
	var road_mi := MeshInstance3D.new()
	road_mi.mesh = road.commit()
	road_mi.material_override = _material()
	add_child(road_mi)

	var ground := SurfaceTool.new()
	ground.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cell := 30.0
	var half := 24
	for gx in range(-half, half):
		for gz in range(-half, half):
			var col := Color(0.38, 0.56, 0.31) if (gx + gz) % 2 == 0 else Color(0.34, 0.51, 0.28)
			var x0 := gx * cell + 40.0
			var z0 := gz * cell + 120.0
			_quad(ground, Vector3(x0, 0, z0), Vector3(x0 + cell, 0, z0), Vector3(x0, 0, z0 + cell), Vector3(x0 + cell, 0, z0 + cell), col)
	var ground_mi := MeshInstance3D.new()
	ground_mi.mesh = ground.commit()
	ground_mi.material_override = _material()
	add_child(ground_mi)
