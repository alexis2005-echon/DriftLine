class_name MapBuilder
extends RefCounted
## MAP-04: builds the visible world of a map under a Track node: chunked terrain meshes (draw distance from the
## quality preset), flat water, buildings and trees in chunked MultiMeshes, brake-marker posts.
## Everything is placeholder low-poly with vertex colours (no textures). Returns triangle statistics.

const CHUNK_CELLS := 32
const MM_CELL := 256.0

var _track: Track
var _terrain: TerrainMap
var _def: Dictionary
var _far := 500.0
var _step := 1
var _tree_density := 1.0
var _stats := {"terrain_tris": 0, "water_tris": 0, "building_tris": 0, "tree_tris": 0, "tree_count": 0, "building_count": 0, "chunks": 0}
var _blocked := PackedByteArray()


static func build(track: Track, def: Dictionary, terrain: TerrainMap) -> Dictionary:
	var b := MapBuilder.new()
	return b._run(track, def, terrain)


func _run(track: Track, def: Dictionary, terrain: TerrainMap) -> Dictionary:
	_track = track
	_terrain = terrain
	_def = def
	var physics := _physics()
	var perf: Dictionary = physics.get("perf", {})
	_far = float(physics.get("camera", {}).get("far", 500.0)) + 60.0
	_step = int(perf.get("terrain_step", 1))
	_tree_density = float(perf.get("tree_density", 1.0))
	_make_blocked_mask()
	_build_terrain()
	_build_water()
	_build_buildings()
	_build_trees()
	_build_brake_markers()
	return _stats


# --- terrain ------------------------------------------------------------------------------

## Config.physics without a compile-time reference to the autoload (this script also loads in --script tools).
func _physics() -> Dictionary:
	var root := (Engine.get_main_loop() as SceneTree).root
	var cfg := root.get_node_or_null("Config")
	return cfg.physics if cfg != null else {}


func _palette() -> Dictionary:
	match str(_def.environment):
		"dirt": return {"low": Color(0.62, 0.50, 0.33), "high": Color(0.52, 0.42, 0.30)}
		"mountain": return {"low": Color(0.30, 0.46, 0.27), "high": Color(0.52, 0.50, 0.46)}
		"city": return {"low": Color(0.36, 0.50, 0.32), "high": Color(0.40, 0.52, 0.34)}
	return {"low": Color(0.36, 0.55, 0.30), "high": Color(0.45, 0.52, 0.36)}


func _vertex_color(h: float, slope_n: float, pal: Dictionary) -> Color:
	var base: Color = pal.low.lerp(pal.high, clampf((h - _terrain.water_level) / 60.0, 0.0, 1.0))
	if h < _terrain.water_level + 1.6:
		base = base.lerp(Color(0.78, 0.72, 0.52), 0.85)      # beach / river bank
	var steep := smoothstep(0.90, 0.78, slope_n)                 # normal.y below ~0.82 (35 deg) = rock
	return base.lerp(Color(0.46, 0.43, 0.41), steep)


func _material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 1.0
	return m


func _build_terrain() -> void:
	var mat := _material()
	var pal := _palette()
	var cell := _terrain.cell_m
	var step := maxi(_step, 1)
	var cx_n := ceili(float(_terrain.cols) / CHUNK_CELLS)
	var cz_n := ceili(float(_terrain.rows) / CHUNK_CELLS)
	for cz in cz_n:
		for cx in cx_n:
			var c0 := cx * CHUNK_CELLS
			var r0 := cz * CHUNK_CELLS
			var c1 := mini(c0 + CHUNK_CELLS, _terrain.cols)
			var r1 := mini(r0 + CHUNK_CELLS, _terrain.rows)
			var nc := ceili(float(c1 - c0) / step)
			var nr := ceili(float(r1 - r0) / step)
			var verts := PackedVector3Array()
			var norms := PackedVector3Array()
			var cols_ := PackedColorArray()
			verts.resize((nc + 1) * (nr + 1))
			norms.resize(verts.size())
			cols_.resize(verts.size())
			var k := 0
			for j in nr + 1:
				var z := minf((r0 + j * step) * cell, _terrain.size_m.y - 0.01)
				for i in nc + 1:
					var x := minf((c0 + i * step) * cell, _terrain.size_m.x - 0.01)
					var h := _terrain.height_at(x, z)
					var e := cell * step
					var n := Vector3(_terrain.height_at(x - e, z) - _terrain.height_at(x + e, z), 2.0 * e, _terrain.height_at(x, z - e) - _terrain.height_at(x, z + e)).normalized()
					verts[k] = Vector3(x, h, z)
					norms[k] = n
					cols_[k] = _vertex_color(h, n.y, pal)
					k += 1
			var idx := PackedInt32Array()
			idx.resize(nc * nr * 6)
			var q := 0
			for j in nr:
				for i in nc:
					var v00 := j * (nc + 1) + i
					idx[q] = v00
					idx[q + 1] = v00 + 1
					idx[q + 2] = v00 + nc + 1
					idx[q + 3] = v00 + 1
					idx[q + 4] = v00 + nc + 2
					idx[q + 5] = v00 + nc + 1
					q += 6
			var arrays := []
			arrays.resize(Mesh.ARRAY_MAX)
			arrays[Mesh.ARRAY_VERTEX] = verts
			arrays[Mesh.ARRAY_NORMAL] = norms
			arrays[Mesh.ARRAY_COLOR] = cols_
			arrays[Mesh.ARRAY_INDEX] = idx
			var mesh := ArrayMesh.new()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			var mi := MeshInstance3D.new()
			mi.mesh = mesh
			mi.material_override = mat
			mi.visibility_range_end = _far
			mi.visibility_range_end_margin = 20.0
			_track.add_child(mi)
			_stats.terrain_tris += idx.size() / 3
			_stats.chunks += 1


