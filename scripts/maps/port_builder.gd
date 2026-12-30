class_name PortBuilder
extends RefCounted
## Ironhook Port's built things from the map set: stacked containers (ribbed close by, one plain box per stack far
## away, solid walls), the stacks that carry the raised roads, the steel decks, drop strips, JUMP signs and ramps.

const SIZE := Vector3(12.2, 2.6, 2.44)   # a container: length along +X, height, width
const SHORT_M := 6.1                     # the ones under the raised roads
const UNDER_WIDE := 5
const CHUNK := 160.0
const NEAR_M := 120.0
const STEEL := Color("#48505c")
const EDGE := Color("#F2B300")
const RED := Color("#C8452F")
const WHITE := Color("#F4F6F8")
const DARK := Color("#2a2f38")
const UNDER_COLOURS: Array[String] = ["#8B4A2F", "#2F6FB3", "#2E8B63", "#C8452F", "#1F8FA0", "#D8962E"]
const SLICE_M := 4.0
const DECK_PIECE_M := 64.0
const SIGN_BEFORE_M := 60.0
const WALL_M := 1.0                       # how thick the walls of a shell are
const CAR_SIZE := Vector2(1.9, 4.4)       # a parked export car, across and along
const TRUCK_SIZE := Vector2(2.6, 13.0)
const PARK_CHUNK := 128.0
const PARK_M := 260.0
const CAR_COLOURS: Array[String] = ["#C9CED6", "#F4F6F8", "#C8452F", "#2F6FB3", "#2E8B63", "#D8962E", "#3b4350"]


## [[x, z, w, d, h], yaw (degrees clockwise)] of every stack of the set, for TerrainMap.stamp_buildings.
static func walls(map_def: Dictionary) -> Array:
	var set_data := MapSet.of(str(map_def.get("id", "")))
	var out: Array = []
	for st: Dictionary in _stacks(set_data):
		var w := SIZE.x
		var d := SIZE.z * float(st.get("wide", 1))
		out.append([[float(st.at[0]) - w * 0.5, float(st.at[1]) - d * 0.5, w, d, SIZE.y * float(st.get("high", 1)) + 0.4], float(st.yaw)])
	for shell: Dictionary in set_data.get("through", []):
		var at := Vector2(float(shell.at[0]), float(shell.at[1]))
		var yaw := deg_to_rad(float(shell.yaw))
		var u := Vector2(cos(yaw), sin(yaw))
		for part: Array in shell_walls(shell):
			var c: Vector2 = at + u * float(part[0]) + u.orthogonal() * -float(part[1])
			out.append([[c.x - float(part[2]) * 0.5, c.y - float(part[3]) * 0.5, part[2], part[3], float(shell.height_m)], float(shell.yaw)])
	for lot: Dictionary in set_data.get("parking", []):
		var size := TRUCK_SIZE if lot.has("trucks") else CAR_SIZE
		for q: Array in lot.get("trucks", lot.get("cars", [])):
			out.append([[float(q[0]) - size.x * 0.5, float(q[1]) - size.y * 0.5, size.x, size.y, 3.6 if lot.has("trucks") else 1.6], 0.0])
	return out


## The solid parts of a drive-through shell: [metres along, metres to the right, length along, width across]. Two long
## sides, and at each end what stands beside the opening.
static func shell_walls(shell: Dictionary) -> Array:
	var half_len := float(shell.length_m) * 0.5
	var half_w := float(shell.width_m) * 0.5
	var door := float(shell.opening_m[0]) * 0.5
	var out: Array = []
	for side: float in [-1.0, 1.0]:
		out.append([0.0, side * (half_w - WALL_M * 0.5), half_len * 2.0, WALL_M])
		for end: float in [-1.0, 1.0]:
			out.append([end * (half_len - WALL_M * 0.5), side * (door + half_w) * 0.5, WALL_M, half_w - door])
	return out


static func _stacks(set_data: Dictionary) -> Array:
	var out: Array = set_data.get("containers", {}).get("stacks", []).duplicate()
	out.append_array(set_data.get("loose_containers", []))
	return out


static func _basis(yaw_deg: float) -> Basis:
	return Basis(Vector3.UP, -deg_to_rad(yaw_deg))


