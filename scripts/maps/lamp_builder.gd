class_name LampBuilder
extends Node3D
## ENV-11: draws the street lamps: pole MultiMeshes per chunk and one additive mesh per chunk with the light pools and
## head glows. A pool vertex takes the strongest lamp, never the sum, so overlapping pools cannot blow out. Pools are
## built on the road mesh's own samples and lateral bands, so slopes and bridge humps never cut them off.

var amount := 0.0
var pools: Node3D
var poles: Node3D
var lamp_count := 0
var pole_count := 0
var tris := 0
const DEAD_MAX := 16      # as in lamp_light.gdshaderinc: the newest fallen lamps stay dark
var _dead_pools: Array[Vector4] = []
var _dead_bulbs: Array[Vector4] = []

var _t: Track
var _cfg: Dictionary
var _mat: ShaderMaterial        # pools: each pixel is lit once, however many roads overlap there
var _bulb_mat: ShaderMaterial   # head glows, drawn over the pools
var _lamps: Array[Dictionary] = []
var _grid := {}       # Vector2i -> Array of [pool centre, along / half length, across / half width, order], by road point
var _cell := 16.0
var _chunks := {}     # Vector2i -> [vertices, colours]
var _chunk_m := 128.0
var _falloff := 2.0


static func build(track: Track, low: bool) -> LampBuilder:
	var b := LampBuilder.new()
	b._run(track, low)
	return b


## The same, spread over frames while a LoadPacer is active.
static func build_paced(track: Track, low: bool) -> LampBuilder:
	var b := LampBuilder.new()
	await b._run(track, low)
	return b


## Share of the lamps that are on at this lamp glow (EnvPreset.lamp_glow: 0 by day, 1 at dusk, 1.6 at night).
static func amount_for(cfg: Dictionary, glow: float) -> float:
	return clampf((glow - float(cfg.on_from_glow)) / (float(cfg.on_to_glow) - float(cfg.on_from_glow)), 0.0, 1.0)


## A lamp that was knocked down: its pool of light and the glow at its head go out. Vector2.INF: all of them come back.
func darken(at: Vector2) -> void:
	if at == Vector2.INF:
		_dead_pools.clear()
		_dead_bulbs.clear()
	else:
		var hw := _t.road_width * 0.5
		for lamp: Dictionary in _lamps:
			if (lamp.pos as Vector2).distance_squared_to(at) < 0.25:
				var t: Vector2 = lamp.tangent
				var pool: Vector2 = lamp.road + Vector2(-t.y, t.x) * float(lamp.side) * hw * 0.45
				_dead_pools.append(Vector4(pool.x, pool.y, float(_cfg.pool_across_m), 0.0))
				_dead_bulbs.append(Vector4(lamp.head.x, lamp.head.z, float(_cfg.bulb_m) * 2.0, 0.0))
				break
	for pair: Array in [[_mat, _dead_pools], [_bulb_mat, _dead_bulbs]]:
		var list: Array = (pair[1] as Array).slice(-DEAD_MAX)
		(pair[0] as ShaderMaterial).set_shader_parameter("dead_count", list.size())
		list.resize(DEAD_MAX)
		(pair[0] as ShaderMaterial).set_shader_parameter("dead", list.map(func(v: Variant) -> Vector4: return Vector4.ZERO if v == null else v))


func set_glow(glow: float) -> void:
	amount = amount_for(_cfg, glow)
	for m: ShaderMaterial in [_mat, _bulb_mat]:
		m.set_shader_parameter("on_amount", amount)
	pools.visible = amount > 0.0


func _run(track: Track, low: bool) -> void:
	name = "StreetLamps"
	_t = track
	_cfg = LampPlacer.load_config()
	_mat = _material("lamp_pool")
	_bulb_mat = _material("lamp_bulb")
	pools = Node3D.new()
	pools.name = "Pools"
	pools.visible = false
	add_child(pools)
	poles = Node3D.new()
	poles.name = "Poles"
	add_child(poles)
	if LoadPacer.due():
		await LoadPacer.frame()
	_lamps = LampPlacer.place(track, _cfg)
	if LoadPacer.due():
		await LoadPacer.frame()
	lamp_count = _lamps.size()
	if _lamps.is_empty():
		return
	var along_r := float(_cfg.pool_along_m)
	var across_r := float(_cfg.pool_across_m)
	_cell = maxf(along_r, across_r) + 4.0
	_chunk_m = float(_cfg.chunk_m)
	_falloff = float(_cfg.pool_falloff)
	var hw := _t.road_width * 0.5
	for l in _lamps:
		var t: Vector2 = l.tangent
		var right := Vector2(-t.y, t.x)
		var entry := [l.road + right * float(l.side) * hw * 0.45, t / along_r, right / across_r, float(l.order)]
		_grid.get_or_add(Vector2i(floori(l.road.x / _cell), floori(l.road.y / _cell)), []).append(entry)
	await _build_pools()
	_commit(_mat)
	if LoadPacer.due():
		await LoadPacer.frame()
	_build_bulbs()
	_commit(_bulb_mat)
	_build_poles(int(_cfg.low_pole_step) if low else 1)


