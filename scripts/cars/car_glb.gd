class_name CarGlb
extends RefCounted
## Roster car models from assets/cars/Tier_<tier>/<NN>_<Name>.glb (used by CarModels). Each GLB is merged once
## per car id into cached meshes: the body (surface 0 paint, 1 tail lamps, 2 everything else with the material colours
## baked to vertex colours), each front wheel about its axle and the rear pair as one (ENV-12). The GLBs face +Z, the game drives towards -Z, so the merge turns them by 180 degrees.
## Materials are per instance, so painting one car never recolours another.

const PAINT := 0
const TAIL := 1
const REST := 2
const STRIPE_HALF_W := 0.14   # of the body half width, as on the placeholder kit
const STRIPE_LIFT := 0.012
const MIRROR_Y := 0.7         # body width is measured below this height, so mirrors do not count

static var _roster: Array[CarStats] = []
static var _cache: Dictionary = {}   # car id -> {mesh, paint, fit, paint_tris, wheels}
static var _want_soup := false       # soup_for only: keep the body triangles of the next merge
static var _paint_shader: Shader
static var _trim_shader: Shader


static func _get_paint_shader() -> Shader:
	if _paint_shader == null:
		_paint_shader = load("res://assets/shaders/car_paint.gdshader") as Shader
	return _paint_shader


static func _get_trim_shader() -> Shader:
	if _trim_shader == null:
		_trim_shader = load("res://assets/shaders/car_trim.gdshader") as Shader
	return _trim_shader


static func make_paint_material(col: Color) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _get_paint_shader()
	m.set_shader_parameter("albedo_color", col)
	m.set_shader_parameter("metallic_val", 0.35)
	m.set_shader_parameter("roughness_val", 0.24)
	m.set_shader_parameter("clearcoat_val", 0.85)
	m.set_shader_parameter("clearcoat_rough", 0.08)
	return m


static func make_trim_material() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _get_trim_shader()
	m.set_shader_parameter("lamp_power", 2.0)
	return m


## Applies finish & multi-color livery shader parameters from Paint.finish_for().
static func apply_finish(root: Node3D, fin: Dictionary) -> void:
	if root == null or fin.is_empty():
		return
	var mat: Variant = root.get_meta("paint_mat", null)
	if not (mat is ShaderMaterial):
		return
	var sm := mat as ShaderMaterial
	sm.set_shader_parameter("metallic_val", float(fin.get("metallic", 0.35)))
	sm.set_shader_parameter("roughness_val", float(fin.get("roughness", 0.24)))
	sm.set_shader_parameter("clearcoat_val", float(fin.get("clearcoat", 0.85)))
	sm.set_shader_parameter("flake_strength", float(fin.get("flake", 0.15)))
	sm.set_shader_parameter("pattern", int(fin.get("pattern", 0)))
	var tones: Array = fin.get("colors", [])
	for i in 3:
		sm.set_shader_parameter(["pat_a", "pat_b", "pat_c"][i], Color.html(str(tones[i])) if i < tones.size() else Color(0, 0, 0, 0))
	sm.set_shader_parameter("pat_scale", float(fin.get("scale", 1.0)))
	sm.set_shader_parameter("pat_offset", float(fin.get("offset", 0.0)))
	var pearl := str(fin.get("pearl", ""))
	sm.set_shader_parameter("pearl_tint", Color(Color.html(pearl), 0.75) if pearl != "" else Color(0, 0, 0, 0))


static func _class_id(mat_name: String) -> float:
	if mat_name == "Tire":
		return 0.08
	if mat_name == "Car_Glass":
		return 0.40
	if mat_name == "Rim":
		return 0.56
	if mat_name.contains("Chrome") or mat_name.contains("Exhaust"):
		return 0.72
	if mat_name == "Head_Lamp" or mat_name == "Tail_Lamp":
		return 0.92
	return 0.24   # Trim, Grille_Dark, Carbon, matte plastics


## "" when the car has no GLB (the specials).
static func path_for(car_id: int) -> String:
	if _roster.is_empty():
		_roster = CarDb.load_file("res://data/cars.json").roster
	for c in _roster:
		if c.id == car_id:
			var path := "res://assets/cars/Tier_%s/%02d_%s.glb" % [c.tier, car_id, c.display_name]
			return path if ResourceLoader.exists(path) else ""
	return ""


## Measured body parameters in the same keys as data/car_models.json bases; KitHull adds what body kits need.
static func fit_for(car_id: int) -> Dictionary:
	return _data(car_id, path_for(car_id)).fit


