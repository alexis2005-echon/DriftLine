class_name ChunkedSurface
extends RefCounted
## MAP-05: one triangle soup cut into square chunks, so the camera only draws the road near it.

var chunk_m := 256.0
var _tools := {}   # Vector2i -> SurfaceTool


## The surface that takes a quad whose first corner is p (keep all six vertices of a quad on the same one).
func at(p: Vector3) -> SurfaceTool:
	var k := Vector2i(floori(p.x / chunk_m), floori(p.z / chunk_m))
	if not _tools.has(k):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_tools[k] = st
	return _tools[k]


## One MeshInstance3D per chunk under `parent`. draw_m > 0 hides a chunk whose centre is farther than
## draw_m plus its own half diagonal. Returns the triangle count.
func commit(parent: Node3D, mat: Material, lift: float, draw_m: float = 0.0, name_prefix: String = "Road") -> int:
	var tris := 0
	for k: Vector2i in _tools:
		tris += _commit_chunk(k, parent, mat, lift, draw_m, name_prefix)
	return tris


## The same, a few chunks a frame while a LoadPacer is active.
func commit_paced(parent: Node3D, mat: Material, lift: float, draw_m: float = 0.0, name_prefix: String = "Road") -> void:
	for k: Vector2i in _tools:
		if LoadPacer.due():
			await LoadPacer.frame()
		_commit_chunk(k, parent, mat, lift, draw_m, name_prefix)


func _commit_chunk(k: Vector2i, parent: Node3D, mat: Material, lift: float, draw_m: float, name_prefix: String) -> int:
	var mi := MeshInstance3D.new()
	mi.name = "%s_%d_%d" % [name_prefix, k.x, k.y]
	mi.mesh = (_tools[k] as SurfaceTool).commit()
	mi.material_override = mat
	mi.position.y = lift
	if draw_m > 0.0:
		mi.visibility_range_end = draw_m + chunk_m * 0.71
	parent.add_child(mi)
	return (mi.mesh as ArrayMesh).surface_get_array_len(0) / 3
