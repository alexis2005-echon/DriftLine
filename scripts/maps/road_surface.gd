class_name RoadSurface
extends RefCounted
## MAP-09: the one road surface of a map, cut by tools/build_roads.py from the merged outline of every road, turn, exit road
## and parking lot. No piece overlaps another, so a junction has no seams, patches or stacked lines. The triangles are cut
## along the terrain mesh's own triangles: draped here, the road lies exactly parallel to the ground.
## Also the distance to the road edge (collision), the parking lots and the closed exit roads.

enum { BODY, SHOULDER, KERB_A, KERB_B, TRAP, EDGE, CENTRE, WHITE, LOT }

const BARRIER_FACE_M := 0.9    # the exit barrier's drawn blocks, from and to, past the exit point: the wall is just that
const BARRIER_DEPTH_M := 1.5
const RANGE_M := 16.0          # what the distance image covers each way
const ROLES := [0.0, 4.0, 3.0, 3.0, 4.0, 1.0, 1.0, 1.0, 0.0]     # road.gdshader roles
const Y := [0.05, 0.05, 0.07, 0.07, 0.05, 0.08, 0.08, 0.085, 0.05]   # metres over the ground, before Track.ROAD_LIFT
const SINK_M := 0.2            # the outer edge of the shoulder dips into the ground
const RAIL := Color(0.20, 0.21, 0.25)
const RAIL_TOP := Color(0.36, 0.37, 0.43)
const CAR_HALF := Vector2(1.25, 2.5)
const CAR_CELL_M := 4.0

var data: Dictionary
var stats: Dictionary
var extra := PackedVector2Array()       # paved ground away from every centre line (lots, wide junctions)
var exits: Array[Dictionary] = []       # {at, dir (out of the map), half}
var lots: Array[Dictionary] = []        # {c (on the road centre), u (away from the road), w, d}
var cars: Array[Vector3] = []           # parked: x, z, yaw (rad)
var _car_cells := {}                    # Vector2i -> PackedInt32Array of the parked cars that reach that cell
var _sd := PackedByteArray()
var _w := 0
var _h := 0
var _step := 1.0
var _t: Track
var _corner := {}


static func path_for(map_id: String) -> String:
	return MapPack.DIR + map_id + "_roads.json"


static func load_map(def: Dictionary, half_width: float) -> RoadSurface:
	if not FileAccess.file_exists(path_for(str(def.id))):
		return null
	var s := RoadSurface.new()
	s.data = JsonData.load_file(path_for(str(def.id)))
	s.stats = s.data.stats
	var img := MapPack._image(MapPack.DIR + str(def.id) + "_surface.png")
	img.convert(Image.FORMAT_L8)
	s._sd = img.get_data()
	s._w = img.get_width()
	s._h = img.get_height()
	s._step = float(s.data.cell_m) * 0.5
	for q: Array in s.data.extra:
		s.extra.append(Vector2(q[0], q[1]))
	for c: Array in s.data.cars:
		s.cars.append(Vector3(c[0], c[1], deg_to_rad(float(c[2]))))
	var m := MapPack.mpp(def)
	for e: Dictionary in def.get("exit_roads", []):
		var yaw := deg_to_rad(float(e.barrier_yaw))
		s.exits.append({"at": Vector2(e.barrier_px[0], e.barrier_px[1]) * m, "dir": Vector2(sin(yaw), -cos(yaw)), "half": half_width + 2.6})
	for l: Dictionary in def.get("parking_lots", []):
		var p: Array = l.px.map(func(q: Array) -> Vector2: return Vector2(q[0], q[1]) * m)
		var c := Vector2(l.entrance_px[0], l.entrance_px[1]) * m
		var u: Vector2 = ((p[2] + p[3]) * 0.5 - (p[0] + p[1]) * 0.5).normalized()
		s.lots.append({"c": c, "u": u, "w": p[0].distance_to(p[1]), "d": ((p[2] + p[3]) * 0.5 - c).dot(u)})
	return s


