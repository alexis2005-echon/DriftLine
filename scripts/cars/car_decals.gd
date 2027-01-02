class_name CarDecals
extends RefCounted
## Decals on a car: the six zones measured from the car itself (axles, glass, body bounds) and the limits of each
## (data/decals.json "zones"). A zone's frame is seen from outside: `out` towards the viewer, `right` and `up` as the
## viewer reads them, so no decal is ever mirrored. Car space: forward = -Z, right = +X.

static var _zones: Dictionary = {}   # car id -> {zone id: {name, max, width, sides, glass, frames}}
static var _data: Dictionary = {}    # data/decals.json
static var _by_id: Dictionary = {}   # decal id -> entry
static var _mat: ShaderMaterial
static var _meshes: Dictionary = {}  # "car/kit/set" -> ArrayMesh


static func data() -> Dictionary:
	if _data.is_empty():
		_data = JsonData.load_file("res://data/decals.json")
	return _data


## {id, name, group, aspect, colour, one_colour, price, rank?}, {} for an unknown id.
static func decal(id: String) -> Dictionary:
	if _by_id.is_empty():
		for d: Dictionary in data().decals:
			_by_id[str(d.id)] = d
	return _by_id.get(id, {})


static func material() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = load("res://assets/shaders/decal.gdshader")
		_mat.set_shader_parameter("atlas", load("res://assets/decals/atlas.png"))
	return _mat


## A decal's width and height in a zone frame at `size`: the zone's usual width, less where the zone is too low.
static func size_of(zone: Dictionary, frame: Dictionary, entry: Dictionary, size: float) -> Vector2:
	var aspect := float(entry.aspect)
	var width := minf(float(zone.width), (frame.half as Vector2).y * 2.0 * aspect) * size
	return Vector2(width, width / aspect)


## Puts a car's decal set (see DecalSet) on a car from CarModels, on its body; replaces what was there.
static func fit(root: Node3D, car_id: int, set_: Array, kit: Dictionary = {}) -> void:
	var body: Node3D = root.get_meta("body", root.get_child(0))
	var old := body.get_node_or_null("Decals")
	if old != null:
		old.free()
	var mesh := mesh_for(car_id, set_, kit)
	if mesh == null:
		return
	var mi := MeshInstance3D.new()
	mi.name = "Decals"
	mi.mesh = mesh
	mi.material_override = material()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = float(data().mesh.hide_at)
	body.add_child(mi)


## The windshield decal can go on its own (the driver looks through it).
static func hide_windshield(root: Node3D, hide: bool) -> void:
	var body: Node3D = root.get_meta("body", root.get_child(0))
	var mi := body.get_node_or_null("Decals") as MeshInstance3D
	if mi != null:
		mi.set_instance_shader_parameter("hide_windshield", hide)


## The whole set as one mesh, cached per car, kit and set; null when nothing of it lands on the car.
static func mesh_for(car_id: int, set_: Array, kit: Dictionary = {}) -> ArrayMesh:
	if set_.is_empty() or zones(car_id).is_empty():
		return null
	var worn := str(kit.get("id", "")) if int(kit.get("car", 0)) == car_id else ""
	var key := "%d/%s/%d" % [car_id, worn, set_.hash()]
	if not _meshes.has(key):
		if _meshes.size() > 80:   # the decal sliders make many sets
			_meshes.clear()
		_meshes[key] = _build(car_id, set_, kit if worn != "" else {})
	return _meshes[key]


