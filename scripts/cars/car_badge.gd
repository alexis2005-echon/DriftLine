class_name CarBadge
extends RefCounted
## The maker's badge: a small plate cut to the maker's outline (data/makers.json), a bevelled rim in the rim colour
## and the logo from the atlas on the front. One mesh per maker, one shared material. A badge is built facing +Z,
## centred, with its back at z = 0.

static var _by_maker: Dictionary = {}
static var _mat: ShaderMaterial
static var _size: Dictionary = {}   # {width, depth, bevel}
static var _rules: Dictionary = {}   # data/badge_fixes.json: the placement numbers and the per-car offsets
static var _places: Dictionary = {}  # "car/kit" -> {grille, trunk}


static func size() -> Dictionary:
	if _size.is_empty():
		_size = JsonData.load_file("res://data/makers.json").badge
	return _size


static func material() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = load("res://assets/shaders/badge.gdshader")
		_mat.set_shader_parameter("atlas", load("res://assets/decals/atlas.png"))
	return _mat


static func mesh_for(maker_id: String) -> ArrayMesh:
	if not _by_maker.has(maker_id):
		_by_maker[maker_id] = _build(Makers.by_id(maker_id))
	return _by_maker[maker_id]


## Several badges of one maker in one mesh, so a car's two cost one draw call. `at` is an Array of Transform3D.
static func node_for(maker_id: String, at: Array) -> MeshInstance3D:
	var badge := mesh_for(maker_id)
	if badge == null or at.is_empty():
		return null
	var st := SurfaceTool.new()
	for xf: Transform3D in at:
		st.append_from(badge, 0, xf)
	var mi := MeshInstance3D.new()
	mi.name = "Badges"
	mi.mesh = st.commit()
	mi.material_override = material()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = float(size().hide_at)
	return mi


static func rules() -> Dictionary:
	if _rules.is_empty():
		_rules = JsonData.load_file("res://data/badge_fixes.json")
	return _rules


## Where a car's two badges go, in the car's own metres (front = -Z): {grille, trunk} as transforms for `mesh_for`.
## `car` = {soup, grille, trim}: the triangles of body and fitted kit, and of the GLB's grille and trim (empty
## arrays on the models without them). `key` caches it, car and kit.
static func places(key: String, car_id: int, maker_id: String, car: Dictionary) -> Dictionary:
	if _places.has(key):
		return _places[key]
	var rule: Dictionary = rules().place
	var half := mesh_for(maker_id).get_aabb().size * 0.5
	var nose := INF
	var tail := -INF
	for v: Vector3 in car.soup:
		nose = minf(nose, v.z)
		tail = maxf(tail, v.z)
	var front := _near(car.soup, -INF, nose + 0.8)
	var rear := _near(car.soup, tail - 0.9, INF)
	var out := {
		"grille": _on_nose(front, _near(car.grille, -INF, nose + 0.8), nose, half, rule),
	}
	var fix: Dictionary = rules().cars.get(str(car_id), {})
	out["trunk"] = _on_trunk(rear, car.trim, tail, half, rule, float(fix.get("below", INF)))
	for spot: String in out:
		if fix.has(spot):   # [up, out] in metres
			var xf: Transform3D = out[spot]
			xf.origin += xf.basis.y * float(fix[spot][0]) + xf.basis.z * float(fix[spot][1])
			out[spot] = xf
	_places[key] = out
	return out


## The height of the plate's top edge: where the trim patch on the middle of the tail ends, going up, or the
## usual height on a car without one. Trim higher up (a lip on the lid) is not the plate.
static func plate_top(trim: PackedVector3Array, tail: float, rule: Dictionary) -> float:
	var near := _near(trim, tail - 0.3, INF)
	var top := -INF
	var y := 0.45
	while y < 0.95:
		if outer(near, Vector3(0.001, y, 0), Vector3.BACK) > tail - 0.3:
			top = y
		elif top > -INF:
			break
		elif y > 0.75:
			break
		y += 0.01
	return top if top > -INF else float(rule.plate_top)


