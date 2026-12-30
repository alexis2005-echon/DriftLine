class_name PropKits
extends RefCounted
## ENV-03: the prop kit library. Kits are data (data/prop_kits.json): a list of box / cylinder / pyramid parts with
## colours, or names a `source` GLB to bake instead. build() turns one into a low-poly ArrayMesh with baked vertex colour and ambient occlusion (MeshBuilder).
## tools/gen_props.gd bakes every kit to assets/props/<id>.res; mesh() uses the baked file when it exists and
## builds at run time otherwise. Rules per kit: under tri_cap triangles, one material, pivot on the ground, faces +Z.

const BAKED_DIR := "res://assets/props/"

static var _defs: Dictionary
static var _meshes := {}
static var _info := {}
static var _far_meshes := {}


static func definitions() -> Dictionary:
	if _defs.is_empty():
		_defs = JsonData.load_file("res://data/prop_kits.json")
	return _defs


static func ids() -> Array:
	return definitions().kits.keys()


static func tri_cap(id: String = "") -> int:
	var all := int(definitions().get("tri_cap", 300))
	return int(definitions().kits.get(id, {}).get("tri_cap", all))


## Builds a kit mesh from its definition. Returns {mesh, tris}.
static func build(kit_id: String) -> Dictionary:
	var kit: Dictionary = definitions().kits[kit_id]
	var mb := MeshBuilder.new()
	if kit.has("source"):
		_add_glb(mb, str(kit.source))
		return {"mesh": mb.commit(float(kit.get("ao", 0.25)), true), "tris": mb.tris}
	for p: Array in kit.parts:
		match str(p[0]):
			"box":
				if p.size() > 8:   # turned about its own centre: rx, ry, rz in degrees, order YXZ
					var turn := Basis.from_euler(Vector3(deg_to_rad(float(p[8])), deg_to_rad(float(p[9])), deg_to_rad(float(p[10]))), EULER_ORDER_YXZ)
					mb.box_turned(Vector3(p[1], p[2], p[3]), Vector3(p[4], p[5], p[6]), Color.html(str(p[7])), turn)
				else:
					mb.box(Vector3(p[1], p[2], p[3]), Vector3(p[4], p[5], p[6]), Color.html(str(p[7])))
			"ball":
				var colours: Array[Color] = []
				for hex: Variant in (p[8] if p[8] is Array else [p[8]]):
					colours.append(Color.html(str(hex)))
				mb.ball(Vector3(p[1], p[2], p[3]), float(p[4]), float(p[5]), int(p[6]), int(p[7]), colours)
			"cyl":
				mb.prism(float(p[1]), float(p[2]), float(p[3]), float(p[4]), float(p[5]), float(p[6]), int(p[7]), Color.html(str(p[8])))
			"pyr":
				mb.pyramid(Vector3(p[1], p[2], p[3]), float(p[4]), float(p[5]), float(p[6]), Color.html(str(p[7])))
			"gable":
				var gry := deg_to_rad(float(p[9])) if p.size() > 9 else 0.0
				mb.gable(Vector3(p[1], p[2], p[3]), float(p[4]), float(p[5]), float(p[6]), Color.html(str(p[7])), Color.html(str(p[8])), gry)
			"gambrel":
				var gmry := deg_to_rad(float(p[9])) if p.size() > 9 else 0.0
				mb.gambrel(Vector3(p[1], p[2], p[3]), float(p[4]), float(p[5]), float(p[6]), Color.html(str(p[7])), Color.html(str(p[8])), gmry)
			"clump":
				mb.clump(Vector3(p[1], p[2], p[3]), float(p[4]), float(p[5]), Color.html(str(p[6])), Color.html(str(p[7])), int(p[8]) if p.size() > 8 else 0)
			"jersey":
				var jstripe := Color.html(str(p[9])) if p.size() > 9 else Color(0, 0, 0, 0)
				mb.jersey(Vector3(p[1], p[2], p[3]), float(p[4]), float(p[5]), float(p[6]), float(p[7]), Color.html(str(p[8])), jstripe)
			"ring":
				mb.ring(Vector3(p[1], p[2], p[3]), float(p[4]), float(p[5]), float(p[6]), int(p[7]), Color.html(str(p[8])))
			"blade":
				mb.blade(Vector3(p[1], p[2], p[3]), deg_to_rad(float(p[4])), float(p[5]), float(p[6]), float(p[7]), float(p[8]), Color.html(str(p[9])))
			"bar":
				mb.bar(Vector3(p[1], p[2], p[3]), Vector3(p[4], p[5], p[6]), float(p[7]), float(p[8]), Color.html(str(p[9])))
	return {"mesh": mb.commit(0.35), "tris": mb.tris}


