class_name CarFar
extends RefCounted
## A car as one mesh, for the distance at which its parts, decals and wheels cannot be told apart. Paint colours go into
## the vertices, so the whole body is one draw call. Materials that change in a race (tail lamps, police bar) keep their
## own surface. The engine swaps the two by distance (visibility ranges), for every camera.

const HYSTERESIS_M := 4.0
const SKIP: Array[StringName] = [&"Decals", &"Badges", &"TrunkName"]


static func fit(car: Node3D, distance: float) -> MeshInstance3D:
	var live: Array = [car.get_meta("tail_mat", null)]
	live.append_array(car.get_meta("bar", []))
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var own := {}   # live material -> [verts, normals]
	var parts := car.find_children("*", "MeshInstance3D", true, false)
	for node in parts:
		var mi := node as MeshInstance3D
		mi.visibility_range_end = distance
		mi.visibility_range_end_margin = HYSTERESIS_M
		if mi.name in SKIP or mi.mesh == null or not mi.visible:
			continue
		var xform := mi.transform
		var up := mi.get_parent()
		while up != car:
			xform = (up as Node3D).transform * xform
			up = up.get_parent()
		for s in mi.mesh.get_surface_count():
			var raw_mat := mi.get_active_material(s)
			var mat := raw_mat as BaseMaterial3D
			var arr := mi.mesh.surface_get_arrays(s)
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL] if arr[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
			var c: PackedColorArray = arr[Mesh.ARRAY_COLOR] if arr[Mesh.ARRAY_COLOR] != null else PackedColorArray()
			var index: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
			var count := index.size() if not index.is_empty() else v.size()
			var keep: bool = raw_mat != null and raw_mat in live
			var albedo := Color(0.5, 0.5, 0.5)
			var tinted := raw_mat == null
			if mat != null:
				albedo = mat.albedo_color
				tinted = mat.vertex_color_use_as_albedo
			elif raw_mat is ShaderMaterial:
				var sm := raw_mat as ShaderMaterial
				var p_col: Variant = sm.get_shader_parameter("albedo_color")
				if p_col is Color:
					albedo = p_col as Color
					tinted = false
				else:
					albedo = Color.WHITE
					tinted = true
			if keep and not own.has(raw_mat):
				own[raw_mat] = [PackedVector3Array(), PackedVector3Array()]
			for k in count:
				var i := index[k] if not index.is_empty() else k
				var at := xform * v[i]
				var normal := (xform.basis * (n[i] if not n.is_empty() else Vector3.UP)).normalized()
				if keep:
					own[raw_mat][0].append(at)
					own[raw_mat][1].append(normal)
				else:
					verts.append(at)
					normals.append(normal)
					var vc := c[i] if not c.is_empty() else Color.WHITE
					colors.append(albedo * Color(vc.r, vc.g, vc.b, 1.0) if tinted and not c.is_empty() else albedo)
	var mesh := ArrayMesh.new()
	if not verts.is_empty():
		var body := StandardMaterial3D.new()
		body.vertex_color_use_as_albedo = true
		body.vertex_color_is_srgb = true
		body.roughness = 0.7
		body.cull_mode = BaseMaterial3D.CULL_DISABLED   # kit parts are open shells
		_add(mesh, verts, normals, colors, body)
	for mat: Material in own:
		_add(mesh, own[mat][0], own[mat][1], PackedColorArray(), mat)
	var far := MeshInstance3D.new()
	far.name = &"Far"
	far.mesh = mesh
	far.visibility_range_begin = distance
	far.visibility_range_begin_margin = HYSTERESIS_M
	car.add_child(far)
	return far


static func _add(mesh: ArrayMesh, verts: PackedVector3Array, normals: PackedVector3Array, colors: PackedColorArray, mat: Material) -> void:
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = normals
	if not colors.is_empty():
		arr[Mesh.ARRAY_COLOR] = colors
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	mesh.surface_set_material(mesh.get_surface_count() - 1, mat)