## Metres from p to the edge of the paved surface: negative on it, up to RANGE_M beyond it.
func distance(p: Vector2) -> float:
	var fx := clampf(p.x / _step - 0.5, 0.0, _w - 1.001)
	var fy := clampf(p.y / _step - 0.5, 0.0, _h - 1.001)
	var x := int(fx)
	var y := int(fy)
	var i := y * _w + x
	var tx := fx - x
	var a := lerpf(_sd[i], _sd[i + 1], tx)
	var b := lerpf(_sd[i + _w], _sd[i + _w + 1], tx)
	return (lerpf(a, b, fy - y) / 127.5 - 1.0) * RANGE_M


## Unit vector towards the road, at p near its edge.
func inward(p: Vector2) -> Vector2:
	var e := 1.5
	var g := Vector2(distance(p + Vector2(e, 0)) - distance(p - Vector2(e, 0)), distance(p + Vector2(0, e)) - distance(p - Vector2(0, e)))
	return -g.normalized() if g.length() > 0.05 else Vector2.ZERO


## The exit road barrier whose wall holds p, or -1.
func exit_at(p: Vector2) -> int:
	for i in exits.size():
		var rel: Vector2 = p - exits[i].at
		var along := rel.dot(exits[i].dir)
		if along >= BARRIER_FACE_M and along <= BARRIER_DEPTH_M and absf(rel.cross(exits[i].dir)) <= float(exits[i].half):
			return i
	return -1


## Files the parked cars by ground cell, so that a lookup does not walk every car of the map. Done once.
func index_solids() -> void:
	if not _car_cells.is_empty():
		return
	var r := CAR_HALF.length()
	for i in cars.size():
		for x in range(floori((cars[i].x - r) / CAR_CELL_M), floori((cars[i].x + r) / CAR_CELL_M) + 1):
			for y in range(floori((cars[i].y - r) / CAR_CELL_M), floori((cars[i].y + r) / CAR_CELL_M) + 1):
				_car_cells.get_or_add(Vector2i(x, y), PackedInt32Array()).append(i)


## True when an exit barrier or a parked car may be within r of p.
func solid_near(p: Vector2, r: float) -> bool:
	for e in exits:
		if p.distance_to(e.at) <= BARRIER_DEPTH_M + float(e.half) + r:
			return true
	index_solids()
	for x in range(floori((p.x - r) / CAR_CELL_M), floori((p.x + r) / CAR_CELL_M) + 1):
		for y in range(floori((p.y - r) / CAR_CELL_M), floori((p.y + r) / CAR_CELL_M) + 1):
			if _car_cells.has(Vector2i(x, y)):
				return true
	return false


## The parked car that p touches, or -1.
func car_at(p: Vector2) -> int:
	index_solids()
	var here: PackedInt32Array = _car_cells.get(Vector2i(floori(p.x / CAR_CELL_M), floori(p.y / CAR_CELL_M)), PackedInt32Array())
	if here.is_empty():
		return -1
	for l in lots:
		var rel: Vector2 = p - l.c
		if rel.dot(l.u) < 7.0 or rel.length_squared() > 2500.0:
			continue
		for i in here:
			var q := (p - Vector2(cars[i].x, cars[i].y)).rotated(-cars[i].z)
			if absf(q.x) <= CAR_HALF.x and absf(q.y) <= CAR_HALF.y:
				return i
		break
	return -1


# --- the mesh -----------------------------------------------------------------------------------

func _corner_y(i: int, j: int) -> float:
	var k := j * 100000 + i
	if not _corner.has(k):
		var tr := _t.terrain
		_corner[k] = tr.height_at(minf(i * tr.cell_m, tr.size_m.x - 0.01), minf(j * tr.cell_m, tr.size_m.y - 0.01))
	return _corner[k]


## Height of the terrain MESH at (x, z) (two flat triangles per cell); the deck on a bridge.
func ground_y(x: float, z: float) -> float:
	if (_t.deck != null or not _t.bridges.is_empty()) and _t.on_deck(Vector2(x, z)):
		return _t.height_at(Vector2(x, z))
	var c := _t.terrain.cell_m
	var fx := x / c
	var fz := z / c
	var i := floori(fx + 0.0005)
	var j := floori(fz + 0.0005)
	fx -= i
	fz -= j
	var h10 := _corner_y(i + 1, j)
	var h01 := _corner_y(i, j + 1)
	if fx + fz <= 1.0:
		var h00 := _corner_y(i, j)
		return h00 + (h10 - h00) * fx + (h01 - h00) * fz
	var h11 := _corner_y(i + 1, j + 1)
	return h11 + (h01 - h11) * (1.0 - fx) + (h10 - h11) * (1.0 - fz)