## What CarBadge and CarDecals need of the GLB, as loose triangles: {grille, trim, lamps} (tail lamps), {skin, glass}.
static func marks_for(car_id: int) -> Dictionary:
	var d := _data(car_id, path_for(car_id))
	return {"grille": d.grille, "trim": d.trim, "lamps": d.lamps, "skin": d.skin, "glass": d.glass}


## The hull as loose triangles, for KitHull: {body, paint, head, tail, tyre_in, tyre_out}. Reads the GLB again and keeps nothing.
static func soup_for(car_id: int) -> Dictionary:
	_want_soup = true
	var d := _merge(path_for(car_id))
	_want_soup = false
	return d.soup


## Same contract as CarKit.build: a Node3D with metas tail_mat, length, width, roof_y, tris.
static func build(car_id: int, path: String, color_override: Variant, vis_scale: float, stripe: Color) -> Node3D:
	var d := _data(car_id, path)
	var fit: Dictionary = d.fit
	var root := Node3D.new()
	var paint_col: Color = color_override if color_override is Color else d.paint
	var paint := make_paint_material(paint_col)
	paint.set_shader_parameter("car_dims", Vector4(float(fit.nose_z), float(fit.length), float(fit.width) * 0.5, float(fit.belt_h)))
	var tail := _mat()
	tail.albedo_color = Color(0.5, 0.0, 0.0)
	tail.emission_enabled = true
	tail.emission = Color(1.0, 0.1, 0.05)
	tail.emission_energy_multiplier = 0.4
	var rest := make_trim_material()
	var mi := MeshInstance3D.new()
	mi.mesh = d.mesh
	mi.set_surface_override_material(PAINT, paint)
	mi.set_surface_override_material(TAIL, tail)
	mi.set_surface_override_material(REST, rest)
	mi.name = "Body"
	root.add_child(mi)
	var wheels: Array = d.wheels   # [front left, front right, rear pair], each [mesh, axle position]
	var nodes: Array[MeshInstance3D] = []
	for k in wheels.size():
		var w := MeshInstance3D.new()
		w.name = ["Wheel_FL", "Wheel_FR", "Wheels_R"][k]
		w.mesh = wheels[k][0]
		w.position = wheels[k][1]
		w.material_override = rest
		root.add_child(w)
		nodes.append(w)
	CarKit.set_rig(root, mi, [nodes[0], nodes[1]], nodes[2], float(fit.wheel_r))
	if stripe.a > 0.0:
		var sm := _mat()
		sm.albedo_color = stripe
		sm.roughness = 0.4
		var strip := MeshInstance3D.new()
		strip.mesh = _stripe_mesh(d.paint_tris, float(fit.width) * 0.5 * STRIPE_HALF_W)
		strip.material_override = sm
		mi.add_child(strip)
	root.scale = Vector3.ONE * vis_scale
	root.set_meta("tail_mat", tail)
	root.set_meta("paint_mat", paint)
	root.set_meta("length", float(fit.length) * vis_scale)
	root.set_meta("width", float(fit.width) * vis_scale)
	root.set_meta("roof_y", float(fit.roof_h) * vis_scale)
	root.set_meta("paint", paint_col)
	root.set_meta("tris", CarKit.triangle_count(root))
	return root


## Puts a baked kit (KitMesh) on a car from `build`. It is a child of the body, so it rolls with it, and shares the car's
## paint material. A Widebody also moves the wheels out to fill its flares; tyres and hitbox stay the same size.
static func wear(root: Node3D, car_id: int, kit: Dictionary) -> void:
	var body := root.get_child(0) as MeshInstance3D
	var node := KitMesh.node_for(kit, body.get_surface_override_material(PAINT))
	if node == null:
		return
	body.add_child(node)
	if kit.get("flares") is Dictionary:
		for w: Node3D in root.get_meta("front_wheels"):
			w.position.x += signf(w.position.x) * KitMesh.TRACK_OUT
		var rear := root.get_meta("rear_wheels") as MeshInstance3D   # the pair is one mesh on the axle: stretched a little
		var half := rear.mesh.get_aabb().end.x
		rear.scale.x = (half + KitMesh.TRACK_OUT) / half


static func _mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


static func _data(car_id: int, path: String) -> Dictionary:
	if not _cache.has(car_id):
		_cache[car_id] = _merge(path)
	return _cache[car_id]