# --- water --------------------------------------------------------------------------------

func _build_water() -> void:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.20, 0.45, 0.72, 0.72)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.25
	var cell := _terrain.cell_m
	var cx_n := ceili(float(_terrain.cols) / CHUNK_CELLS)
	var cz_n := ceili(float(_terrain.rows) / CHUNK_CELLS)
	for cz in cz_n:
		for cx in cx_n:
			var c0 := cx * CHUNK_CELLS
			var r0 := cz * CHUNK_CELLS
			var c1 := mini(c0 + CHUNK_CELLS, _terrain.cols)
			var r1 := mini(r0 + CHUNK_CELLS, _terrain.rows)
			var verts := PackedVector3Array()
			var idx := PackedInt32Array()
			for r in range(r0, r1):
				var c := c0
				while c < c1:
					if _terrain.water[r * _terrain.cols + c] == 0:
						c += 1
						continue
					var start := c
					while c < c1 and _terrain.water[r * _terrain.cols + c] == 1:
						c += 1
					var y := _terrain.water_level - 0.15
					var b := verts.size()
					verts.append(Vector3(start * cell, y, r * cell))
					verts.append(Vector3(c * cell, y, r * cell))
					verts.append(Vector3(start * cell, y, (r + 1) * cell))
					verts.append(Vector3(c * cell, y, (r + 1) * cell))
					idx.append_array([b, b + 1, b + 2, b + 1, b + 3, b + 2])
			if verts.is_empty():
				continue
			var arrays := []
			arrays.resize(Mesh.ARRAY_MAX)
			arrays[Mesh.ARRAY_VERTEX] = verts
			arrays[Mesh.ARRAY_INDEX] = idx
			var mesh := ArrayMesh.new()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			var mi := MeshInstance3D.new()
			mi.mesh = mesh
			mi.material_override = m
			mi.visibility_range_end = _far
			_track.add_child(mi)
			_stats.water_tris += idx.size() / 3


# --- blocked mask: where trees must not grow (roads, buildings) ---------------------------------

func _make_blocked_mask() -> void:
	_blocked.resize(_terrain.cols * _terrain.rows)
	var cell := _terrain.cell_m
	var reach := _track.road_width * 0.5 + 8.0
	var rc := int(ceil(reach / cell))
	for path: PathSamples in _track.roads:
		for i in range(0, path.count, maxi(1, int(cell * 2.0 / path.ds))):
			var p := path.points[i]
			var cc := int(p.x / cell)
			var cr := int(p.y / cell)
			for r in range(maxi(cr - rc, 0), mini(cr + rc + 1, _terrain.rows)):
				for c in range(maxi(cc - rc, 0), mini(cc + rc + 1, _terrain.cols)):
					if Vector2((c + 0.5) * cell, (r + 0.5) * cell).distance_squared_to(p) <= reach * reach:
						_blocked[r * _terrain.cols + c] = 1
	var m := MapPack.mpp(_def)
	for b: Array in _def.buildings_px:
		var x0 := (float(b[0]) * m - 4.0) / cell
		var z0 := (float(b[1]) * m - 4.0) / cell
		var x1 := (float(b[0] + b[2]) * m + 4.0) / cell
		var z1 := (float(b[1] + b[3]) * m + 4.0) / cell
		for r in range(maxi(int(z0), 0), mini(int(z1) + 1, _terrain.rows)):
			for c in range(maxi(int(x0), 0), mini(int(x1) + 1, _terrain.cols)):
				_blocked[r * _terrain.cols + c] = 1