## {near: {cell: [{t, c}]}, far: {cell: [{t, c}]}} for every container of the set.
static func containers(map_def: Dictionary, terrain: TerrainMap) -> Dictionary:
	var set_data := MapSet.of(str(map_def.id))
	var near := {}
	var far := {}
	for st: Dictionary in _stacks(set_data):
		var at := Vector2(float(st.at[0]), float(st.at[1]))
		var basis := _basis(float(st.yaw))
		var wide := int(st.get("wide", 1))
		var high := int(st.get("high", 1))
		var colours: Array = st.get("colours", UNDER_COLOURS)
		var y := terrain.height_at(at.x, at.y)
		var key := Vector2i(floori(at.x / CHUNK), floori(at.y / CHUNK))
		for h in high:
			for k in wide:
				var off := basis * Vector3(0.0, (h + 0.5) * SIZE.y, (k - (wide - 1) * 0.5) * SIZE.z)
				near.get_or_add(key, []).append({"t": Transform3D(basis, Vector3(at.x, y, at.y) + off), "c": Color.html(str(colours[(h * wide + k) % colours.size()]))})
		var whole := basis * Basis.from_scale(Vector3(1.0, high, wide))
		far.get_or_add(key, []).append({"t": Transform3D(whole, Vector3(at.x, y + high * SIZE.y * 0.5, at.y)), "c": Color.html(str(colours[0]))})
	var n := 0
	for road: Dictionary in set_data.get("raised", []):
		var under: Array = road.stacks_under
		for u: Array in under:
			var at := Vector2(float(u[0]), float(u[1]))
			var basis := _basis(float(u[2])) * Basis.from_scale(Vector3(SHORT_M / SIZE.x, 1.0, 1.0))
			var layers := int(u[3])
			var y := terrain.height_at(at.x, at.y)
			var key := Vector2i(floori(at.x / CHUNK), floori(at.y / CHUNK))
			var turn := _basis(float(u[2]))
			for h in layers:
				for k in UNDER_WIDE:
					if k > 0 and k < UNDER_WIDE - 1 and _boxed_in(under, u):
						continue
					var off := turn * Vector3(0.0, (h + 0.5) * SIZE.y, (k - (UNDER_WIDE - 1) * 0.5) * SIZE.z)
					n += 1
					near.get_or_add(key, []).append({"t": Transform3D(basis, Vector3(at.x, y, at.y) + off), "c": Color.html(UNDER_COLOURS[(n * 7) % UNDER_COLOURS.size()])})
			var block := turn * Basis.from_scale(Vector3(SHORT_M / SIZE.x, layers, UNDER_WIDE))
			far.get_or_add(key, []).append({"t": Transform3D(block, Vector3(at.x, y + layers * SIZE.y * 0.5, at.y)), "c": Color.html(UNDER_COLOURS[n % UNDER_COLOURS.size()])})
	for key: Vector2i in far:
		far[key] = merge_far(far[key])
	return {"near": near, "far": far}


## Far stacks that stand end to end with the same turn and size become one long block.
static func merge_far(items: Array) -> Array:
	var lines := {}
	for it: Dictionary in items:
		var t: Transform3D = it.t
		var u := t.basis.x.normalized()
		var side := t.origin - u * t.origin.dot(u)
		var key := "%s|%s|%d|%d" % [u.snappedf(0.01), t.basis.get_scale().snappedf(0.01) * Vector3(0, 1, 1), roundi(side.x * 2.0), roundi(side.z * 2.0)]
		key += "|%d" % roundi(t.origin.y * 2.0)
		lines.get_or_add(key, []).append(it)
	var out: Array = []
	for key: String in lines:
		var row: Array = lines[key]
		var u: Vector3 = (row[0].t as Transform3D).basis.x.normalized()
		row.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return (a.t as Transform3D).origin.dot(u) < (b.t as Transform3D).origin.dot(u))
		var i := 0
		while i < row.size():
			var t: Transform3D = row[i].t
			var lo := t.origin.dot(u) - t.basis.x.length() * SIZE.x * 0.5
			var hi := lo + t.basis.x.length() * SIZE.x
			var j := i + 1
			while j < row.size():
				var n: Transform3D = row[j].t
				var half := n.basis.x.length() * SIZE.x * 0.5
				if n.origin.dot(u) - half > hi + 0.5:
					break
				hi = maxf(hi, n.origin.dot(u) + half)
				j += 1
			var basis := Basis(u * ((hi - lo) / SIZE.x), t.basis.y, t.basis.z)
			out.append({"t": Transform3D(basis, t.origin + u * ((lo + hi) * 0.5 - t.origin.dot(u))), "c": row[i].c})
			i = j
	return out