## The road body's colour at p: its type's tint, and brown for a dirt stretch on a sealed map.
func _body_colour(p: Vector2, base: Color, cfg: Dictionary) -> Color:
	var type := _t.road_type_at(p, true)
	if type == "dirt" and _t.road_surface != "dirt":
		base = Color.html(str(cfg.road_dirt))
	return RoadTypes.tinted(base, type)


## Drapes the surface over the finished terrain: one mesh per chunk. ground: the grass colour the shoulder fades into.
func build(track: Track, parent: Node3D, mat: Material, cfg: Dictionary, road: Color, ground: Color, draw_m: float) -> void:
	_t = track
	var runoff := Color.html(str(cfg.runoff_colors.get(str(cfg.runoff.type), "#4E7A3A")))
	var trap := Color.html(str(cfg.runoff_colors.get(str(cfg.get("corner_runoff", {}).get("type", "gravel")), "#8C877C")))
	var look: Dictionary = Season.of(track.season, track.map_id).look   # ENV-16
	runoff = Season.ground(runoff, look)
	trap = Season.ground(trap, look) if look.has("snow") else trap
	var line := Color.html(str(cfg.line))
	var cols: Array[Color] = [road, runoff, Color.html(str(cfg.curb_a)), Color.html(str(cfg.curb_b)), trap, line, Color.html(str(cfg.centre_line)), line, road.lerp(Color(0.5, 0.5, 0.52), 0.10)]
	var chunk := float(data.chunk_m)
	var extra_quads := GutterMesh.quads(self, track, chunk, data.chunks, func(x: float, z: float) -> Color: return _body_colour(Vector2(x, z), road, cfg))   # ENV-18: gutters and their marks, per chunk
	var floor_y: float = Y[BODY] - float(GutterFinder.config().shape.floor_drop_m) - 0.02
	for ch: Dictionary in data.chunks:
		if LoadPacer.due():
			await LoadPacer.frame()
		var ox := float(ch.at[0]) * chunk - 8.0
		var oz := float(ch.at[1]) * chunk - 8.0
		var raw := Marshalls.base64_to_raw(ch.v)
		var n := int(ch.verts)
		var verts := PackedVector3Array()
		var norms := PackedVector3Array()
		var uvs := PackedVector2Array()
		var colors := PackedColorArray()
		verts.resize(n)
		norms.resize(n)
		norms.fill(Vector3.UP)
		uvs.resize(n)
		colors.resize(n)
		for v in n:
			if v % 2048 == 2047 and LoadPacer.due():
				await LoadPacer.frame()
			var x := ox + raw.decode_u16(v * 6) / 200.0
			var z := oz + raw.decode_u16(v * 6 + 2) / 200.0
			var k := raw[v * 6 + 4]
			var lat := raw[v * 6 + 5] / 255.0
			var y: float = Y[k]
			var col := cols[k]
			if k == 0 or k == 8:   # the road itself wears its type: tarmac, worn, cobble, gravel
				col = _body_colour(Vector2(x, z), col, cfg)
			if k == SHOULDER or k == TRAP:
				y -= lat * SINK_M
				col = col.lerp(ground, smoothstep(0.35, 1.0, lat) * 0.85)
			# ENV-18: the gutter takes the inside kerb's place; what lay there drops under its floor
			if track.gutters != null and (k == SHOULDER or k == KERB_A or k == KERB_B or k == TRAP) and track.gutters.near(Vector2(x, z), 0.75):
				y = minf(y, floor_y)
				if k == KERB_A or k == KERB_B:
					col = cols[SHOULDER]
			verts[v] = Vector3(x, ground_y(x, z) + y, z)
			uvs[v] = Vector2(ROLES[k], lat)
			colors[v] = col
		var ib := Marshalls.base64_to_raw(ch.i)
		var idx := PackedInt32Array()
		idx.resize(ib.size() / 2)
		for q in idx.size():
			idx[q] = ib.decode_u16(q * 2)
		for q: Array in extra_quads.get(Vector2i(int(ch.at[0]), int(ch.at[1])), []):   # same mesh, so no extra draw call
			var base := verts.size()
			for c in 4:
				verts.append(q[c])
				norms.append(Vector3.UP)
				uvs.append(q[5][c] if q[5] is Array else Vector2(q[5], 0.0))
				colors.append(q[4][c] if q[4] is Array else q[4])
			# clockwise from above (see Track._quad): a b c d are two pairs across, one after the other
			var turn: Vector3 = (q[1] - q[0]).cross(q[2] - q[0])
			for c: int in ([0, 1, 2, 1, 3, 2] if turn.y < 0.0 else [0, 2, 1, 1, 2, 3]):
				idx.append(base + c)
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_NORMAL] = norms
		arrays[Mesh.ARRAY_TEX_UV] = uvs
		arrays[Mesh.ARRAY_COLOR] = colors
		arrays[Mesh.ARRAY_INDEX] = idx
		# LOW: a chunk in four pieces, so that the camera can leave out the ones off screen
		# looked up by path: --script runs (soak tests, sims) compile this before the autoloads exist
		var config := (Engine.get_main_loop() as SceneTree).root.get_node_or_null("Config")
		var low := config != null and int(config.physics.get("perf", {}).get("terrain_step", 1)) > 1
		var parts: Array = quarters(arrays, Vector2(ox + 8.0 + chunk * 0.5, oz + 8.0 + chunk * 0.5)) if low else [arrays]
		for part in parts.size():
			var mesh := ArrayMesh.new()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, parts[part])
			var mi := MeshInstance3D.new()
			mi.name = "Surface_%d_%d%s" % [int(ch.at[0]), int(ch.at[1]), "_%d" % part if low else ""]
			mi.mesh = mesh
			mi.material_override = mat
			mi.position.y = Track.ROAD_LIFT
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if draw_m > 0.0:
				mi.visibility_range_end = draw_m + chunk * (0.36 if low else 0.71)
			parent.add_child(mi)