## The triangles that reach into the middle strip of the car (|x| <= half_w) between two z.
static func _near(tris: PackedVector3Array, z0: float, z1: float, half_w: float = 0.4) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in range(0, tris.size(), 3):
		var a := tris[i]
		var b := tris[i + 1]
		var c := tris[i + 2]
		if minf(a.x, minf(b.x, c.x)) > half_w or maxf(a.x, maxf(b.x, c.x)) < -half_w:
			continue
		if maxf(a.z, maxf(b.z, c.z)) < z0 or minf(a.z, minf(b.z, c.z)) > z1:
			continue
		out.append_array([a, b, c])
	return out


## The outermost surface along `out` under the point `at`, as a coordinate on that axis; -INF when nothing is there.
static func outer(tris: PackedVector3Array, at: Vector3, out: Vector3) -> float:
	var from := at - out * at.dot(out) + out * 10.0
	var best := -INF
	for i in range(0, tris.size(), 3):
		var hit: Variant = Geometry3D.ray_intersects_triangle(from, -out, tris[i], tris[i + 1], tris[i + 2])
		if hit != null:
			best = maxf(best, (hit as Vector3).dot(out))
	return best


## A plate of half size `half` laid on the surface seen along `out`, `up` being its top edge's direction.
## {xf, gap} (gap: how far its middle is off the metal, out or under), {} where the surface is missing or too steep.
static func _lay(tris: PackedVector3Array, centre: Vector3, out: Vector3, up: Vector3, half: Vector3, rule: Dictionary) -> Dictionary:
	var right := up.cross(out)
	var heights: Array[float] = []
	var at_v: Array[float] = []
	for j in 5:
		var v := lerpf(-0.9, 0.9, j / 4.0) * half.y
		var h := -INF
		for u: float in [-0.9, 0.0, 0.9]:
			h = maxf(h, outer(tris, centre + right * (u * half.x) + up * v, out))
		if h == -INF:
			return {}
		heights.append(h)
		at_v.append(v)
	var slope := (heights[4] - heights[0]) / (at_v[4] - at_v[0])
	if absf(slope) > float(rule.max_slope):
		return {}
	var base := -INF
	for j in 5:
		base = maxf(base, heights[j] - slope * at_v[j])
	var normal := (out - up * slope).normalized()
	var tall := (up + out * slope).normalized()
	var origin := centre - out * centre.dot(out) + out * base
	# how far the middle stands off the metal, straight back from the face: a split grille or a ledge shows here
	var start := origin + right * 0.001 + normal * 0.05
	var gap := 1.0
	for i in range(0, tris.size(), 3):
		var hit: Variant = Geometry3D.ray_intersects_triangle(start, -normal, tris[i], tris[i + 1], tris[i + 2])
		if hit != null:
			gap = minf(gap, start.distance_to(hit as Vector3) - 0.05)
	# a wing over the lid, or a lip below it, must not hide it from whoever looks
	if out != Vector3.FORWARD and normal.z < -0.3:   # a trunk badge never looks forward
		return {}
	var view := Vector3.UP if normal.y > 0.7 else Vector3(0, 0, signf(normal.z))
	for v: float in [-0.7, 0.0, 0.7]:
		var from := origin + tall * (v * half.y) + normal * 0.022 + right * 0.001
		for i in range(0, tris.size(), 3):
			if Geometry3D.ray_intersects_triangle(from, view, tris[i], tris[i + 1], tris[i + 2]) != null:
				return {"xf": Transform3D(Basis(tall.cross(normal), tall, normal), origin), "gap": absf(gap) + 1.0}
	return {"xf": Transform3D(Basis(tall.cross(normal), tall, normal), origin), "gap": absf(gap)}


## The first candidate that lies flat enough, else the flattest one seen (`best` carries it between calls).
static func _try(tris: PackedVector3Array, centre: Vector3, out: Vector3, up: Vector3, half: Vector3, scale: float, rule: Dictionary, best: Dictionary) -> bool:
	var got := _lay(tris, centre, out, up, half * scale, rule)
	if got.is_empty():
		return false
	if not best.has("gap") or got.gap < best.gap:
		var xf: Transform3D = got.xf
		best.gap = got.gap
		best.xf = Transform3D(xf.basis * Basis.from_scale(Vector3.ONE * scale), xf.origin)
	return got.gap <= float(rule.max_gap)