## True when another stack at least as high stands right ahead of and right behind this one.
static func _boxed_in(under: Array, u: Array) -> bool:
	var at := Vector2(float(u[0]), float(u[1]))
	var dir := Vector2.from_angle(deg_to_rad(float(u[2])))
	var ahead := false
	var behind := false
	for o: Array in under:
		var d := Vector2(float(o[0]), float(o[1])) - at
		if d.length() > SHORT_M * 1.1 or d.length() < 1.0 or int(o[3]) < int(u[3]):
			continue
		if d.dot(dir) > SHORT_M * 0.8:
			ahead = true
		elif d.dot(dir) < -SHORT_M * 0.8:
			behind = true
	return ahead and behind


static func _ribbed_mesh() -> ArrayMesh:
	var mb := MeshBuilder.new()
	var h := SIZE * 0.5
	mb.box(Vector3.ZERO, Vector3(SIZE.x - 0.06, SIZE.y - 0.06, SIZE.z - 0.08), Color(0.94, 0.94, 0.94))
	for side: float in [-1.0, 1.0]:
		var z := side * h.z
		for i in 8:
			var x := -h.x + 0.9 + i * (SIZE.x - 1.8) / 7.0
			var a := Vector3(x - 0.22 * side, -h.y + 0.15, z)
			var b := Vector3(x + 0.22 * side, -h.y + 0.15, z)
			mb.quad(a, b, b + Vector3(0, SIZE.y - 0.3, 0), a + Vector3(0, SIZE.y - 0.3, 0), Color(0.72, 0.72, 0.72))
	return mb.commit(0.15, true)


static func _plain_mesh() -> ArrayMesh:
	var mb := MeshBuilder.new()
	mb.box(Vector3.ZERO, SIZE, Color(0.9, 0.9, 0.9))
	return mb.commit(0.15, true)


static func _multimesh(track: Track, mesh: Mesh, groups: Dictionary, mat: Material, from: float, to: float, label: String, chunk: float = CHUNK) -> void:
	for key: Vector2i in groups:
		if LoadPacer.due():
			await LoadPacer.frame()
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
		mmi.name = label
		mmi.multimesh = mm
		mmi.material_override = mat
		mmi.visibility_range_begin = from
		mmi.visibility_range_end = to
		ViewRanges.hysteresis(mmi)
		mmi.custom_aabb = AABB(Vector3(key.x * chunk, -2.0, key.y * chunk), Vector3(chunk, 18.0, chunk))
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		track.world_root.add_child(mmi)