## The triangles of `arrays` in up to four meshes, by the side of `mid` their centre lies on. Each gets its own vertices.
static func quarters(arrays: Array, mid: Vector2) -> Array:
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var picks: Array = [PackedInt32Array(), PackedInt32Array(), PackedInt32Array(), PackedInt32Array()]
	for t in range(0, idx.size(), 3):
		var c := (verts[idx[t]] + verts[idx[t + 1]] + verts[idx[t + 2]]) / 3.0
		var q := (1 if c.x > mid.x else 0) + (2 if c.z > mid.y else 0)
		picks[q].append(idx[t])
		picks[q].append(idx[t + 1])
		picks[q].append(idx[t + 2])
	var out: Array = []
	for pick: PackedInt32Array in picks:
		if pick.is_empty():
			continue
		var remap := {}
		var at := PackedInt32Array()   # the old index of every new vertex
		var new_idx := PackedInt32Array()
		new_idx.resize(pick.size())
		for i in pick.size():
			var old := pick[i]
			if not remap.has(old):
				remap[old] = at.size()
				at.append(old)
			new_idx[i] = remap[old]
		var part := []
		part.resize(Mesh.ARRAY_MAX)
		var v := PackedVector3Array()
		var n := PackedVector3Array()
		var uv := PackedVector2Array()
		var col := PackedColorArray()
		for old in at:
			v.append(verts[old])
			n.append(arrays[Mesh.ARRAY_NORMAL][old])
			uv.append(arrays[Mesh.ARRAY_TEX_UV][old])
			col.append(arrays[Mesh.ARRAY_COLOR][old])
		part[Mesh.ARRAY_VERTEX] = v
		part[Mesh.ARRAY_NORMAL] = n
		part[Mesh.ARRAY_TEX_UV] = uv
		part[Mesh.ARRAY_COLOR] = col
		part[Mesh.ARRAY_INDEX] = new_idx
		out.append(part)
	return out