## The middle of the upper grille, or of the nose when the car has no grille up there.
static func _on_nose(front: PackedVector3Array, grille: PackedVector3Array, nose: float, half: Vector3, rule: Dictionary) -> Transform3D:
	var run: Array[float] = []
	var nose_top := 0.0
	var y := 1.2
	while y > float(rule.grille_min_y):
		var on := false
		for x: float in [0.003, 0.1, 0.17]:
			var body := -outer(front, Vector3(x, y, 0), Vector3.FORWARD)
			if body > nose + float(rule.nose_face):
				continue
			if x < 0.01:
				nose_top = maxf(nose_top, y)
			on = on or absf(-outer(grille, Vector3(x, y, 0), Vector3.FORWARD) - body) < 0.04
		if on:
			run.append(y)
		elif run.size() >= 3:
			break
		else:
			run.clear()
		y -= 0.02
	var want := (run[0] + run[-1]) * 0.5 if run.size() >= 3 else maxf(nose_top - float(rule.nose_drop), 0.35)
	var best := {}
	for scale: float in rule.scales:
		for step in 29:   # down and up from there, up to 28 cm
			var lift := 0.02 * ((step + 1) / 2) * (1.0 if step % 2 == 0 else -1.0)
			if want + lift >= float(rule.lowest) and _try(front, Vector3(0, want + lift, 0), Vector3.FORWARD, Vector3.UP, half, scale, rule, best):
				return best.xf
	return best.get("xf", Transform3D(Basis(Vector3.UP, PI), Vector3(0, want, nose)))


## The middle of the tail above the plate; on the lid, seen from above, where the tail is too low for it.
static func _on_trunk(rear: PackedVector3Array, trim: PackedVector3Array, tail: float, half: Vector3, rule: Dictionary, below: float = INF) -> Transform3D:
	var front_of := INF   # where a wing and its posts begin: the lid badge stays ahead of them
	if below < INF:
		var low := PackedVector3Array()
		for i in range(0, rear.size(), 3):
			if maxf(rear[i].y, maxf(rear[i + 1].y, rear[i + 2].y)) <= below:
				low.append_array([rear[i], rear[i + 1], rear[i + 2]])
			else:
				front_of = minf(front_of, minf(rear[i].z, minf(rear[i + 1].z, rear[i + 2].z)))
		rear = low
	var floor_y := plate_top(trim, tail, rule) + float(rule.above_plate)
	var best := {}
	for scale: float in rule.scales:
		for step in 28:
			if _try(rear, Vector3(0, floor_y + half.y * scale + step * 0.01, 0), Vector3.BACK, Vector3.UP, half, scale, rule, best):
				return best.xf
	var lid := {}
	for scale: float in rule.scales:
		for step in (16 if below < INF else 12):   # a wing pushes the badge further forward
			var z := tail - 0.06 - half.y * scale - step * 0.04
			if z + half.y * scale > front_of - 0.02:
				continue
			if _try(rear, Vector3(0, 0, z), Vector3.UP, Vector3.FORWARD, half, scale, rule, lid) and (lid.xf as Transform3D).origin.y > floor_y:
				return lid.xf
	if lid.has("gap") and lid.gap < best.get("gap", INF):
		best = lid
	return best.get("xf", Transform3D(Basis(), Vector3(0, floor_y + half.y, tail)))


## Whether the badges are drawn at all (data/badge_fixes.json "show").
static func shown() -> bool:
	return bool(rules().get("show", true))