func _material(shader: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/%s.gdshader" % shader)
	m.set_shader_parameter("warm", Color.html(str(_cfg.colour)))
	m.set_shader_parameter("pool_strength", float(_cfg.pool_strength))
	m.set_shader_parameter("bulb_strength", float(_cfg.bulb_strength))
	return m


# --- pools ------------------------------------------------------------------

## The lamps around p, each as [pool centre, along, across, order].
func _near(p: Vector2) -> Array:
	var found: Array = []
	var c := Vector2i(floori(p.x / _cell), floori(p.y / _cell))
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			found.append_array(_grid.get(Vector2i(c.x + dx, c.y + dz), []))
	return found


## Vertex colour at p: the strongest lamp's light there (R) and its place in the wave (G).
func _light_at(p: Vector2, near: Array) -> Color:
	var best := 0.0
	var order := 0.0
	for l: Array in near:
		var d: Vector2 = p - l[0]
		var a: float = d.dot(l[1])
		var b: float = d.dot(l[2])
		var k := 1.0 - a * a - b * b
		if k > best:
			best = k
			order = l[3]
	return Color(pow(best, _falloff), order, 0.0)


func _build_pools() -> void:
	var hw := _t.road_width * 0.5
	var edge := hw + float(_cfg.pool_shoulder_m)
	var offs: Array[float] = [-edge]
	for k in 7:
		offs.append(-hw + hw * 2.0 * k / 6.0)
	offs.append(edge)
	var fades: Array[float] = []   # no hard edge at the shoulder
	for off in offs:
		fades.append(clampf((edge - absf(off)) / float(_cfg.pool_edge_fade_m), 0.0, 1.0))
	var y := Track.ROAD_LIFT + Track.LINE_Y + 0.06
	var step := float(_cfg.step_m)
	var across := offs.size()
	# the drawn roads, not the event's own: Police Pursuit drives a 6 m network whose straight pieces dip under the road mesh
	for path: PathSamples in _t.world_roads + _t.world_turns:
		if LoadPacer.due():
			await LoadPacer.frame()
		var edges := path.count if path.closed else path.count - 1
		var prev_j := -1
		var prev_b: Array[Vector3] = []
		var prev_cols: Array[Color] = []   # the last row of the previous sample, shared with this one
		for i in edges:
			var j := path.wrap_i(i + 1)
			var mid := (path.points[i] + path.points[j]) * 0.5
			var near := _near(mid)
			var length := path.points[i].distance_to(path.points[j])
			var reach := float(_cfg.pool_along_m) + edge + length
			if not near.any(func(l: Array) -> bool: return mid.distance_squared_to(l[0]) < reach * reach):
				continue
			var shared := prev_j == i
			var a: Array[Vector3] = []
			var b: Array[Vector3] = []
			for k in across:
				a.append(prev_b[k] if shared else _t._pt(path, i, offs[k], y))
				b.append(_t._pt(path, j, offs[k], y))
			var n := maxi(ceili(length / step), 1)
			var verts: Array[Vector3] = []   # (n + 1) rows of `across` points, lit once each
			var cols: Array[Color] = []
			if shared:
				verts.append_array(prev_b)
				cols.append_array(prev_cols)
			for f in range(1 if shared else 0, n + 1):
				for k in across:
					var q := a[k].lerp(b[k], float(f) / n)
					var col := _light_at(Vector2(q.x, q.z), near)
					if fades[k] < 1.0 and col.r > 0.0:   # the same value on every road that covers q, so junctions show no seam
						col.r *= clampf((edge - _t.road_index.distance(Vector2(q.x, q.z), edge)) / float(_cfg.pool_edge_fade_m), 0.0, 1.0)
					verts.append(q)
					cols.append(col)
			prev_j = j
			prev_b = b
			prev_cols = cols.slice(n * across)
			for f in n:
				for k in across - 1:
					var v0 := f * across + k
					var v2 := v0 + across
					if cols[v0].r + cols[v0 + 1].r + cols[v2].r + cols[v2 + 1].r <= 0.01:
						continue
					_tri(verts[v0], verts[v0 + 1], verts[v2], cols[v0], cols[v0 + 1], cols[v2])
					_tri(verts[v0 + 1], verts[v2 + 1], verts[v2], cols[v0 + 1], cols[v2 + 1], cols[v2])


## A small glowing diamond at every lamp head, seen from the race camera above.
func _build_bulbs() -> void:
	var r := float(_cfg.bulb_m) * 0.5
	for l in _lamps:
		var h: Vector3 = l.head
		var rim := Color(0.0, float(l.order), 1.0)
		var core := Color(1.0, float(l.order), 1.0)
		var tips: Array[Vector3] = [h + Vector3(r, 0, 0), h + Vector3(0, 0, r), h - Vector3(r, 0, 0), h - Vector3(0, 0, r)]
		for k in 4:
			_tri(h, tips[k], tips[(k + 1) % 4], core, rim, rim)


## Plain Arrays per chunk: they are shared by reference, so appending does not copy the chunk.
func _tri(a: Vector3, b: Vector3, c: Vector3, ca: Color, cb: Color, cc: Color) -> void:
	var key := Vector2i(floori(a.x / _chunk_m), floori(a.z / _chunk_m))
	var chunk: Array = _chunks.get(key, [])
	if chunk.is_empty():
		chunk = [[], []]
		_chunks[key] = chunk
	var v: Array = chunk[0]
	v.append(a)
	v.append(b)
	v.append(c)
	var col: Array = chunk[1]
	col.append(ca)
	col.append(cb)
	col.append(cc)
	tris += 1


func _commit(mat: ShaderMaterial) -> void:
	for key: Vector2i in _chunks:
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array(_chunks[key][0])
		arrays[Mesh.ARRAY_COLOR] = PackedColorArray(_chunks[key][1])
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = float(_cfg.cull_m) + float(_cfg.chunk_m)
		pools.add_child(mi)
	_chunks.clear()


# --- poles ------------------------------------------------------------------

## The heads are dark here (glow 0): the bulb glow above switches them on one after another.
func _near_road(p: Vector2) -> bool:
	var m := float(SmackIndex.config().same_on_every_quality_within_m)
	if _t.surface != null:
		return _t.surface.distance(p) <= m
	var hw := _t.road_width * 0.5
	return _t.road_index.distance(p, hw + m + 1.0) <= hw + m


func _build_poles(step: int) -> void:
	var size := float(_cfg.pole_chunk_m)
	var groups := {}
	var ids := {}   # the same chunks: the lamp's id in the smack index
	var k := 0
	for l in _lamps:
		if not bool(l.pole):
			continue
		# what a car can hit is the same on every setting: a post by the road is always drawn
		if k % step == 0 or _near_road(l.pos):
			var xf := Transform3D(Basis(Vector3.UP, float(l.yaw)), Vector3(l.pos.x, l.y, l.pos.y))
			groups.get_or_add(Vector2i(floori(l.pos.x / size), floori(l.pos.y / size)), []).append(xf)
			if _t.smacks != null:   # the post only, not the arm over the road
				var thing := _t.smacks.add_kit("street_lamp", l.pos, float(l.y), 0.0, 1.0, AABB(Vector3(-0.2, 0.0, -0.2), Vector3(0.4, 1.0, 0.4)))
				ids.get_or_add(Vector2i(floori(l.pos.x / size), floori(l.pos.y / size)), []).append(thing)
			pole_count += 1
		k += 1
	if pole_count == 0:
		return
	var kit := str(_cfg.maps.get(_t.map_id, {}).get("kit", "street_lamp"))
	var mesh := PropKits.mesh(kit)
	var mat := EnvMaterials.prop(0.0, EnvMaterials.family_of(kit))
	for key: Vector2i in groups:
		var items: Array = groups[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = items.size()
		for i in items.size():
			mm.set_instance_transform(i, items[i])
			if ids.has(key):
				_t.smacks.draws(int(ids[key][i]), mm, i, mat, items[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = mat
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.visibility_range_end = float(_cfg.cull_m) + size * 0.5
		poles.add_child(mmi)
		tris += PropKits.tris(kit) * items.size()