## A drive-through hall or ship: walls, the wall over each opening, a roof or deck and lamps inside.
static func _shell(track: Track, shell: Dictionary, mat: Material) -> void:
	var at := Vector2(float(shell.at[0]), float(shell.at[1]))
	var basis := _basis(float(shell.yaw))
	var base := Vector3(at.x, track.height_at(at), at.y)
	var half_len := float(shell.length_m) * 0.5
	var half_w := float(shell.width_m) * 0.5
	var high := float(shell.height_m)
	var door := float(shell.opening_m[0]) * 0.5
	var door_h := float(shell.opening_m[1])
	var ship := str(shell.kind) == "ship"
	var id := str(shell.id)
	var skin := Color("#8d97a3") if id == "factory" else (Color("#a9503a") if id == "warehouse_a" else (Color("#e9edf2") if id == "ferry" else Color("#7d4a35")))
	var trim := Color("#c8452f") if id == "ferry" else (Color("#2f6fb3") if ship else DARK)
	var lamp := Color(1.0, 0.86, 0.55, 0.25)   # alpha under 1: it glows at dusk and night
	var mb := MeshBuilder.new()
	var put := func(u: float, y: float, v: float, size: Vector3, col: Color) -> void:
		mb.box_turned(base + basis * Vector3(u, y, v), size, col, basis)
	for part: Array in shell_walls(shell):
		put.call(float(part[0]), high * 0.5, float(part[1]), Vector3(part[2], high, part[3]), skin)
		if float(part[2]) > WALL_M:
			put.call(0.0, high * 0.28, float(part[1]) * 1.012, Vector3(float(part[2]) + 0.2, high * 0.1, part[3]), trim)
	for end: float in [-1.0, 1.0]:
		var u := end * (half_len - WALL_M * 0.5)
		put.call(u, (high + door_h) * 0.5, 0.0, Vector3(WALL_M, high - door_h, door * 2.0), skin)
		put.call(u, door_h + 0.3, 0.0, Vector3(WALL_M + 0.1, 0.6, door * 2.0), EDGE)
		for side: float in [-1.0, 1.0]:
			put.call(u, door_h * 0.5, side * (door + 0.2), Vector3(WALL_M + 0.1, door_h, 0.4), EDGE)
	put.call(0.0, high + 0.3, 0.0, Vector3(half_len * 2.0, 0.6, half_w * 2.0), DARK if not ship else Color("#8b949d"))
	var n := maxi(int(half_len * 2.0 / 20.0), 2)
	for i in n:
		var u := -half_len + (i + 0.5) * half_len * 2.0 / n
		for side: float in [-1.0, 1.0]:
			put.call(u, door_h - 0.2, side * (half_w - WALL_M - 0.1), Vector3(5.0, 0.35, 0.1), lamp)
			put.call(u, high - 0.45, side * door * 0.6, Vector3(5.0, 0.15, 0.7), lamp)
			put.call(u, high * 0.5, side * (half_w - WALL_M - 0.15), Vector3(0.5, high, 0.3), STEEL)
			if not ship:
				# Angled knee brace truss ribs strictly above clearance
				mb.bar(base + basis * Vector3(u, door_h + 0.3, side * (half_w - WALL_M - 0.2)),
					base + basis * Vector3(u, high - 0.2, side * (half_w - 3.2)), 0.32, 0.26, STEEL.darkened(0.1))
		if not ship and i % 2 == 0:
			put.call(u, high + 1.5, 0.0, Vector3(9.0, 1.8, half_w * 2.0 - 4.0), skin.darkened(0.15))
			mb.gable(base + basis * Vector3(u, high + 2.4, 0.0), 9.2, half_w * 2.0 - 3.8, 1.4, DARK.lightened(0.06), skin.darkened(0.12), -deg_to_rad(float(shell.yaw)))
	if id == "factory":
		for u: float in [-half_len * 0.5, half_len * 0.4]:
			put.call(u, high + 7.0, half_w * 0.6, Vector3(3.2, 14.0, 3.2), Color("#6b4a3a"))
			put.call(u, high + 14.3, half_w * 0.6, Vector3(3.6, 0.7, 3.6), RED)
	if ship:
		put.call(half_len * 0.55, high + 4.5, 0.0, Vector3(half_len * 0.35, 8.0, half_w * 1.5), WHITE)
		put.call(half_len * 0.55, high + 6.0, 0.0, Vector3(half_len * 0.36, 1.0, half_w * 1.52), Color("#2b4a66"))
		put.call(half_len * 0.62, high + 11.5, 0.0, Vector3(6.2, 6.2, 4.4), RED)
		put.call(half_len * 0.62, high + 14.9, 0.0, Vector3(6.6, 0.8, 4.8), DARK)
		# Radar mast atop bridge
		put.call(half_len * 0.52, high + 11.5, 0.0, Vector3(0.7, 7.0, 0.7), WHITE)
		put.call(half_len * 0.52, high + 14.6, 0.0, Vector3(4.2, 0.35, 0.35), WHITE)
		# Angled bow/stern flair panels
		for sgn: float in [-1.0, 1.0]:
			mb.bar(base + basis * Vector3(half_len, 1.0, sgn * half_w), base + basis * Vector3(half_len + 4.5, high + 0.5, sgn * half_w * 0.6), 0.9, 0.7, skin)
			mb.bar(base + basis * Vector3(-half_len, 1.0, sgn * half_w), base + basis * Vector3(-half_len - 3.0, high + 0.5, sgn * half_w * 0.75), 0.9, 0.7, skin)
		for side: float in [-1.0, 1.0]:
			put.call(0.0, high + 1.4, side * (half_w - 0.3), Vector3(half_len * 2.0, 0.15, 0.15), WHITE)
	_mesh_node(track, mb, mat, "Shell_" + id)
	var label := Label3D.new()
	label.text = str(shell.name).to_upper()
	label.font_size = 128
	label.pixel_size = 0.012
	label.modulate = WHITE
	label.visibility_range_end = 250.0
	label.position = base + basis * Vector3(-half_len - 0.1, (high + door_h) * 0.5, 0.0)
	label.basis = basis * Basis(Vector3.UP, -PI * 0.5)
	track.world_root.add_child(label)