func is_blocked(x: float, z: float) -> bool:
	var c := int(x / _terrain.cell_m)
	var r := int(z / _terrain.cell_m)
	if c < 0 or r < 0 or c >= _terrain.cols or r >= _terrain.rows:
		return true
	return _blocked[r * _terrain.cols + c] == 1


# --- chunked MultiMesh helper --------------------------------------------------------------

func _add_multimesh(mesh: Mesh, groups: Dictionary, mat: Material) -> void:
	for key in groups:
		var items: Array = groups[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = mesh
		mm.instance_count = items.size()
		for i in items.size():
			mm.set_instance_transform(i, items[i].t)
			mm.set_instance_color(i, items[i].c)
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = mat
		mmi.visibility_range_end = _far
		_track.add_child(mmi)


static func _key(x: float, z: float) -> Vector2i:
	return Vector2i(int(x / MM_CELL), int(z / MM_CELL))


func _box_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var h := 0.5
	var c := [Vector3(-h, -h, -h), Vector3(h, -h, -h), Vector3(h, h, -h), Vector3(-h, h, -h), Vector3(-h, -h, h), Vector3(h, -h, h), Vector3(h, h, h), Vector3(-h, h, h)]
	for f in [[0, 1, 2, 3], [5, 4, 7, 6], [4, 0, 3, 7], [1, 5, 6, 2], [3, 2, 6, 7], [4, 5, 1, 0]]:
		for t in [[0, 1, 2], [0, 2, 3]]:
			for v in t:
				st.add_vertex(c[f[v]])
	st.generate_normals()
	return st.commit()


func _roof_mesh() -> ArrayMesh:
	# pitched roof prism, ridge along X, base 1 x 1, height 1 (origin at the base centre)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var a := Vector3(-0.5, 0, -0.5)
	var b := Vector3(0.5, 0, -0.5)
	var c := Vector3(0.5, 0, 0.5)
	var d := Vector3(-0.5, 0, 0.5)
	var r0 := Vector3(-0.5, 1, 0)
	var r1 := Vector3(0.5, 1, 0)
	for tri in [[a, b, r1], [a, r1, r0], [d, r0, r1], [d, r1, c], [a, r0, d], [b, c, r1]]:
		for v: Vector3 in tri:
			st.add_vertex(v)
	st.generate_normals()
	return st.commit()


func _flat_material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 1.0
	return m


# --- buildings ------------------------------------------------------------------------------

func _build_buildings() -> void:
	var blds: Array = _def.buildings_px
	if blds.is_empty():
		return
	var m := MapPack.mpp(_def)
	var walls := {}
	var roofs := {}
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(_def.id))
	for b: Array in blds:
		var w := float(b[2]) * m
		var d := float(b[3]) * m
		var cx := float(b[0]) * m + w * 0.5
		var cz := float(b[1]) * m + d * 0.5
		if _terrain.is_water(cx, cz) or _terrain.is_cliff(cx, cz):
			continue
		var floors := int(b[4])
		var y0 := _terrain.height_at(cx, cz)
		var key := _key(cx, cz)
		if floors > 1:
			var hgt := floors * 3.3
			var shade := clampf(0.42 + floors * 0.035, 0.4, 0.9)
			var col := Color(shade * 0.85, shade * 0.9, shade, 1.0).lerp(Color(0.6, 0.55, 0.5), rng.randf() * 0.35)
			walls.get_or_add(key, []).append({"t": Transform3D(Basis.from_scale(Vector3(w, hgt, d)), Vector3(cx, y0 + hgt * 0.5, cz)), "c": col})
			_stats.building_tris += 12
		else:
			var hgt := 3.2
			var col := Color.from_hsv(rng.randf_range(0.02, 0.14), rng.randf_range(0.1, 0.35), rng.randf_range(0.8, 0.95))
			walls.get_or_add(key, []).append({"t": Transform3D(Basis.from_scale(Vector3(w, hgt, d)), Vector3(cx, y0 + hgt * 0.5, cz)), "c": col})
			var basis := Basis.from_scale(Vector3(w * 1.15, 2.2, d * 1.15))
			if w < d:
				basis = Basis(Vector3.UP, PI * 0.5) * Basis.from_scale(Vector3(d * 1.15, 2.2, w * 1.15))
			roofs.get_or_add(key, []).append({"t": Transform3D(basis, Vector3(cx, y0 + hgt, cz)), "c": Color(0.52, 0.22, 0.16).lerp(Color(0.3, 0.3, 0.34), rng.randf() * 0.5)})
			_stats.building_tris += 12 + 8
		_stats.building_count += 1
	var mat := _flat_material()
	_add_multimesh(_box_mesh(), walls, mat)
	_add_multimesh(_roof_mesh(), roofs, mat)


# --- trees -----------------------------------------------------------------------------------

