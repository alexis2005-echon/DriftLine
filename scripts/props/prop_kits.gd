class_name PropKits
extends RefCounted
## ENV-03: the prop kit library. Kits are data (data/prop_kits.json): a list of box / cylinder / pyramid parts with
## colours. build() turns one into a low-poly ArrayMesh with baked vertex colour and ambient occlusion (MeshBuilder).
## tools/gen_props.gd bakes every kit to assets/props/<id>.res; mesh() uses the baked file when it exists and
## builds at run time otherwise. Rules per kit: under tri_cap triangles, one material, pivot on the ground, faces +Z.

const BAKED_DIR := "res://assets/props/"

static var _defs: Dictionary
static var _meshes := {}
static var _info := {}


static func definitions() -> Dictionary:
	if _defs.is_empty():
		_defs = JsonData.load_file("res://data/prop_kits.json")
	return _defs


static func ids() -> Array:
	return definitions().kits.keys()


static func tri_cap() -> int:
	return int(definitions().get("tri_cap", 300))


## Builds a kit mesh from its definition. Returns {mesh, tris}.
static func build(kit_id: String) -> Dictionary:
	var kit: Dictionary = definitions().kits[kit_id]
	var mb := MeshBuilder.new()
	for p: Array in kit.parts:
		match str(p[0]):
			"box":
				mb.box(Vector3(p[1], p[2], p[3]), Vector3(p[4], p[5], p[6]), Color.html(str(p[7])))
			"cyl":
				mb.prism(float(p[1]), float(p[2]), float(p[3]), float(p[4]), float(p[5]), float(p[6]), int(p[7]), Color.html(str(p[8])))
			"pyr":
				mb.pyramid(Vector3(p[1], p[2], p[3]), float(p[4]), float(p[5]), float(p[6]), Color.html(str(p[7])))
	return {"mesh": mb.commit(0.35), "tris": mb.tris}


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


## Far-LOD stand-in: a box the size of the kit in its main colour. {size: Vector3, offset_y: float, color: Color}
static func proxy(kit_id: String) -> Dictionary:
	if not _info.has(kit_id):
		var aabb := mesh(kit_id).get_aabb()
		var col := Color(0.5, 0.5, 0.5)
		var best := 0.0
		for p: Array in definitions().kits[kit_id].parts:
			var vol := 0.0
			match str(p[0]):
				"box":
					vol = float(p[4]) * float(p[5]) * float(p[6])
					if vol > best:
						best = vol
						col = Color.html(str(p[7]))
				"cyl":
					vol = PI * float(p[5]) * float(p[5]) * float(p[4])
					if vol > best:
						best = vol
						col = Color.html(str(p[8]))
		_info[kit_id] = {"size": aabb.size, "offset_y": aabb.position.y + aabb.size.y * 0.5, "center_x": aabb.position.x + aabb.size.x * 0.5, "center_z": aabb.position.z + aabb.size.z * 0.5, "color": col * 0.9}
	return _info[kit_id]