## The guardrail along the outside of the whole network (walled maps only): it follows every corner, lot and exit.
## Keeps lower vertical vertices at RAIL (0.20, 0.21, 0.25) while theming the top cap & periodic ribs/reflectors per map.
func build_rails(out: ChunkedSurface, map_id: String = "") -> void:
	var top_col := RAIL_TOP
	var accent := Color(0.95, 0.72, 0.18)
	var style := "armco"
	match map_id:
		"city", "midnight_bayline":
			top_col = Color(0.58, 0.60, 0.65)
			style = "parapet"
		"ironhook_port":
			top_col = Color(0.55, 0.57, 0.60)
			accent = Color(0.95, 0.70, 0.05)
			style = "industrial"
		"coastal", "patchwork_ridge":
			top_col = Color(0.52, 0.39, 0.27)
			accent = Color(0.62, 0.48, 0.34)
			style = "timber"
		"closed_circuit":
			top_col = Color(0.70, 0.73, 0.78)
			accent = Color(0.86, 0.25, 0.22)
		_:
			top_col = Color(0.66, 0.69, 0.74)
	for line: Array in data.rails:
		for i in line.size() - 1:
			var a := Vector2(line[i][0], line[i][1])
			var b := Vector2(line[i + 1][0], line[i + 1][1])
			var n := (b - a).orthogonal().normalized() * 0.14
			var ya := ground_y(a.x, a.y)
			var yb := ground_y(b.x, b.y)
			var a0 := Vector3(a.x, ya + 0.1, a.y)
			var b0 := Vector3(b.x, yb + 0.1, b.y)
			var seg_top := top_col
			if (style == "armco" and i % 6 == 0) or (style == "industrial" and i % 5 == 0):
				seg_top = accent
			elif style == "parapet" and i % 4 == 0:
				seg_top = top_col.lightened(0.08)
			elif style == "timber" and i % 3 == 0:
				seg_top = accent
			_rail_quad(out, a0, a0 + Vector3(0, 0.85, 0), b0, b0 + Vector3(0, 0.85, 0), RAIL)
			_quad(out, a0 + Vector3(-n.x, 0.88, -n.y), a0 + Vector3(n.x, 0.88, n.y), b0 + Vector3(-n.x, 0.88, -n.y), b0 + Vector3(n.x, 0.88, n.y), seg_top)