static func _build(car_id: int, set_: Array, kit: Dictionary) -> ArrayMesh:
	var marks := CarGlb.marks_for(car_id)
	var skin: PackedVector3Array = marks.skin
	if not kit.is_empty() and KitMesh.mesh_for(kit) != null:
		skin = skin.duplicate()
		skin.append_array(KitMesh.mesh_for(kit).get_faces())
	var rule: Dictionary = data().mesh
	var atlas := float(material().get_shader_parameter("atlas").get_width())
	var car := zones(car_id)
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	var glassy := PackedVector2Array()   # x = 1 on the windshield decal
	for d: Dictionary in set_:
		var zone: Dictionary = car.get(str(d.zone), {})
		var entry := decal(str(d.id))
		if zone.is_empty() or entry.is_empty():
			continue
		var tone := str(d.get("colour", "own"))
		var rect: Array = entry.colour if tone == "own" else entry.one_colour
		var tint := Color.html(str(data().colours.get(tone, "#ffffff"))).srgb_to_linear()
		var lift := float(rule.lift) * (0.6 if d.get("under", false) else 1.0)   # a livery's decals lie under
		var mark := Vector2(1.0 if str(d.zone) == "windshield" else 0.0, 1.0 if tone == "gold" else 0.0)
		var tris: PackedVector3Array = marks.glass if zone.glass else skin
		for side: String in zone.frames:
			if side != "" and str(d.get("side", "both")) != "both" and str(d.side) != side:
				continue
			var frame: Dictionary = zone.frames[side]
			var size := size_of(zone, frame, entry, float(d.get("size", 1.0)))
			var half: Vector2 = frame.half
			var out: Vector3 = frame.out
			var centre: Vector3 = frame.centre
			centre += (frame.along as Vector3) * (float(d.get("along", 0.0)) * maxf(half.x - size.x * 0.5, 0.0))
			centre += (frame.up as Vector3) * (float(d.get("up", 0.0)) * maxf(half.y - size.y * 0.5, 0.0))
			var turn := deg_to_rad(float(d.get("turn", 0.0)))
			var right := (frame.right as Vector3).rotated(out, turn)
			var up := (frame.up as Vector3).rotated(out, turn)
			var reach := Vector2(size.x, size.y).length() * 0.5
			for i in range(0, tris.size(), 3):
				var a := tris[i]
				var b := tris[i + 1]
				var c := tris[i + 2]
				var n := (c - a).cross(b - a).normalized()
				if n.dot(out) < (0.25 if zone.glass else float(rule.facing)):   # glass: as flat as the zone search takes it
					continue
				var deep := maxf((a - centre).dot(out), maxf((b - centre).dot(out), (c - centre).dot(out)))
				if deep < -float(rule.depth):   # far behind the zone: the other flank, an inner panel
					continue
				var box := AABB(a, Vector3.ZERO).expand(b).expand(c).grow(reach)
				if not box.has_point(Vector3(centre.x if absf(out.x) < 0.5 else box.get_center().x, centre.y if absf(out.y) < 0.5 else box.get_center().y, centre.z if absf(out.z) < 0.5 else box.get_center().z)):
					continue
				var poly := PackedVector3Array([a, b, c])
				poly = _clip(poly, centre, right, size.x * 0.5)
				poly = _clip(poly, centre, -right, size.x * 0.5)
				poly = _clip(poly, centre, up, size.y * 0.5)
				poly = _clip(poly, centre, -up, size.y * 0.5)
				for j in range(1, poly.size() - 1):
					for p: Vector3 in [poly[0], poly[j], poly[j + 1]]:
						var t := Vector2((p - centre).dot(right) / size.x + 0.5, 0.5 - (p - centre).dot(up) / size.y)
						verts.append(p + n * lift)
						normals.append(n)
						colors.append(tint)
						uvs.append((Vector2(float(rect[0]), float(rect[1])) + t * Vector2(float(rect[2]), float(rect[3]))) / atlas)
						glassy.append(mark)
	if verts.is_empty():
		return null
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = normals
	arr[Mesh.ARRAY_COLOR] = colors
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_TEX_UV2] = glassy
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return mesh