## Adds a GLB's visible triangles with the material colours as vertex colours (emissive materials get alpha 0.25, so
## they glow at night like the part kits), lowest point on y = 0. Collision nodes are dropped. A mesh under a physics
## body ("-rigid") is only used when the GLB has no other visible mesh (Cone).
static func _add_glb(mb: MeshBuilder, path: String) -> void:
	var scene := (load(path) as PackedScene).instantiate() as Node3D
	var visual: Array[MeshInstance3D] = []
	var rigid: Array[MeshInstance3D] = []
	for node: Node in scene.find_children("*", "MeshInstance3D", true, false):
		var under_body := false
		var p := node.get_parent()
		while p != null and p != scene:
			under_body = under_body or p is CollisionObject3D
			p = p.get_parent()
		if under_body:
			rigid.append(node)
		else:
			visual.append(node)
	var verts := PackedVector3Array()
	var colors := PackedColorArray()
	var low := INF
	for mi: MeshInstance3D in (rigid if visual.is_empty() else visual):
		var xf := mi.transform
		var p := mi.get_parent() as Node3D
		while p != null and p != scene:
			xf = p.transform * xf
			p = p.get_parent() as Node3D
		for s in mi.mesh.get_surface_count():
			var mat := mi.get_active_material(s) as BaseMaterial3D
			if mat.resource_name == "Collision":
				continue
			var col := mat.albedo_color
			col.a = 0.25 if mat.emission_enabled else 1.0
			var arr := mi.mesh.surface_get_arrays(s)
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
			for i in idx:
				var at := xf * v[i]
				low = minf(low, at.y)
				verts.append(at)
				colors.append(col)
	scene.free()
	var drop := Vector3(0, low, 0)
	for i in range(0, verts.size(), 3):
		mb.tri(verts[i] - drop, verts[i + 1] - drop, verts[i + 2] - drop, colors[i])


## The mesh to render: the baked .res when present, else built now. Cached.
static func mesh(kit_id: String) -> Mesh:
	if not _meshes.has(kit_id):
		var path := BAKED_DIR + kit_id + ".res"
		if ResourceLoader.exists(path):
			_meshes[kit_id] = load(path)
		else:
			_meshes[kit_id] = build(kit_id).mesh
	return _meshes[kit_id]


static func tris(kit_id: String) -> int:
	return mesh(kit_id).surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size() / 3


## Instance tint colours of a kit (empty = none).
static func tints(kit_id: String) -> Array[Color]:
	var out: Array[Color] = []
	for h in definitions().kits[kit_id].get("tint", []):
		out.append(Color.html(str(h)))
	return out


