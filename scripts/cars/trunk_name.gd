class_name TrunkName
extends RefCounted
## The car's short name in small raised chrome letters on the back of the trunk, on the cars with "trunk_name" in
## data/cars.json. The letters follow the surface: right of the trunk badge, else left of it, else below it. One mesh
## per car and kit, in the badges' material. Numbers in data/badge_fixes.json ("name").

const SIDES := [1, -1, 0]        # right of the badge (seen from behind), left, below
const LIFTS := [0.0, -0.02, 0.02, -0.04, 0.04, -0.06, 0.06, 0.09, -0.09, 0.12, 0.15]
const PUSHES := [0.0, 0.03, 0.06]
const CELL := 0.05               # spacing of the surface samples the letters are laid over

static var _names: Dictionary = {}    # car id -> name, only the cars that have one
static var _cache: Dictionary = {}    # "car/kit" -> {mesh, lid, u, v, size, fits}
static var _letters_of: Dictionary = {}


static func name_of(car_id: int) -> String:
	if _names.is_empty():
		for c: CarStats in CarDb.load_file("res://data/cars.json").roster:
			if c.trunk_name:
				_names[c.id] = c.display_name
	return _names.get(car_id, "")


## Puts the name on a car that has one; call after its badges. `badge` is the trunk badge's transform.
static func fit(root: Node3D, car_id: int, key: String, badge: Transform3D, badge_half: Vector3) -> void:
	var text := name_of(car_id)
	if text == "":
		return
	var body: Node3D = root.get_meta("body", root.get_child(0))
	var old := body.get_node_or_null("TrunkName")
	if old != null:
		old.free()
	if not _cache.has(key):
		_cache[key] = _place(CarBadge.faces(root), car_id, text, badge, badge_half)
	var mi := MeshInstance3D.new()
	mi.name = "TrunkName"
	mi.mesh = _cache[key].mesh
	mi.material_override = CarBadge.material()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = float(CarBadge.rules().name.hide_at)
	body.add_child(mi)


## The flat letters, centred on x and y with their back at z = 0, `scale` times the usual size.
static func letters(text: String) -> Dictionary:
	if _letters_of.has(text):
		return _letters_of[text]
	var rule: Dictionary = CarBadge.rules().name
	var tm := TextMesh.new()
	tm.font = load(UiTheme.FONT_HEAD)
	tm.font_size = 64
	tm.pixel_size = 0.001
	tm.curve_step = float(rule.curve_step)
	tm.depth = 0.002
	tm.text = "H"
	var cap := _bounds(tm.get_mesh_arrays()[Mesh.ARRAY_VERTEX]).size.y
	tm.text = text
	var arr := tm.get_mesh_arrays()
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var box := _bounds(verts)
	var k := minf(float(rule.height) / cap, float(rule.max_width) / box.size.x)
	var mid := box.get_center()
	var out_v := PackedVector3Array()
	var out_n := PackedVector3Array()
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var out_i := PackedInt32Array()
	for i in verts.size():
		var v := verts[i]
		out_v.append(Vector3((v.x - mid.x) * k, (v.y - mid.y) * k, float(rule.depth) if v.z > mid.z else 0.0))
		out_n.append(normals[i])
	for i in range(0, idx.size(), 3):
		if normals[idx[i]].z > -0.5:   # the backs lie on the paint and are never seen
			out_i.append_array([idx[i], idx[i + 1], idx[i + 2]])
	_letters_of[text] = {"verts": out_v, "normals": out_n, "index": out_i, "size": Vector2(box.size.x, box.size.y) * k}
	return _letters_of[text]


static func _bounds(verts: PackedVector3Array) -> AABB:
	var box := AABB(verts[0], Vector3.ZERO)
	for v in verts:
		box = box.expand(v)
	return box