## What is left of a convex polygon where (p - centre) . axis <= limit_.
static func _clip(poly: PackedVector3Array, centre: Vector3, axis: Vector3, limit_: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in poly.size():
		var a := poly[i]
		var b := poly[(i + 1) % poly.size()]
		var da := limit_ - (a - centre).dot(axis)
		var db := limit_ - (b - centre).dot(axis)
		if da >= 0.0:
			out.append(a)
		if (da >= 0.0) != (db >= 0.0):
			out.append(a.lerp(b, da / (da - db)))
	return out


## The zone ids in the order the screens show them.
static func zone_ids() -> Array:
	return data().zones.keys()


static func limit(zone: String) -> int:
	return int(data().zones.get(zone, {}).get("max", 0))


## The zones this car has: {zone: {name, max, width, sides, glass, frames: {side: {centre, out, right, up, along, half}}}}.
## Side zones have the sides "left" and "right", the others "". A zone the car cannot carry is absent.
static func zones(car_id: int) -> Dictionary:
	if not _zones.has(car_id):
		_zones[car_id] = _measure(car_id) if CarGlb.path_for(car_id) != "" else {}
	return _zones[car_id]


static func _measure(car_id: int) -> Dictionary:
	var fit := CarGlb.fit_for(car_id)
	var marks := CarGlb.marks_for(car_id)
	var skin: PackedVector3Array = marks.skin
	var lo := Vector3(INF, INF, INF)
	var hi := Vector3(-INF, -INF, -INF)
	for v in skin:
		lo = lo.min(v)
		hi = hi.max(v)
	var half_w := float(fit.width) * 0.5
	var wheel := float(fit.wheel_r)
	var clearance := float(fit.clearance)
	var front_axle := float(fit.axle_front)
	var rear_axle := float(fit.axle_rear)
	var roof_mid := (float(fit.roof_front) + float(fit.roof_back)) * 0.5 * float(fit.length)
	var front_glass := AABB()
	var rear_glass := AABB()
	var belt := INF   # the lower edge of the side windows, over the doors
	var glass: PackedVector3Array = marks.glass
	for i in range(0, glass.size(), 3):
		var n := (glass[i + 2] - glass[i]).cross(glass[i + 1] - glass[i]).normalized()
		var mid := (glass[i] + glass[i + 1] + glass[i + 2]) / 3.0
		var box := AABB(glass[i], Vector3.ZERO).expand(glass[i + 1]).expand(glass[i + 2])
		if n.z < -0.25 and mid.z < roof_mid:
			front_glass = box if front_glass.size == Vector3.ZERO else front_glass.merge(box)
		elif n.z > 0.25 and absf(n.x) < 0.5 and mid.z > roof_mid:
			rear_glass = box if rear_glass.size == Vector3.ZERO else rear_glass.merge(box)
		elif absf(n.x) > 0.5 and mid.z > front_axle and mid.z < rear_axle:
			belt = minf(belt, box.position.y)
	if belt == INF or belt < clearance + 0.4:
		belt = maxf(float(fit.hood_h), clearance + 0.45)

	var out := {}
	var door_z := Vector2(front_axle + wheel * 1.3, rear_axle - wheel * 1.3)
	var door_y := Vector2(clearance + 0.1, belt - 0.03)
	_side_zone(out, "door", half_w, door_z, door_y)
	var quarter_y := Vector2(wheel * 2.0 + 0.04, maxf(minf(belt, float(fit.deck_h)) + 0.02, wheel * 2.0 + 0.2))
	var quarter_z := Vector2(rear_axle - wheel * 0.6, minf(rear_axle + wheel * 1.7, hi.z - 0.08))
	_side_zone(out, "quarter", half_w, quarter_z, quarter_y)

	var cowl := front_glass.position.z if front_glass.size != Vector3.ZERO else float(fit.cabin_front) * float(fit.length)
	var hood_z := Vector2(lo.z + 0.25, cowl - 0.04)
	if hood_z.y - hood_z.x > 0.25:
		_zone(out, "hood", {"": _frame(Vector3(0, float(fit.hood_h), (hood_z.x + hood_z.y) * 0.5), Vector3.UP, Vector3.LEFT, Vector3.BACK,
			Vector3.LEFT, Vector2(half_w * 0.68, (hood_z.y - hood_z.x) * 0.5))})
	if front_glass.size.y > 0.15:   # the strip along the top edge
		var strip := minf(0.17, front_glass.size.y * 0.45)
		var y := front_glass.end.y - strip * 0.5 - 0.01
		_zone(out, "windshield", {"": _frame(Vector3(0, y, front_glass.position.z), Vector3.FORWARD, Vector3.LEFT, Vector3.UP,
			Vector3.LEFT, Vector2(front_glass.size.x * 0.36, strip * 0.5))})
	if rear_glass.size.y > 0.12 and rear_glass.size.x > 0.4:
		_zone(out, "rear_window", {"": _frame(Vector3(0, rear_glass.get_center().y, rear_glass.get_center().z), Vector3.BACK, Vector3.RIGHT, Vector3.UP,
			Vector3.RIGHT, Vector2(rear_glass.size.x * 0.4, rear_glass.size.y * 0.42))})
	var low := Vector2(clearance + 0.06, maxf(0.56, clearance + 0.3))
	_zone(out, "rear_bumper", {"": _frame(Vector3(0, (low.x + low.y) * 0.5, hi.z), Vector3.BACK, Vector3.RIGHT, Vector3.UP,
		Vector3.RIGHT, Vector2(half_w * 0.78, (low.y - low.x) * 0.5))})
	return out


static func _frame(centre: Vector3, out: Vector3, right: Vector3, up: Vector3, along: Vector3, half: Vector2) -> Dictionary:
	return {"centre": centre, "out": out, "right": right, "up": up, "along": along, "half": half}


static func _side_zone(into: Dictionary, id: String, half_w: float, z: Vector2, y: Vector2) -> void:
	if z.y - z.x < 0.15 or y.y - y.x < 0.1:
		return
	var half := Vector2((z.y - z.x) * 0.5, (y.y - y.x) * 0.5)
	var frames := {}
	for side: String in ["left", "right"]:
		var s := -1.0 if side == "left" else 1.0
		# "along" runs from the front (-1) to the rear (+1) on both sides
		frames[side] = _frame(Vector3(s * half_w, (y.x + y.y) * 0.5, (z.x + z.y) * 0.5), Vector3(s, 0, 0),
			Vector3(0, 0, -s), Vector3.UP, Vector3.BACK, half)
	_zone(into, id, frames)


static func _zone(into: Dictionary, id: String, frames: Dictionary) -> void:
	var rule: Dictionary = data().zones[id]
	into[id] = {"name": str(rule.name), "max": int(rule.max), "width": float(rule.width), "sides": bool(rule.get("sides", false)),
		"glass": id in ["windshield", "rear_window"], "frames": frames}