## Far-LOD stand-in: the size of the kit and its main colour. {size: Vector3, offset_y: float, color: Color}
static func proxy(kit_id: String) -> Dictionary:
	if not _info.has(kit_id):
		var aabb := mesh(kit_id).get_aabb()
		var col := Color(0.5, 0.5, 0.5)
		var best := 0.0
		var parts: Array = definitions().kits[kit_id].get("parts", [])
		if parts.is_empty():   # GLB kits: the average vertex colour
			var cols: PackedColorArray = mesh(kit_id).surface_get_arrays(0)[Mesh.ARRAY_COLOR]
			var sum := Vector3.ZERO
			for c in cols:
				sum += Vector3(c.r, c.g, c.b)
			sum /= maxi(cols.size(), 1)
			col = Color(sum.x, sum.y, sum.z)
		for p: Array in parts:
			var vol := 0.0
			match str(p[0]):
				"box":
					vol = float(p[4]) * float(p[5]) * float(p[6])
					if vol > best:
						best = vol
						col = Color.html(str(p[7]))
				"ball":
					vol = 4.0 * float(p[4]) * float(p[4]) * float(p[4]) * float(p[5])
					if vol > best:
						best = vol
						col = Color.html(str((p[8] as Array)[0] if p[8] is Array else p[8]))
				"cyl":
					vol = PI * float(p[5]) * float(p[5]) * float(p[4])
					if vol > best:
						best = vol
						col = Color.html(str(p[8]))
				"gable", "gambrel":
					vol = float(p[4]) * float(p[5]) * float(p[6]) * 0.5
					if vol > best:
						best = vol
						col = Color.html(str(p[7]))
				"clump":
					vol = 4.0 * float(p[4]) * float(p[4]) * float(p[4]) * float(p[5])
					if vol > best:
						best = vol
						col = Color.html(str(p[7]))
				"jersey":
					vol = float(p[4]) * float(p[5]) * float(p[6])
					if vol > best:
						best = vol
						col = Color.html(str(p[8]))
				"ring":
					vol = PI * (float(p[4]) * float(p[4]) - float(p[5]) * float(p[5])) * float(p[6])
					if vol > best:
						best = vol
						col = Color.html(str(p[8]))
		_info[kit_id] = {"size": aabb.size, "offset_y": aabb.position.y + aabb.size.y * 0.5, "center_x": aabb.position.x + aabb.size.x * 0.5, "center_z": aabb.position.z + aabb.size.z * 0.5, "color": col * 0.9}
	return _info[kit_id]


## Which stand-in shape a kit has far away: data/props.json far_shapes, a box unless listed.
static func far_shape(kit_id: String, table: Dictionary) -> String:
	for shape: String in table:
		if kit_id in (table[shape] as Array):
			return shape
	return "box"


## One stand-in shape, shared by every chunk: it fills a 1 x 1 x 1 box round the origin (the instance scales it to the
## kit's size), is white (the instance gives the colour) and has 24 triangles at most. `p`: data/props.json far_shape.
static func far_mesh(shape: String, p: Dictionary) -> ArrayMesh:
	if not _far_meshes.has(shape):
		var mb := MeshBuilder.new()
		match shape:
			"cylinder":
				mb.prism(0, 0, -0.5, 1.0, 0.5, 0.5, 6, Color.WHITE)
			"cone":
				mb.prism(0, 0, -0.5, 1.0, 0.5, 0.0, 6, Color.WHITE)
			"rounded":
				var waist := float(p.round_waist)
				mb.prism(0, 0, -0.5, waist, 0.5 * float(p.round_base), 0.5, 6, Color.WHITE)
				mb.prism(0, 0, -0.5 + waist, 1.0 - waist, 0.5, 0.0, 6, Color.WHITE)
			"pole":   # a thin post with a cross bar, not a slab the size of the kit's box
				mb.box(Vector3.ZERO, Vector3(float(p.post_width), 1.0, float(p.post_width)), Color.WHITE)
				mb.box(Vector3(0, 0.42, 0), Vector3(0.8, 0.03, float(p.post_width)), Color.WHITE)
			"sign":
				var from := float(p.board_from) - 0.5   # the board starts here; the post is under it
				mb.box(Vector3(0, (from - 0.5) * 0.5, 0), Vector3(float(p.post_width), from + 0.5, float(p.post_depth)), Color(0.55, 0.55, 0.55))
				mb.box(Vector3(0, (from + 0.5) * 0.5, 0), Vector3(1.0, 0.5 - from, 1.0), Color.WHITE, true)
			_:
				mb.box(Vector3.ZERO, Vector3.ONE, Color.WHITE)
		_far_meshes[shape] = mb.commit(0.0, true)
	return _far_meshes[shape]