func _rail_quad(out: ChunkedSurface, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	var st := out.at(a)
	var n := (b - a).cross(c - a)
	n.y = 0.0
	var normal := n.normalized() if n.length_squared() > 0.0001 else Vector3.RIGHT
	for v: Vector3 in [a, b, c, b, d, c]:
		st.set_color(col)
		st.set_uv(Vector2(5.0, 0.0))
		st.set_normal(normal)
		st.add_vertex(v)


func _quad(out: ChunkedSurface, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	var st := out.at(a)
	for v: Vector3 in [a, b, c, b, d, c]:
		st.set_color(col)
		st.set_uv(Vector2(5.0, 0.0))
		st.set_normal(Vector3.UP)
		st.add_vertex(v)


# --- what stands on it ------------------------------------------------------------------------------

## Closed exit roads (barrier, lamps, cones, one board) and the parked cars and wheel stops of the lots.
func build_furniture(parent: Node3D, cfg: Dictionary) -> void:
	var red: Array = []
	var white: Array = []
	var cones: Array = []
	var signs: Array = []
	for e in exits:
		var d: Vector2 = e.dir
		var across := Vector2(-d.y, d.x)
		var basis := Basis.looking_at(Vector3(d.x, 0.0, d.y), Vector3.UP)   # +Z faces the oncoming car
		var half: float = e.half
		var blocks := roundi(half)
		for k in blocks:
			var q: Vector2 = e.at + d * (BARRIER_FACE_M + 0.3) + across * (-half + half * 2.0 / blocks * (k + 0.5))
			(red if k % 2 == 0 else white).append(_on(q, basis))
		for k in [-4.5, -1.5, 1.5, 4.5]:
			cones.append(_on(e.at - d * (3.0 - absf(k) * 0.25) + across * k, basis))
		var at: Vector2 = e.at + d * 3.2
		signs.append(_on(at, basis))
		var text := Label3D.new()
		text.text = "ROAD CLOSED"
		text.font = UiTheme.head_font()
		text.font_size = 96
		text.pixel_size = 0.0092
		text.outline_size = 0
		text.modulate = Color(0.97, 0.97, 0.95)
		text.shaded = false
		text.visibility_range_end = 220.0
		var bt := _on(at, basis) * Transform3D(Basis(Vector3.RIGHT, -0.18), Vector3(0, 2.55, 0.16))
		text.transform = bt
		parent.add_child(text)
	_mm(parent, RoadDressing.barrier_mesh(Color.html(str(cfg.curb_a))), red, "ExitBarrierRed")
	_mm(parent, RoadDressing.barrier_mesh(Color.html(str(cfg.curb_b))), white, "ExitBarrierWhite")
	_mm(parent, RoadDressing.cone_mesh(), cones, "ExitCones")
	_mm(parent, _board_mesh(), signs, "ExitBoards")
	var stops: Array = []
	for s: Array in data.stops:
		stops.append(_on(Vector2(s[0], s[1]), Basis(Vector3.UP, -deg_to_rad(float(s[2])))))
	_mm(parent, _stop_mesh(), stops, "WheelStops", 160.0)
	if not cars.is_empty():
		var items: Array = []
		var tint: Array = []
		var tints := PropKits.tints("parked_car")
		for i in cars.size():
			items.append(_on(Vector2(cars[i].x, cars[i].y), Basis(Vector3.UP, -cars[i].z)))
			tint.append(tints[(i * 5 + 2) % tints.size()] if not tints.is_empty() else Color.WHITE)
		_mm(parent, PropKits.mesh("parked_car"), items, "LotCars", 260.0, tint)


func _on(p: Vector2, basis: Basis) -> Transform3D:
	return Transform3D(basis, Vector3(p.x, ground_y(p.x, p.y) + RoadDressing.ROAD_TOP, p.y))


func _mm(parent: Node3D, mesh: Mesh, items: Array, mm_name: String, far: float = 0.0, tints: Array = []) -> void:
	if items.is_empty() or mesh == null:
		return
	var groups := {}
	for i in items.size():   # one MultiMesh per place, so a far one is not drawn
		var o: Vector3 = items[i].origin
		groups.get_or_add(Vector2i(floori(o.x / 256.0), floori(o.z / 256.0)), []).append(i)
	for key: Vector2i in groups:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = not tints.is_empty()
		mm.mesh = mesh
		mm.instance_count = groups[key].size()
		for k in groups[key].size():
			mm.set_instance_transform(k, items[groups[key][k]])
			if mm.use_colors:
				mm.set_instance_color(k, tints[groups[key][k]])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "%s_%d_%d" % [mm_name, key.x, key.y]
		mmi.multimesh = mm
		mmi.material_override = MeshBuilder.material()
		if far > 0.0:
			mmi.visibility_range_end = far + 180.0
		parent.add_child(mmi)


static func _stop_mesh() -> ArrayMesh:
	var mb := MeshBuilder.new()
	mb.box(Vector3(0, 0.07, 0), Vector3(1.8, 0.14, 0.22), Color(0.78, 0.78, 0.74))
	return mb.commit(0.2)


## The ROAD CLOSED board: two posts, a red plate leaning back, two amber lamps on top. The words are a Label3D.
static func _board_mesh() -> ArrayMesh:
	var mb := MeshBuilder.new()
	for x in [-2.6, 2.6]:
		mb.box(Vector3(x, 1.7, -0.25), Vector3(0.2, 3.4, 0.2), Color(0.25, 0.26, 0.3))
		mb.box(Vector3(x, 3.75, -0.25), Vector3(0.5, 0.5, 0.35), Color(1.0, 0.66, 0.12))
	var y0 := 1.7
	var y1 := 3.35
	var z0 := 0.24
	var z1 := -0.06
	for b: Array in [[3.35, 0.0, Color(0.96, 0.96, 0.94)], [3.2, 0.03, Color(0.80, 0.16, 0.13)]]:
		var w: float = b[0]
		var o: float = b[1]
		var pad := 0.0 if o == 0.0 else 0.13
		mb.quad(Vector3(-w, y1 - pad, z1 + o), Vector3(w, y1 - pad, z1 + o), Vector3(w, y0 + pad, z0 + o), Vector3(-w, y0 + pad, z0 + o), b[2])
	mb.quad(Vector3(3.35, y1, z1 - 0.05), Vector3(-3.35, y1, z1 - 0.05), Vector3(-3.35, y0, z0 - 0.05), Vector3(3.35, y0, z0 - 0.05), Color(0.35, 0.36, 0.4))
	return mb.commit(0.25)
