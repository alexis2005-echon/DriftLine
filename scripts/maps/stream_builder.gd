class_name StreamBuilder
extends RefCounted
## MAP-10: a mountain lake and the river that runs down from it (map JSON key "streams": {width_m, line [[x, y, height_m]],
## lake {px, h}}). The water of the other maps is one flat level; this follows its bed, and turns white where it falls.

const FALL_SLOPE := 0.35       # steeper than this is a waterfall


static func build(track: Track, mat: Material, far: float) -> int:
	var def: Dictionary = track.map_def.get("streams", {})
	if def.is_empty():
		return 0
	var m := MapPack.mpp(track.map_def)
	var lake := PackedVector2Array()
	for q: Array in def.lake.px:
		lake.append(Vector2(q[0], q[1]) * m)
	var verts := PackedVector3Array()
	var cols := PackedColorArray()
	for q in lake:
		verts.append(Vector3(q.x, float(def.lake.h), q.y))
		cols.append(Color(0.0, 0.25, 0.0))
	var tris := 0
	var idx := Geometry2D.triangulate_polygon(lake)
	if not idx.is_empty():
		tris += _add(track, mat, far + 400.0, verts, cols, idx)
	var line := points(track.map_def)
	var half := float(def.width_m) * 0.5
	var from := 0
	while from < line.size() - 1:      # pieces of 24 stations, so that far ones are not drawn
		verts = PackedVector3Array()
		cols = PackedColorArray()
		idx = PackedInt32Array()
		var to := mini(from + 24, line.size() - 1)
		for i in range(from, to + 1):
			var a := line[maxi(i - 1, 0)]
			var b := line[mini(i + 1, line.size() - 1)]
			var d := Vector2(b.x - a.x, b.z - a.z)
			var white := smoothstep(FALL_SLOPE * 0.5, FALL_SLOPE, absf(b.y - a.y) / maxf(d.length(), 0.1))
			var n := Vector2(-d.y, d.x).normalized()
			for k in 5:
				var o := (k - 2) * 0.5
				verts.append(line[i] + Vector3(n.x, 0, n.y) * o * half)
				cols.append(Color(maxf(white, 0.7 if absf(o) > 0.9 else 0.0), maxf(white, 0.35 + 0.65 * absf(o)), 0.0))
			if i > from:
				var v := (i - from) * 5
				for k in 4:
					idx.append_array([v + k, v + k - 5, v + k + 1, v + k + 1, v + k - 5, v + k - 4])
		tris += _add(track, mat, far, verts, cols, idx)
		from = to
	return tris


## The river's middle line in world metres.
static func points(def: Dictionary) -> PackedVector3Array:
	var out := PackedVector3Array()
	var m := MapPack.mpp(def)
	for q: Array in def.get("streams", {}).get("line", []):
		out.append(Vector3(float(q[0]) * m, float(q[2]), float(q[1]) * m))
	return out


static func _add(track: Track, mat: Material, far: float, verts: PackedVector3Array, cols: PackedColorArray, idx: PackedInt32Array) -> int:
	for i in range(0, idx.size(), 3):    # every triangle faces the sky
		if (verts[idx[i + 1]] - verts[idx[i]]).cross(verts[idx[i + 2]] - verts[idx[i]]).y > 0.0:
			var k := idx[i + 1]
			idx[i + 1] = idx[i + 2]
			idx[i + 2] = k
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mi := MeshInstance3D.new()
	mi.name = "Stream"
	mi.mesh = mesh
	mi.material_override = mat
	mi.visibility_range_end = far
	track.world_root.add_child(mi)
	return idx.size() / 3