## Quay gantries (boom out over the water, +Z) and yard cranes.
static func _cranes(track: Track, set_data: Dictionary, mat: Material) -> void:
	for crane: Dictionary in set_data.get("cranes", []):
		var at := Vector2(float(crane.at[0]), float(crane.at[1]))
		var basis := _basis(float(crane.yaw))
		var base := Vector3(at.x, track.terrain.height_at(at.x, at.y), at.y)
		var gantry := str(crane.kind) == "gantry"
		var tall := 30.0 if gantry else 17.0
		var col := RED if gantry else EDGE
		var mb := MeshBuilder.new()
		var put := func(u: float, y: float, v: float, size: Vector3, c: Color) -> void:
			mb.box_turned(base + basis * Vector3(u, y, v), size, c, basis)
		for u: float in [-9.0, 9.0]:
			for v: float in [-6.0, 6.0]:
				put.call(u, tall * 0.5, v, Vector3(1.1, tall, 1.1), col)
			put.call(u, tall, 0.0, Vector3(1.2, 1.2, 13.0), col)
		for v: float in [-6.0, 6.0]:
			put.call(0.0, tall, v, Vector3(19.0, 1.4, 1.4), col)
		put.call(0.0, tall + 1.6, 12.0 if gantry else 0.0, Vector3(2.0, 1.6, 44.0 if gantry else 14.0), col)
		put.call(0.0, tall - 0.6, 3.0, Vector3(3.0, 2.0, 3.0), WHITE)
		put.call(0.0, tall * 0.62, 3.0, Vector3(0.12, tall * 0.7, 0.12), DARK)
		put.call(0.0, tall * 0.27, 3.0, Vector3(SIZE.x * 0.5, 0.5, SIZE.z), DARK)
		_mesh_node(track, mb, mat, "Crane")


static func _ships(track: Track, set_data: Dictionary, mat: Material) -> void:
	for ship: Dictionary in set_data.get("moored_ships", []):
		var at := Vector2(float(ship.at[0]), float(ship.at[1]))
		var basis := _basis(float(ship.yaw))
		var base := Vector3(at.x, track.terrain.water_level, at.y)
		var long := float(ship.length_m)
		var wide := float(ship.width_m)
		var small := long < 60.0
		var mb := MeshBuilder.new()
		var put := func(u: float, y: float, v: float, size: Vector3, c: Color) -> void:
			mb.box_turned(base + basis * Vector3(u, y, v), size, c, basis)
		var hull := Color("#24405a") if not small else Color("#c8452f")
		var deck := 9.0 if not small else 3.0
		var b_start := long * 0.36
		var b_tip := long * 0.52
		var hw := wide * 0.5
		put.call(-long * 0.07, deck * 0.5, 0.0, Vector3(long * 0.86, deck, wide), hull)
		# Faceted wedge prow
		var p_l0 := base + basis * Vector3(b_start, 0.0, -hw)
		var p_r0 := base + basis * Vector3(b_start, 0.0, hw)
		var p_l1 := base + basis * Vector3(b_start, deck, -hw)
		var p_r1 := base + basis * Vector3(b_start, deck, hw)
		var p_t0 := base + basis * Vector3(b_tip, 0.0, 0.0)
		var p_t1 := base + basis * Vector3(b_tip + (2.0 if not small else 0.8), deck + (1.2 if not small else 0.4), 0.0)
		mb.quad(p_l0, p_t0, p_t1, p_l1, hull.darkened(0.06))
		mb.quad(p_t0, p_r0, p_r1, p_t1, hull.lightened(0.05))
		mb.tri(p_l1, p_r1, p_t1, DARK.lightened(0.1))
		put.call(-long * 0.07, 0.9, 0.0, Vector3(long * 0.87, 1.8, wide + 0.3), Color("#8c2a22"))
		put.call(-long * 0.36, deck + (7.0 if not small else 2.0), 0.0, Vector3(long * 0.11, 14.0 if not small else 4.0, wide * 0.75), WHITE)
		# Tiered bridge window band (warm night glow)
		put.call(-long * 0.36, deck + (11.5 if not small else 3.2), 0.0, Vector3(long * 0.115, 1.4 if not small else 0.65, wide * 0.77), Color(0.95, 0.86, 0.56, 0.25))
		# Tapered funnel + radar mast
		put.call(-long * 0.36, deck + (16.5 if not small else 4.8), 0.0, Vector3(long * 0.045, 5.5 if not small else 2.0, wide * 0.22), RED)
		put.call(-long * 0.36, deck + (19.5 if not small else 6.0), 0.0, Vector3(long * 0.048, 0.8 if not small else 0.35, wide * 0.24), DARK)
		if not small:
			put.call(-long * 0.33, deck + 17.8, 0.0, Vector3(0.7, 7.5, 0.7), WHITE)
			put.call(-long * 0.33, deck + 20.6, 0.0, Vector3(0.4, 0.4, 5.2), WHITE)
		if bool(ship.get("containers", false)):
			var k := 0
			for i in 12:
				for j in 4:
					var high := 1 + (i * 3 + j * 5) % 3
					put.call(-long * 0.24 + i * 13.0, deck + high * 1.3, -wide * 0.33 + j * wide * 0.22, Vector3(12.2, high * 2.6, wide * 0.2), Color.html(UNDER_COLOURS[k % UNDER_COLOURS.size()]))
					k += 1
		elif not small:
			for i in 6:
				put.call(-long * 0.2 + i * 22.0, deck + 0.8, 0.0, Vector3(16.0, 1.6, wide * 0.6), STEEL)
		_mesh_node(track, mb, mat, "Ship")