## Puts the two badges on a car from CarModels, on its body so they roll with it; again after a kit went on. With the
## badges off, only the chrome name is put on, at the place beside where the trunk badge would be.
static func fit(root: Node3D, car_id: int, kit_id: String = "") -> void:
	var maker_id := Makers.of_car(car_id)
	if maker_id == "":
		return
	var body: Node3D = root.get_meta("body", root.get_child(0))
	var old := body.get_node_or_null("Badges")
	if old != null:
		old.free()
	if not shown() and TrunkName.name_of(car_id) == "":
		return   # nothing to draw: skip the placing
	var key := "%d/%s" % [car_id, kit_id]
	if not _places.has(key):
		var marks := CarGlb.marks_for(car_id) if CarGlb.path_for(car_id) != "" else {"grille": PackedVector3Array(), "trim": PackedVector3Array()}
		places(key, car_id, maker_id, {"soup": faces(root), "grille": marks.grille, "trim": marks.trim})
	if shown():
		var node := node_for(maker_id, (_places[key] as Dictionary).values())
		if node != null:
			body.add_child(node)
	if mesh_for(maker_id) != null:
		TrunkName.fit(root, car_id, key, _places[key].trunk, mesh_for(maker_id).get_aabb().size * 0.5)


## A car's triangles in its own space (before the visual scale): body, kit and lamps, without wheels, badges and name.
static func faces(root: Node3D) -> PackedVector3Array:
	var wheels: Array = root.get_meta("front_wheels", []).duplicate()
	if root.has_meta("rear_wheels"):
		wheels.append(root.get_meta("rear_wheels"))
	var out := PackedVector3Array()
	for n: Node in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if wheels.has(mi) or mi.name in [&"Badges", &"TrunkName", &"Decals"] or mi.mesh == null:
			continue
		var xf := mi.transform
		var p := mi.get_parent() as Node3D
		while p != root:
			xf = p.transform * xf
			p = p.get_parent() as Node3D
		out.append_array(xf * mi.mesh.get_faces())
	return out


static func _build(maker: Dictionary) -> ArrayMesh:
	if maker.is_empty():
		return null
	var s := size()
	var width := float(s.width)
	var depth := float(s.depth)
	var bevel := float(s.bevel)
	var rect: Array = maker.rect
	var atlas := float(material().get_shader_parameter("atlas").get_width())
	var cell := Vector2(float(rect[2]), float(rect[3]))
	var centre := Vector2(float(rect[0]), float(rect[1])) + cell * 0.5
	var pts := PackedVector2Array()   # counter-clockwise, 1.0 = badge width
	for p: Array in maker.outline:
		pts.append(Vector2(float(p[0]), float(p[1])))
	var area := 0.0
	for i in pts.size():
		area += pts[i].cross(pts[(i + 1) % pts.size()])
	if area < 0.0:
		pts.reverse()
	var rim := Color.html(str(maker.rim)).srgb_to_linear()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var add := func(p: Vector2, z: float, normal: Vector3, logo: bool) -> void:
		st.set_normal(normal)
		st.set_color(Color(rim, 1.0 if logo else 0.0))
		# one badge width is one atlas cell
		st.set_uv((centre + Vector2(p.x, -p.y) * cell) / atlas if logo else Vector2.ZERO)
		st.add_vertex(Vector3(p.x * width, p.y * width, z))
	var tris := Geometry2D.triangulate_polygon(pts)
	for k in range(0, tris.size(), 3):
		var a := pts[tris[k]]
		var b := pts[tris[k + 1]]
		var c := pts[tris[k + 2]]
		if (b - a).cross(c - a) > 0.0:   # Godot's front faces are clockwise
			var swap := b
			b = c
			c = swap
		for p: Vector2 in [a, b, c]:
			add.call(p, depth, Vector3.BACK, true)
	for i in pts.size():
		var a := pts[i]
		var b := pts[(i + 1) % pts.size()]
		var out := Vector2((b - a).y, -(b - a).x).normalized()
		var n := Vector3(out.x, out.y, 1.0).normalized()
		var a0 := a * (1.0 + bevel)
		var b0 := b * (1.0 + bevel)
		add.call(a0, 0.0, n, false)
		add.call(b, depth, n, false)
		add.call(b0, 0.0, n, false)
		add.call(a0, 0.0, n, false)
		add.call(a, depth, n, false)
		add.call(b, depth, n, false)
	st.index()
	return st.commit()