static func _place(soup: PackedVector3Array, car_id: int, text: String, badge: Transform3D, badge_half: Vector3) -> Dictionary:
	var rule: Dictionary = CarBadge.rules().name
	var tail := -INF
	for v in soup:
		tail = maxf(tail, v.z)
	var lid := badge.basis.z.normalized().y > 0.7
	var around := {
		"body": CarBadge._near(soup, tail - 0.9, INF, 0.75),
		"lamps": CarBadge._near(CarGlb.marks_for(car_id).lamps, tail - 0.9, INF, 0.75),
		"out": Vector3.UP if lid else Vector3.BACK,
		"up": Vector3.FORWARD if lid else Vector3.UP,
		"tail": tail,
		"plate": -INF if lid else CarBadge.plate_top(CarGlb.marks_for(car_id).trim, tail, CarBadge.rules().place),
	}
	var flat := letters(text)
	var size: Vector2 = flat.size
	var scale := badge.basis.get_scale().x
	var half := Vector2(badge_half.x, badge_half.y) * scale
	var at_v := badge.origin.dot(around.up)
	var spot := {}
	for side: int in SIDES:
		for k: float in rule.scales:
			var s := size * k
			for lift: float in LIFTS:
				for push: float in PUSHES:
					var u := side * (half.x + float(rule.gap) + s.x * 0.5 + push)
					var v := at_v + lift
					if side == 0:
						u = 0.0
						v = at_v - half.y - float(rule.gap) * 0.5 - s.y * 0.5 - absf(lift) - push
					var grid := _sample(around, u, v, s)
					if not grid.is_empty():
						spot = {"u": u, "v": v, "k": k, "grid": grid, "fits": true}
						break
				if not spot.is_empty():
					break
			if not spot.is_empty():
				break
		if not spot.is_empty():
			break
	if spot.is_empty():   # nowhere: right of the badge, small, wherever the metal is
		var k: float = rule.scales[-1]
		var u := half.x + float(rule.gap) + size.x * k * 0.5
		spot = {"u": u, "v": at_v, "k": k, "grid": _sample(around, u, at_v, size * k, false), "fits": false}
	var fix: Array = CarBadge.rules().cars.get(str(car_id), {}).get("name", [0.0, 0.0])   # [right, up]
	spot.u += float(fix[0])
	spot.v += float(fix[1])
	var out: Vector3 = around.out
	var up: Vector3 = around.up
	var chrome := UiTheme.CHROME.srgb_to_linear()
	chrome.a = 0.0   # no logo on it
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	for i in flat.verts.size():
		var p: Vector3 = flat.verts[i] * Vector3(spot.k, spot.k, 1.0)
		var n: Vector3 = flat.normals[i]
		verts.append(Vector3.RIGHT * (spot.u + p.x) + up * (spot.v + p.y) + out * (_height(spot.grid, p.x, p.y) + float(rule.lift) + p.z))
		normals.append(Vector3.RIGHT * n.x + up * n.y + out * n.z)
		colors.append(chrome)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = normals
	arr[Mesh.ARRAY_COLOR] = colors
	var uvs := PackedVector2Array()
	uvs.resize(verts.size())
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_INDEX] = flat.index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return {"mesh": mesh, "lid": lid, "u": spot.u, "v": spot.v, "size": size * float(spot.k), "fits": spot.fits}


## Surface heights under a name of `size` centred at (u, v): {nx, ny, size, h}. {} where it may not go (strict): off the
## metal, over an edge, on a tail lamp or the plate, or under a wing. Not strict: whatever is there.
static func _sample(around: Dictionary, u: float, v: float, size: Vector2, strict: bool = true) -> Dictionary:
	var rule: Dictionary = CarBadge.rules().name
	if strict and v - size.y * 0.5 < float(around.plate):
		return {}
	var out: Vector3 = around.out
	var up: Vector3 = around.up
	var nx := maxi(ceili(size.x / CELL) + 1, 3)
	var ny := 4
	var h := PackedFloat32Array()
	for j in ny:
		for i in nx:
			var at := Vector3.RIGHT * (u + size.x * (i / float(nx - 1) - 0.5)) + up * (v + size.y * (j / float(ny - 1) - 0.5))
			var got := CarBadge.outer(around.body, at, out)
			if strict:
				if got == -INF or (out == Vector3.BACK and got < float(around.tail) - 0.4):
					return {}
				if (i > 0 and absf(got - h[-1]) > float(rule.max_step)) or (j > 0 and absf(got - h[h.size() - nx]) > float(rule.max_step)):
					return {}
				if CarBadge.outer(around.lamps, at, out) > got - 0.02:
					return {}
				var from := at - out * at.dot(out) + out * (got + 0.012)
				var body: PackedVector3Array = around.body
				for t in range(0, body.size(), 3):
					if Geometry3D.ray_intersects_triangle(from, out, body[t], body[t + 1], body[t + 2]) != null:
						return {}
			h.append(got if got > -INF else float(around.tail) if out == Vector3.BACK else 0.0)
	return {"nx": nx, "ny": ny, "size": size, "h": h}


static func _height(grid: Dictionary, x: float, y: float) -> float:
	var size: Vector2 = grid.size
	var nx: int = grid.nx
	var ny: int = grid.ny
	var fx := clampf(x / size.x + 0.5, 0.0, 1.0) * (nx - 1)
	var fy := clampf(y / size.y + 0.5, 0.0, 1.0) * (ny - 1)
	var i := mini(int(fx), nx - 2)
	var j := mini(int(fy), ny - 2)
	var h: PackedFloat32Array = grid.h
	return lerpf(lerpf(h[j * nx + i], h[j * nx + i + 1], fx - i), lerpf(h[(j + 1) * nx + i], h[(j + 1) * nx + i + 1], fx - i), fy - j)