static func _car_mesh() -> ArrayMesh:
	var mb := MeshBuilder.new()
	var glass := Color(0.22, 0.29, 0.38)
	var tyre := Color(0.11, 0.12, 0.14)
	mb.box(Vector3(0, 0.52, 0), Vector3(1.84, 0.48, 4.3), Color.WHITE)
	mb.box(Vector3(0, 0.34, 2.05), Vector3(1.76, 0.22, 0.28), tyre.lightened(0.08))
	mb.box(Vector3(0, 0.34, -2.05), Vector3(1.76, 0.22, 0.28), tyre.lightened(0.08))
	# Tapered low-poly cabin with sloped windshield & rear glass
	mb.gable(Vector3(0, 0.76, 0.18), 1.62, 2.38, 0.58, glass, Color.WHITE, PI * 0.5)
	mb.box(Vector3(0, 1.24, 0.18), Vector3(1.48, 0.10, 1.38), Color.WHITE)
	for x: float in [-0.78, 0.78]:
		for z: float in [-1.32, 1.32]:
			mb.box(Vector3(x, 0.28, z), Vector3(0.28, 0.54, 0.58), tyre)
	return mb.commit(0.2, true)


static func _truck_mesh() -> ArrayMesh:
	var mb := MeshBuilder.new()
	var tyre := Color(0.12, 0.13, 0.16)
	mb.box(Vector3(0, 1.72, -4.95), Vector3(2.48, 2.7, 2.55), Color.WHITE)
	mb.box(Vector3(0, 2.25, -6.24), Vector3(2.18, 0.96, 0.08), Color(0.20, 0.26, 0.34))
	mb.box(Vector3(0, 3.16, -4.85), Vector3(2.38, 0.36, 1.65), Color.WHITE)
	mb.box(Vector3(0, 2.38, 1.35), Vector3(2.50, 2.65, 9.6), Color(0.86, 0.87, 0.90))
	mb.box(Vector3(0, 2.38, 1.35), Vector3(2.54, 0.18, 9.62), Color(0.66, 0.68, 0.72))
	mb.box(Vector3(0, 0.62, 0.0), Vector3(2.05, 0.65, 12.2), tyre)
	for x: float in [-1.05, 1.05]:
		for z: float in [-5.1, -2.5, 4.4, 5.5]:
			mb.box(Vector3(x, 0.48, z), Vector3(0.42, 0.96, 0.96), tyre)
	return mb.commit(0.2, true)


static func _parking(track: Track, set_data: Dictionary, mat: Material) -> void:
	var n := 0
	for lot: Dictionary in set_data.get("parking", []):
		var trucks: bool = lot.has("trucks")
		var groups := {}
		for q: Array in lot.get("trucks", lot.get("cars", [])):
			var p := Vector2(float(q[0]), float(q[1]))
			n += 1
			var t := Transform3D(Basis(Vector3.UP, PI if n % 5 == 0 else 0.0), Vector3(p.x, track.terrain.height_at(p.x, p.y), p.y))
			groups.get_or_add(Vector2i(floori(p.x / PARK_CHUNK), floori(p.y / PARK_CHUNK)), []).append({"t": t, "c": Color.html(CAR_COLOURS[(n * 3) % CAR_COLOURS.size()])})
		await _multimesh(track, _truck_mesh() if trucks else _car_mesh(), groups, mat, 0.0, float(_physics().get("perf", {}).get("parked_m", PARK_M)) + PARK_CHUNK * 0.71, "TruckPark" if trucks else "CarPark", PARK_CHUNK)