static func _merge(path: String) -> Dictionary:
	var scene := (load(path) as PackedScene).instantiate() as Node3D
	var tools: Array[SurfaceTool] = []
	for i in 3:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		tools.append(st)
	var turn := Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
	var paint_color := Color.WHITE
	var body := PackedVector3Array()    # triangle soup of the Body node, for measuring
	var paint_tris := PackedVector3Array()
	var glass := PackedVector3Array()
	var head := PackedVector3Array()
	var tail := PackedVector3Array()
	var grille := PackedVector3Array()
	var trim := PackedVector3Array()
	var skin := PackedVector3Array()    # everything a decal may lie on: no glass, no lamps
	var tyre := Vector2(INF, 0.0)       # nearest and farthest |x| of the tyres
	var axles := {}
	var wheel_tools: Array[SurfaceTool] = []   # front left, front right, rear pair
	var wheel_at: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
	for i in 3:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		wheel_tools.append(st)
	for node: Node in scene.find_children("*", "MeshInstance3D", true, false):
		var src := node as MeshInstance3D
		var xf := src.transform
		var p := src.get_parent() as Node3D
		while p != null and p != scene:
			xf = p.transform * xf
			p = p.get_parent() as Node3D
		xf = turn * xf
		var wheel := String(src.name).begins_with("Wheel_")
		var at := -1
		if wheel:
			axles[String(src.name).substr(6, 1)] = xf.origin   # "F" or "R"
			# side and end come from where the wheel is after the turn, not from its name
			at = 2 if xf.origin.z > 0.0 else (0 if xf.origin.x < 0.0 else 1)
			wheel_at[at] = Vector3(0.0, xf.origin.y, xf.origin.z) if at == 2 else xf.origin
		for s in src.mesh.get_surface_count():
			var mat := src.get_active_material(s) as BaseMaterial3D
			var mat_name := mat.resource_name
			var slot := REST
			if mat_name.begins_with("Paint_"):
				slot = PAINT
				paint_color = mat.albedo_color
			elif mat_name == "Tail_Lamp":
				slot = TAIL
			var st := wheel_tools[at] if wheel else tools[slot]
			var pivot := wheel_at[at] if wheel else Vector3.ZERO
			var arr := src.mesh.surface_get_arrays(s)
			var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var normals: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
			var vcols: Variant = arr[Mesh.ARRAY_COLOR]
			var has_vcols: bool = vcols != null and (vcols as PackedColorArray).size() == verts.size()
			var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
			var cls_a := _class_id(mat_name)
			for i in idx:
				var v := xf * verts[i]
				st.set_normal(xf.basis * normals[i])
				if slot == PAINT:
					var ao := (vcols as PackedColorArray)[i].r if has_vcols else 1.0
					st.set_color(Color(ao, ao, ao, 1.0))
				else:
					var c_rgb := mat.albedo_color
					var c_a := (vcols as PackedColorArray)[i].a if (has_vcols and (vcols as PackedColorArray)[i].a < 0.99) else cls_a
					st.set_color(Color(c_rgb.r, c_rgb.g, c_rgb.b, c_a))
				st.add_vertex(v - pivot)
				if wheel:
					tyre = Vector2(minf(tyre.x, absf(v.x)), maxf(tyre.y, absf(v.x)))
				else:
					body.append(v)
					if not mat_name in ["Car_Glass", "Head_Lamp", "Tail_Lamp"]:
						skin.append(v)
					if slot == PAINT:
						paint_tris.append(v)
					elif mat_name == "Car_Glass":
						glass.append(v)
					elif mat_name == "Tail_Lamp":
						tail.append(v)
					elif mat_name == "Head_Lamp":
						head.append(v)
					elif mat_name == "Grille_Dark":
						grille.append(v)
					elif mat_name == "Trim":
						trim.append(v)
	scene.free()
	var mesh := ArrayMesh.new()
	for st in tools:
		st.index()
		st.commit(mesh)
	var wheels := []
	for k in 3:
		wheel_tools[k].index()
		wheels.append([wheel_tools[k].commit(), wheel_at[k]])
	return {"soup": {"body": body, "paint": paint_tris, "head": head, "tail": tail, "tyre_in": tyre.x, "tyre_out": tyre.y} if _want_soup else {},
		"mesh": mesh, "wheels": wheels, "paint": paint_color, "paint_tris": paint_tris, "grille": grille, "trim": trim, "lamps": tail, "skin": skin, "glass": glass,
		"fit": _measure(body, paint_tris, glass, axles)}