func _tree_mesh(biome: String) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var trunk := Color(0.36, 0.25, 0.16)
	var leaf := Color(0.16, 0.38, 0.18)
	var sides := 6
	var tris := 0
	match biome:
		"palm":
			leaf = Color(0.30, 0.6, 0.25)
			_prism(st, 0.0, 3.4, 0.25, 0.18, trunk, 5)
			_prism(st, 3.2, 0.5, 1.9, 0.2, leaf, 6)
		"street", "suburb":
			leaf = Color(0.28, 0.55, 0.24)
			_prism(st, 0.0, 1.6, 0.3, 0.25, trunk, 5)
			_prism(st, 1.4, 1.6, 1.5, 0.4, leaf, 6)
			_prism(st, 2.6, 1.3, 1.0, 0.1, leaf.lightened(0.1), 6)
		_:
			_prism(st, 0.0, 1.2, 0.3, 0.25, trunk, 5)
			_prism(st, 1.0, 2.6, 1.7, 0.1, leaf, sides)
			_prism(st, 2.8, 2.4, 1.2, 0.05, leaf.lightened(0.08), sides)
	st.generate_normals()
	return st.commit()


## Truncated cone (or cylinder) from y0, height h, bottom radius r0, top radius r1.
func _prism(st: SurfaceTool, y0: float, h: float, r0: float, r1: float, col: Color, sides: int) -> void:
	for i in sides:
		var a0 := TAU * i / sides
		var a1 := TAU * (i + 1) / sides
		var b0 := Vector3(cos(a0) * r0, y0, sin(a0) * r0)
		var b1 := Vector3(cos(a1) * r0, y0, sin(a1) * r0)
		var t0 := Vector3(cos(a0) * r1, y0 + h, sin(a0) * r1)
		var t1 := Vector3(cos(a1) * r1, y0 + h, sin(a1) * r1)
		for v in [b0, t0, b1, b1, t0, t1]:
			st.set_color(col)
			st.add_vertex(v)
		var top := Vector3(0, y0 + h, 0)
		for v in [t0, top, t1]:
			st.set_color(col)
			st.add_vertex(v)


func _build_trees() -> void:
	var tr: Dictionary = _def.get("trees", {})
	var density := float(tr.get("density_per_km2", 0.0)) * _tree_density
	if density <= 0.0:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(_def.id)) + 17
	var cell := 20.0
	var p_cell := minf(density * cell * cell / 1000000.0, 1.0)
	var groups := {}
	var count := 0
	var nx := int(_terrain.size_m.x / cell)
	var nz := int(_terrain.size_m.y / cell)
	for j in nz:
		for i in nx:
			if rng.randf() > p_cell:
				continue
			var x := (i + rng.randf()) * cell
			var z := (j + rng.randf()) * cell
			if is_blocked(x, z) or _terrain.is_water(x, z) or _terrain.is_cliff(x, z):
				continue
			var h := _terrain.height_at(x, z)
			if h < _terrain.water_level + 1.2:
				continue
			var s := rng.randf_range(0.8, 1.5)
			var basis := Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(Vector3(s, s * rng.randf_range(0.9, 1.3), s))
			groups.get_or_add(_key(x, z), []).append({"t": Transform3D(basis, Vector3(x, h - 0.1, z)), "c": Color.WHITE.lerp(Color(0.8, 0.9, 0.7), rng.randf())})
			count += 1
	var mesh := _tree_mesh(str(tr.get("biome", "pine")))
	_add_multimesh(mesh, groups, _flat_material())
	_stats.tree_count = count
	_stats.tree_tris = count * (mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3


# --- AI brake markers (posts beside the road, before tight corners) ------------------------------

func _build_brake_markers() -> void:
	var s_list := _track.brake_markers
	if s_list.is_empty():
		return
	var main := _track.main
	var mesh := _box_mesh()
	var items: Array = []
	var hw := _track.road_width * 0.5
	for s in s_list:
		var h := main.heading_at_s(s)
		var right := Vector2(cos(h), sin(h))
		var p := main.pos_at_s(s) + right * (hw + 1.4)
		var y := _terrain.height_at(p.x, p.y)
		items.append({"t": Transform3D(Basis.from_scale(Vector3(0.5, 1.6, 0.5)), Vector3(p.x, y + 0.8, p.y)), "c": Color(1.0, 0.25, 0.2)})
		var p2 := main.pos_at_s(s) - right * (hw + 1.4)
		items.append({"t": Transform3D(Basis.from_scale(Vector3(0.5, 1.6, 0.5)), Vector3(p2.x, _terrain.height_at(p2.x, p2.y) + 0.8, p2.y)), "c": Color(1.0, 0.25, 0.2)})
	_add_multimesh(mesh, {Vector2i(0, 0): items}, _flat_material())