static func build(track: Track, terrain: TerrainMap, glow: float, far_m: float) -> void:
	if MapSet.of(track.map_id).get("containers", {}).is_empty():
		return
	var mat := EnvMaterials.prop(glow)
	track.glow_mats.append(mat)
	var cmat := ShaderMaterial.new()
	cmat.shader = load("res://assets/shaders/container.gdshader")
	cmat.set_shader_parameter("glow", glow)
	track.glow_mats.append(cmat)
	var groups := containers(track.map_def, terrain)
	# Single merged container mesh with procedural corrugated ribs/seams shader: zero LOD popping and ~10x fewer instances.
	await _multimesh(track, _plain_mesh(), groups.far, cmat, 0.0, far_m, "Containers")
	var set_data := MapSet.of(track.map_id)
	for shell: Dictionary in set_data.get("through", []):
		_shell(track, shell, mat)
	_cranes(track, set_data, mat)
	_ships(track, set_data, mat)
	await _parking(track, set_data, mat)
	if track.raised == null:
		return
	for road: Dictionary in track.raised.roads:
		_deck(track, road, mat)
		_signs(track, road, mat)
	for ramp: Dictionary in track.raised.ramps:
		_ramp(track, ramp, mat)


## The same safe lookup as map_builder.gd: the Config autoload is not there in --script runs.
static func _physics() -> Dictionary:
	var root := (Engine.get_main_loop() as SceneTree).root
	var cfg := root.get_node_or_null("Config")
	return cfg.physics if cfg != null else JsonData.load_physics()


static func _mesh_node(track: Track, mb: MeshBuilder, mat: Material, label: String) -> void:
	if mb.tris == 0:
		return
	var mi := MeshInstance3D.new()
	mi.name = label
	mi.mesh = mb.commit(0.0, true)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	track.world_root.add_child(mi)


## A frame on the road at s: [ground point (3D, without the lift), forward, right].
static func _frame(track: Track, road: Dictionary, s: float) -> Array:
	var p := RaisedRoads.point_at(road, s)
	var d := (RaisedRoads.point_at(road, s + 0.5) - RaisedRoads.point_at(road, s - 0.5)).normalized()
	var y := track.height_at(p) - track.raised.lift(p)
	return [Vector3(p.x, y, p.y), Vector3(d.x, 0.0, d.y), Vector3(-d.y, 0.0, d.x)]


## A box whose length runs from a to b.
static func _bar(mb: MeshBuilder, a: Vector3, b: Vector3, width: float, height: float, col: Color) -> void:
	var f := b - a
	if f.length() < 0.05:
		return
	var x := f.normalized()
	var z := x.cross(Vector3.UP).normalized()
	mb.box_turned((a + b) * 0.5, Vector3(f.length(), height, width), col, Basis(x, z.cross(x), z))


## The steel deck under a raised road, its yellow edges and the red and white strip at each drop.
static func _deck(track: Track, road: Dictionary, mat: Material) -> void:
	var profile: Array = road.profile
	var cuts: Array[float] = []
	var from := float(profile[0][0])
	var to := float(profile[-1][0])
	var s := from
	while s < to:
		cuts.append(s)
		s += SLICE_M
	for k: Array in profile:
		cuts.append(float(k[0]))
	cuts.sort()
	var half := float(road.half_w)
	var mb := MeshBuilder.new()
	var piece_from := from
	for i in cuts.size() - 1:
		var a: float = cuts[i]
		var b: float = cuts[i + 1]
		if b - a < 0.05:
			continue
		if float(road.lips.filter(func(l: float) -> bool: return a >= l - 0.01 and b <= l + 1.0).size()) > 0:
			continue   # the drop itself
		var fa := _frame(track, road, a)
		var fb := _frame(track, road, b)
		var ha := RaisedRoads.profile_height(profile, a + 0.01)
		var hb := RaisedRoads.profile_height(profile, b - 0.01)
		var pa: Vector3 = fa[0] + Vector3(0, ha, 0)
		var pb: Vector3 = fb[0] + Vector3(0, hb, 0)
		_bar(mb, pa + Vector3(0, -0.25, 0), pb + Vector3(0, -0.25, 0), half * 2.0 + 0.5, 0.4, STEEL)
		for side: float in [-1.0, 1.0]:
			_bar(mb, pa + (fa[2] as Vector3) * side * (half + 0.1) + Vector3(0, 0.25, 0), pb + (fb[2] as Vector3) * side * (half + 0.1) + Vector3(0, 0.25, 0), 0.25, 0.5, EDGE)
		if b - piece_from > DECK_PIECE_M:
			_mesh_node(track, mb, mat, "Deck")
			mb = MeshBuilder.new()
			piece_from = b
	_mesh_node(track, mb, mat, "Deck")
	for lip: float in road.lips:
		var strip := MeshBuilder.new()
		var f := _frame(track, road, lip - 0.6)
		var high := RaisedRoads.profile_height(profile, lip - 0.01)
		var low := RaisedRoads.profile_height(profile, lip + 1.0)
		var blocks := 10
		var w := half * 2.0 / blocks
		for i in blocks:
			var at: Vector3 = f[0] + (f[2] as Vector3) * (-half + (i + 0.5) * w)
			var col := RED if i % 2 == 0 else WHITE
			var turn := Basis(f[1], Vector3.UP, f[2])
			strip.box_turned(at + Vector3(0, high + 0.1, 0), Vector3(1.0, 0.06, w), col, turn)
			strip.box_turned(at + (f[1] as Vector3) * 0.75 + Vector3(0, (high + low) * 0.5 - 0.15, 0), Vector3(0.2, maxf(high - low, 0.3), w), col, turn)
		_mesh_node(track, strip, mat, "DropStrip")