static func _measure(body: PackedVector3Array, paint_tris: PackedVector3Array, glass: PackedVector3Array, axles: Dictionary) -> Dictionary:
	var lo := Vector3(INF, INF, INF)
	var hi := Vector3(-INF, -INF, -INF)
	var half_w := 0.0
	for v in body:
		lo = lo.min(v)
		hi = hi.max(v)
		if v.y < MIRROR_Y:
			half_w = maxf(half_w, absf(v.x))
	var length := hi.z - lo.z
	var glass_lo := INF
	var glass_hi := -INF
	var glass_top := -INF
	for v in glass:
		glass_lo = minf(glass_lo, v.z)
		glass_hi = maxf(glass_hi, v.z)
		glass_top = maxf(glass_top, v.y)
	var roof_lo := INF
	var roof_hi := -INF
	for v in glass:
		if v.y > glass_top - 0.1:
			roof_lo = minf(roof_lo, v.z)
			roof_hi = maxf(roof_hi, v.z)
	var roof_mid := (roof_lo + roof_hi) * 0.5
	var hood_z := (-0.36 * length + glass_lo) * 0.5
	var deck_z := 0.455 * length
	var hood_fallback := hi.y * 0.6
	var hood_a := _top_over(paint_tris, hood_z - 0.15 * length, hood_z - 0.15 * length, hood_fallback)
	var hood_b := _top_over(paint_tris, hood_z + 0.15 * length, hood_z + 0.15 * length, hood_a)
	var hood_mid := _top_over(paint_tris, hood_z, hood_z, hood_fallback)
	var belt := INF   # the lower edge of the side windows
	for i in range(0, glass.size(), 3):
		var out := (glass[i + 2] - glass[i]).cross(glass[i + 1] - glass[i]).normalized()
		var at := (glass[i].z + glass[i + 1].z + glass[i + 2].z) / 3.0
		if absf(out.x) > 0.5 and at > glass_lo + 0.3 and at < glass_hi - 0.3:
			belt = minf(belt, minf(glass[i].y, minf(glass[i + 1].y, glass[i + 2].y)))
	if belt == INF or belt < lo.y + 0.4:
		belt = maxf(hood_mid, lo.y + 0.45)
	var front: Vector3 = axles.get("F", Vector3(0, 0.33, -0.31 * length))
	var rear: Vector3 = axles.get("R", Vector3(0, 0.33, 0.31 * length))
	return {
		"length": length, "width": half_w * 2.0, "clearance": lo.y, "wheel_r": front.y,
		"axle_front": front.z, "axle_rear": rear.z,
		"cabin_front": glass_lo / length, "cabin_back": glass_hi / length,
		"roof_front": roof_lo / length, "roof_back": roof_hi / length,
		"roof_h": _top_over(body, roof_mid - 0.2, roof_mid + 0.2, glass_top),
		"hood_h": maxf(hood_mid, (hood_a + hood_b) * 0.5), "hood_slope": (hood_b - hood_a) / (0.3 * length),
		"deck_h": _top_over(paint_tris, deck_z - 0.15, deck_z + 0.15, hi.y * 0.65),
		"nose_z": lo.z, "belt_h": belt,
	}


## Highest surface on the centre line between z0 and z1 (triangle soup), or `fallback` when nothing is there.
static func _top_over(tris: PackedVector3Array, z0: float, z1: float, fallback: float) -> float:
	var best := -INF
	for k in 5:
		var at := Vector3(0.001, 100.0, lerpf(z0, z1, k / 4.0))
		for i in range(0, tris.size(), 3):
			var hit: Variant = Geometry3D.ray_intersects_triangle(at, Vector3.DOWN, tris[i], tris[i + 1], tris[i + 2])
			if hit != null:
				best = maxf(best, (hit as Vector3).y)
	return best if best > -INF else fallback


## Centre stripe: the upward facing paint triangles clipped to |x| <= half_w and lifted a little.
static func _stripe_mesh(paint_tris: PackedVector3Array, half_w: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(0, paint_tris.size(), 3):
		var n := (paint_tris[i + 2] - paint_tris[i]).cross(paint_tris[i + 1] - paint_tris[i]).normalized()
		if n.y < 0.35:
			continue
		var poly := PackedVector3Array([paint_tris[i], paint_tris[i + 1], paint_tris[i + 2]])
		for side: float in [1.0, -1.0]:
			poly = _clip_x(poly, side, half_w)
		for j in range(1, poly.size() - 1):
			for v: Vector3 in [poly[0], poly[j], poly[j + 1]]:
				st.set_normal(n)
				st.add_vertex(v + n * STRIPE_LIFT)
	return st.commit()


static func _clip_x(poly: PackedVector3Array, side: float, half_w: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in poly.size():
		var a := poly[i]
		var b := poly[(i + 1) % poly.size()]
		var da := half_w - a.x * side
		var db := half_w - b.x * side
		if da >= 0.0:
			out.append(a)
		if (da >= 0.0) != (db >= 0.0):
			out.append(a.lerp(b, da / (da - db)))
	return out