static func _signs(track: Track, road: Dictionary, mat: Material) -> void:
	for lip: float in road.lips:
		var s := lip - SIGN_BEFORE_M
		var f := _frame(track, road, s)
		var h := RaisedRoads.profile_height(road.profile, s)
		var mb := MeshBuilder.new()
		var turn := Basis(f[1], Vector3.UP, f[2])
		var boards: Array[Vector3] = []
		for side: float in [-1.0, 1.0]:
			var at: Vector3 = f[0] + (f[2] as Vector3) * side * (float(road.half_w) - 0.2) + Vector3(0, h, 0)
			mb.box_turned(at + Vector3(0, 0.9, 0), Vector3(0.12, 1.8, 0.12), DARK, turn)
			mb.box_turned(at + Vector3(0, 2.1, 0), Vector3(0.1, 0.8, 1.6), EDGE, turn)
			boards.append(at + Vector3(0, 2.1, 0) - (f[1] as Vector3) * 0.07)
		_mesh_node(track, mb, mat, "JumpSign")
		for at in boards:
			var label := Label3D.new()
			label.text = "JUMP"
			label.font_size = 96
			label.pixel_size = 0.0052
			label.modulate = DARK
			label.outline_size = 0
			label.position = at
			label.basis = Basis(f[2], Vector3.UP, -(f[1] as Vector3))
			label.visibility_range_end = 160.0
			track.world_root.add_child(label)


## Up, flat, down, with yellow and black stripes on the two slopes.
static func _ramp(track: Track, ramp: Dictionary, mat: Material) -> void:
	var dir := Vector3(ramp.dir.x, 0.0, ramp.dir.y)
	var right := Vector3(-ramp.dir.y, 0.0, ramp.dir.x)
	var at: Vector2 = ramp.at
	var base := Vector3(at.x, track.height_at(at) - track.raised.lift(at) + Track.ROAD_Y + Track.ROAD_LIFT + 0.02, at.y)
	var half := float(ramp.half_len)
	var flat := half - float(ramp.ramp_len)
	var w := float(ramp.half_w)
	var top := Vector3(0, float(ramp.height), 0)
	var mb := MeshBuilder.new()
	for end: float in [-1.0, 1.0]:
		var foot: Vector3 = base + dir * end * half
		var head: Vector3 = base + dir * end * flat + top
		for i in 8:
			var a := foot.lerp(head, i / 8.0)
			var b := foot.lerp(head, (i + 1) / 8.0)
			mb.quad(a - right * w, a + right * w, b + right * w, b - right * w, EDGE if i % 2 == 0 else DARK)
		for side: float in [-1.0, 1.0]:
			mb.tri(foot + right * side * w, head + right * side * w, base + dir * end * flat + right * side * w, STEEL)
	mb.quad(base - dir * flat - right * w + top, base - dir * flat + right * w + top, base + dir * flat + right * w + top, base + dir * flat - right * w + top, STEEL)
	for side: float in [-1.0, 1.0]:
		var a := base - dir * flat + right * side * w
		var b := base + dir * flat + right * side * w
		mb.quad(a, b, b + top, a + top, STEEL)
	_mesh_node(track, mb, mat, "Ramp")
