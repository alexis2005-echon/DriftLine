class_name VehicleModels
extends RefCounted
## GDM-31 / GDM-33: the vehicles nobody can own: the police cruiser, the chopper and traffic models (Big Rework page 4:
## hatch, sedan, suv, pickup, van, truck, bus, forklift, container_truck and traf_* GLBs; "hauler" is the pickup of the
## cargo run), with the same metas as a car (CarGlb.build). -Z is forward.

const POLICE := "res://assets/driftline_pack2/models/modes/Car_Police.glb"
const POLICE_SWAT := "res://assets/models/vehicles/Car_Police_SWAT.glb"
const SEMI_TRUCK := "res://assets/models/vehicles/Semi_Truck.glb"
const TRAFFIC_GLB_DIR := "res://assets/models/traffic/"
const TRAF_ALIASES := {
	"hatch": "traf_hatchA",
	"sedan": "traf_sedanA",
	"suv": "traf_suvA",
	"pickup": "traf_pickup",
	"van": "traf_vanA",
	"truck": "traf_truckA",
	"bus": "traf_bus",
	"forklift": "traf_forklift",
	"container_truck": "traf_container_truck",
}
const TRAF_FALLBACK := {
	"traf_hatchA": "hatch", "traf_hatchB": "hatch",
	"traf_sedanA": "sedan", "traf_sedanB": "sedan", "traf_sedanC": "sedan", "traf_sedanD": "sedan",
	"traf_suvA": "suv", "traf_suvB": "suv",
	"traf_pickup": "pickup",
	"traf_vanA": "van", "traf_vanB": "van", "traf_cargoVan": "van",
	"traf_truckA": "truck", "traf_truckB": "truck",
	"traf_bus": "bus",
	"traf_forklift": "forklift",
	"traf_container_truck": "container_truck",
}
const GLASS := Color("#1c2a3a")
const DARK := Color("#20242b")
const CHROME := Color("#c9ced6")
const TYRE := Color("#17181c")
const HEAD := Color("#fff6d8")
const WHEEL_SIDES := 14
static var _cache := {}
static var _traf_cache := {}
static var _warned_missing := {}


## Resolves a traffic kind (either traf_* or reworked legacy alias) to its traf_ GLB path, or "" if not a traf_ kind.
static func traf_glb_path(kind: String) -> String:
	if kind.begins_with("traf_"):
		return TRAFFIC_GLB_DIR + kind + ".glb"
	if TRAF_ALIASES.has(kind):
		return TRAFFIC_GLB_DIR + str(TRAF_ALIASES[kind]) + ".glb"
	return ""


static func instance(kind: String, col: Color = Color.WHITE) -> Node3D:
	if kind == "police":
		return _police_roster(4, 1, "police")
	if kind == "police_suv":
		return _police_roster(70, 1, "police_suv")
	if kind == "police_tier_a":
		return _police_roster(73, 2, "police_tier_a")
	if kind == "police_swat":
		return _glb_special(POLICE_SWAT, "police_swat", true)
	if kind == "semi_truck":
		return _glb_special(SEMI_TRUCK, "semi_truck", false)
	var traf_path := traf_glb_path(kind)
	if traf_path != "":
		var glb_node := _glb_traffic(traf_path, kind, col)
		if glb_node != null:
			return glb_node
	var fb_kind := str(TRAF_FALLBACK.get(kind, kind))
	return _procedural_traffic(fb_kind, col)


static func _procedural_traffic(kind: String, col: Color) -> Node3D:
	var key := kind + col.to_html()
	if not _cache.has(key):
		_cache[key] = _traffic(kind, col)
	var d: Dictionary = _cache[key]
	var root := Node3D.new()
	var body := Node3D.new()
	root.add_child(body)
	var body_mat := MeshBuilder.material()
	_mesh(body, d.body, body_mat)
	var tail := _glow(Color(1.0, 0.1, 0.06))
	_mesh(body, d.tail, tail)
	root.set_meta("tail_mat", tail)
	if d.has("head"):
		var head_mat := CarGlb.make_head_material()
		_mesh(body, d.head, head_mat)
		root.set_meta("head_mat", head_mat)
	if d.has("head_lamps"):
		root.set_meta("head_lamps", d.head_lamps)
	if d.has("bar"):
		var a := _glow(Color(1.0, 0.1, 0.1))
		var b := _glow(Color(0.1, 0.3, 1.0))
		_mesh(body, d.bar[0], a)
		_mesh(body, d.bar[1], b)
		root.set_meta("bar", [a, b])
	var fronts := []
	for w: Array in d.front:
		var n := _mesh(root, w[0], MeshBuilder.material())
		n.position = w[1]
		fronts.append(n)
	var rear: MeshInstance3D = null
	if d.has("rear"):
		rear = _mesh(root, d.rear[0], MeshBuilder.material())
		rear.position = d.rear[1]
	if d.has("blinkers"):
		var amber := _glow(Color(1.0, 0.62, 0.05))
		amber.emission_energy_multiplier = 3.0
		var sides := []
		for mesh: Mesh in d.blinkers:
			var n := _mesh(body, mesh, amber)
			n.visible = false
			sides.append(n)
		root.set_meta("blinkers", sides)
	if d.has("load"):
		var load_mi := MeshInstance3D.new()
		load_mi.mesh = d.load
		load_mi.material_override = body_mat
		body.add_child(load_mi)
		root.set_meta("load", load_mi)
	for m: Array in [["body", body], ["front_wheels", fronts], ["rear_wheels", rear], ["wheel_r", d.wheel_r], ["length", d.length], ["width", d.width], ["roof_y", d.roof]]:
		root.set_meta(m[0], m[1])
	return root


## Loads a reworked traf_*.glb traffic vehicle, preserving Body blend shapes, wheel pivots, lamps, and Load/MountedSedan nodes.
## Cached once per session; falls back to procedural builder (with one push_warning) if missing.
static func _glb_traffic(path: String, kind: String, col: Color) -> Node3D:
	if not _traf_cache.has(path):
		if not ResourceLoader.exists(path):
			if not _warned_missing.has(path):
				_warned_missing[path] = true
				push_warning("VehicleModels: missing traffic GLB '%s' for kind '%s', falling back to procedural model." % [path, kind])
			return null
		var scene := load(path) as PackedScene
		if scene == null:
			if not _warned_missing.has(path):
				_warned_missing[path] = true
				push_warning("VehicleModels: failed to load traffic GLB '%s' for kind '%s', falling back to procedural model." % [path, kind])
			return null
		_traf_cache[path] = scene
	var packed: PackedScene = _traf_cache[path]
	var src := packed.instantiate() as Node3D
	if src == null:
		return null

	var root := Node3D.new()
	var body := Node3D.new()
	body.name = "BodyRoot"
	root.add_child(body)

	var tail_mat := _glow(Color(1.0, 0.1, 0.06))
	var head_mat := CarGlb.make_head_material()
	var paint_mat: StandardMaterial3D = null
	var fronts: Array = []
	var rears: Array = []
	var head_centers: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
	var head_found := [false, false]
	var wheel_r := 0.34
	var box := AABB()
	var has_box := false
	var load_node: Node3D = null
	var body_mesh: MeshInstance3D = null

	var meshes := src.find_children("*", "MeshInstance3D", true, false)
	for ch in meshes:
		var mi := ch as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		var xf := Transform3D.IDENTITY
		var up: Node = mi
		while up != src and up != null:
			xf = (up as Node3D).transform * xf
			up = up.get_parent()
		var nm := str(mi.name)
		var local_box := mi.mesh.get_aabb()
		var world_box := xf * local_box
		if not has_box:
			box = world_box
			has_box = true
		else:
			box = box.merge(world_box)

		var clone := MeshInstance3D.new()
		clone.name = nm
		clone.mesh = mi.mesh
		clone.transform = xf

		if nm == "WheelFL" or nm == "WheelFR":
			wheel_r = maxf(local_box.size.y * 0.5, 0.2)
			root.add_child(clone)
			fronts.append(clone)
			continue
		if nm == "WheelRL" or nm == "WheelRR":
			rears.append(clone)
			continue

		if nm == "HeadLamp_L" or nm == "HeadLamp_R":
			for s in clone.mesh.get_surface_count():
				clone.set_surface_override_material(s, head_mat)
			var side_i := 0 if nm == "HeadLamp_L" else 1
			head_centers[side_i] = world_box.get_center()
			head_found[side_i] = true
		elif nm == "TailLamp_L" or nm == "TailLamp_R":
			for s in clone.mesh.get_surface_count():
				clone.set_surface_override_material(s, tail_mat)
		else:
			for s in clone.mesh.get_surface_count():
				var sm := clone.mesh.surface_get_material(s)
				if sm is BaseMaterial3D and sm.resource_name == "Traf_Paint":
					if paint_mat == null:
						paint_mat = (sm as BaseMaterial3D).duplicate() as StandardMaterial3D
						if paint_mat != null:
							paint_mat.albedo_color = col
					if paint_mat != null:
						clone.set_surface_override_material(s, paint_mat)
		body.add_child(clone)
		if nm == "Body":
			body_mesh = clone
		elif nm == "Load":
			load_node = clone

	var rear_pivot: Node3D = null
	if not rears.is_empty():
		var ry := 0.0
		var rz := 0.0
		for rw: MeshInstance3D in rears:
			ry += rw.position.y
			rz += rw.position.z
		ry /= float(rears.size())
		rz /= float(rears.size())
		rear_pivot = Node3D.new()
		rear_pivot.name = "RearAxle"
		rear_pivot.position = Vector3(0.0, ry, rz)
		root.add_child(rear_pivot)
		for rw: MeshInstance3D in rears:
			rw.position -= rear_pivot.position
			rear_pivot.add_child(rw)

	src.free()

	var length := box.size.z if has_box else 4.5
	var width := box.size.x if has_box else 1.8
	var roof_y := box.end.y if has_box else 1.5
	var z_front := box.position.z if has_box else -length * 0.5
	var z_rear := box.end.z if has_box else length * 0.5
	if not head_found[0]:
		head_centers[0] = Vector3(-width * 0.34, roof_y * 0.45, z_front)
	if not head_found[1]:
		head_centers[1] = Vector3(width * 0.34, roof_y * 0.45, z_front)

	var blinkers := []
	for s: float in [-1.0, 1.0]:
		var b := MeshBuilder.new()
		for z: float in [z_front + 0.06, z_rear - 0.06]:
			_bx(b, Vector3(s * (width * 0.45), roof_y * 0.48, z), Vector3(0.18, 0.10, 0.07), Color.WHITE)
		var bmi := _mesh(body, b.commit(0.0, true), _glow(Color(1.0, 0.62, 0.05)))
		bmi.visible = false
		blinkers.append(bmi)

	root.set_meta("body", body)
	if body_mesh != null:
		root.set_meta("body_mesh", body_mesh)
	root.set_meta("tail_mat", tail_mat)
	root.set_meta("head_mat", head_mat)
	root.set_meta("head_lamps", head_centers)
	root.set_meta("front_wheels", fronts)
	root.set_meta("rear_wheels", rear_pivot)
	root.set_meta("blinkers", blinkers)
	root.set_meta("wheel_r", wheel_r)
	root.set_meta("length", length)
	root.set_meta("width", width)
	root.set_meta("roof_y", roof_y)
	root.set_meta("paint", col)
	if load_node != null:
		root.set_meta("load", load_node)
	return root


static func _mesh(parent: Node3D, mesh: Mesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	for s in mesh.get_surface_count():
		mi.set_surface_override_material(s, mat)
	parent.add_child(mi)
	return mi


static func _glow(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c.darkened(0.5)
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = 0.4
	return m


## Sleek low-profile aerodynamic V-swept LED police lightbar replacing the old boxy cubes (<= 96 tris).
## Sets meta("bar", [red_mat, blue_mat]) so CarController & RoadHazard can flash it directly.
static func lightbar_node(width: float = 1.12) -> Node3D:
	var root := Node3D.new()
	root.name = "Lightbar"
	var hw := width * 0.5
	var h := 0.068
	var housing_mb := MeshBuilder.new()
	var dark := Color("#16191f")
	var white_led := Color("#eef4ff")
	# Center aerodynamic housing spine + low-profile mounting feet
	housing_mb.box(Vector3(0.0, h * 0.5 + 0.02, 0.0), Vector3(width * 0.34, h, 0.22), dark, true)
	for s: float in [-1.0, 1.0]:
		housing_mb.box(Vector3(s * hw * 0.68, 0.015, 0.0), Vector3(0.09, 0.036, 0.19), dark, true)
		# Sleek top & bottom dark trim cap framing the LED pods
		var x0 := s * width * 0.17
		var x1 := s * hw
		var z_f0 := -0.105
		var z_f1 := -0.055
		var z_b0 := 0.105
		var z_b1 := 0.065
		var yb := 0.022
		var yt := yb + h
		_q(housing_mb, Vector3(x0, yt, z_f0), Vector3(x1, yt - 0.01, z_f1), Vector3(x1, yt - 0.01, z_b1), Vector3(x0, yt, z_b0), dark, Vector3.UP)
		_q(housing_mb, Vector3(x0, yb, z_f0), Vector3(x0, yb, z_b0), Vector3(x1, yb + 0.005, z_b1), Vector3(x1, yb + 0.005, z_f1), dark, Vector3.DOWN)
		# Center front takedown white LED strip
		housing_mb.box(Vector3(s * 0.075, yb + h * 0.5, -0.112), Vector3(0.11, h * 0.52, 0.02), white_led, true)
	var housing_mi := _mesh(root, housing_mb.commit(0.0, true), MeshBuilder.material())
	housing_mi.name = "Housing"

	var red_mat := _glow(Color(1.0, 0.1, 0.08))
	var blue_mat := _glow(Color(0.1, 0.35, 1.0))
	for side_i in 2:
		var s := -1.0 if side_i == 0 else 1.0
		var pod := MeshBuilder.new()
		var x0 := s * width * 0.18
		var x1 := s * (hw - 0.015)
		var yb := 0.026
		var yt := yb + h - 0.014
		var zf0 := -0.108
		var zf1 := -0.058
		var zb0 := 0.108
		var zb1 := 0.068
		_q(pod, Vector3(x0, yb, zf0), Vector3(x1, yb + 0.004, zf1), Vector3(x1, yt - 0.006, zf1), Vector3(x0, yt, zf0), Color.WHITE, Vector3.FORWARD)
		_q(pod, Vector3(x0, yb, zb0), Vector3(x0, yt, zb0), Vector3(x1, yt - 0.006, zb1), Vector3(x1, yb + 0.004, zb1), Color.WHITE, Vector3.BACK)
		_q(pod, Vector3(x1, yb + 0.004, zf1), Vector3(x1, yb + 0.004, zb1), Vector3(x1, yt - 0.006, zb1), Vector3(x1, yt - 0.006, zf1), Color.WHITE, Vector3(s, 0.0, 0.0))
		var pmi := _mesh(root, pod.commit(0.0, true), red_mat if side_i == 0 else blue_mat)
		pmi.name = "PodRed" if side_i == 0 else "PodBlue"
	root.set_meta("bar", [red_mat, blue_mat])
	return root


## Builds a police force vehicle directly from its approved roster GLB (Precinct=4, Warden=70, Vanguard=73)
## with its object-space police shader look and sleek low-profile LED lightbar.
static func _police_roster(car_id: int, police_look: int, fallback_kind: String) -> Node3D:
	var path := CarGlb.path_for(car_id)
	if path == "":
		var fb_key := fallback_kind + "_fb"
		if not _cache.has(fb_key):
			_cache[fb_key] = _police()
		var d: Dictionary = _cache[fb_key]
		var r := Node3D.new()
		var b := Node3D.new()
		r.add_child(b)
		_mesh(b, d.body, MeshBuilder.material())
		var tail_fb := _glow(Color(1.0, 0.1, 0.06))
		_mesh(b, d.tail, tail_fb)
		r.set_meta("tail_mat", tail_fb)
		if d.has("head"):
			var head_fb := CarGlb.make_head_material()
			_mesh(b, d.head, head_fb)
			r.set_meta("head_mat", head_fb)
		if d.has("head_lamps"):
			r.set_meta("head_lamps", d.head_lamps)
		var bar := lightbar_node(1.12)
		bar.position = Vector3(0.0, float(d.roof) - 0.01, 0.04)
		b.add_child(bar)
		r.set_meta("bar", bar.get_meta("bar"))
		for m: Array in [["body", b], ["front_wheels", []], ["rear_wheels", null], ["wheel_r", d.wheel_r], ["length", d.length], ["width", d.width], ["roof_y", d.roof]]:
			r.set_meta(m[0], m[1])
		return r
	var root := CarGlb.build(car_id, path, Color("#141820"), 1.0, Color(0, 0, 0, 0))
	var pmat: Variant = root.get_meta("paint_mat", null)
	if pmat is ShaderMaterial:
		(pmat as ShaderMaterial).set_shader_parameter("police_look", police_look)
	var body_node := root.get_meta("body", root) as Node3D
	var roof_y := float(root.get_meta("roof_y", 1.44))
	var w := float(root.get_meta("width", 1.94))
	var bar := lightbar_node(clampf(w * 0.62, 1.0, 1.26))
	bar.position = Vector3(0.0, roof_y - 0.01, 0.04 if car_id != 70 else -0.05)
	body_node.add_child(bar)
	root.set_meta("bar", bar.get_meta("bar"))
	root.set_meta("tris", CarKit.triangle_count(root))
	return root


## Loads a special vehicle GLB (SWAT armored van or semi-truck with removable "Load" cargo mesh).
static func _glb_special(path: String, cache_key: String, add_bar: bool) -> Node3D:
	if not _cache.has(cache_key):
		var src := (load(path) as PackedScene).instantiate() as Node3D
		var parts := {"body": [], "tail": [], "head": [], "load": []}
		var turn := Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
		for ch in src.find_children("*", "MeshInstance3D", true, false):
			var mi := ch as MeshInstance3D
			var is_load := str(mi.name).begins_with("Load")
			var xf := Transform3D.IDENTITY
			var up: Node = mi
			while up != src and up != null:
				xf = (up as Node3D).transform * xf
				up = up.get_parent()
			xf = turn * xf
			for s in mi.mesh.get_surface_count():
				var mat := mi.mesh.surface_get_material(s) as BaseMaterial3D
				var name_ := mat.resource_name if mat != null else ""
				var col := mat.albedo_color if mat != null else Color.GRAY
				var item := [mi.mesh, s, xf, col]
				if is_load:
					parts.load.append(item)
				elif name_.contains("Tail"):
					parts.tail.append(item)
				elif name_.contains("Head"):
					parts.head.append(item)
				else:
					parts.body.append(item)
		src.free()
		var body_mesh := _bake(parts.body, Vector3.ZERO)
		var box := body_mesh.get_aabb()
		var tail_mesh: ArrayMesh = _bake(parts.tail, Vector3.ZERO) if not parts.tail.is_empty() else _lamps(box.size.x * 0.36, 0.85, box.end.z)
		var head_mesh: ArrayMesh = _bake(parts.head, Vector3.ZERO) if not parts.head.is_empty() else _lamps(box.size.x * 0.36, 0.95, box.position.z)
		var entry := {
			"body": body_mesh, "tail": tail_mesh, "head": head_mesh,
			"head_lamps": _head_centers(head_mesh, box.size.x * 0.36, 0.95, box.position.z),
			"wheel_r": 0.49, "length": box.size.z, "width": box.size.x, "roof": box.end.y,
		}
		if not parts.load.is_empty():
			entry["load"] = _bake(parts.load, Vector3.ZERO)
		_cache[cache_key] = entry
	var d: Dictionary = _cache[cache_key]
	var root := Node3D.new()
	var body := Node3D.new()
	root.add_child(body)
	var bmat := MeshBuilder.material()
	_mesh(body, d.body, bmat)
	var tail := _glow(Color(1.0, 0.1, 0.06))
	_mesh(body, d.tail, tail)
	root.set_meta("tail_mat", tail)
	var head_mat := CarGlb.make_head_material()
	_mesh(body, d.head, head_mat)
	root.set_meta("head_mat", head_mat)
	root.set_meta("head_lamps", d.head_lamps)
	if add_bar:
		var bar := lightbar_node(clampf(float(d.width) * 0.56, 1.15, 1.4))
		bar.position = Vector3(0.0, float(d.roof) - 0.05, -0.55)
		body.add_child(bar)
		root.set_meta("bar", bar.get_meta("bar"))
	if d.has("load"):
		var load_mi := _mesh(body, d.load, bmat)
		load_mi.name = "Load"
		root.set_meta("load", load_mi)
	var blinkers := []
	for s: float in [-1.0, 1.0]:
		var b := MeshBuilder.new()
		for z: float in [-float(d.length) * 0.5 + 0.08, float(d.length) * 0.5 - 0.08]:
			_bx(b, Vector3(s * (float(d.width) * 0.45), 1.0, z), Vector3(0.22, 0.12, 0.08), Color.WHITE)
		var bmi := _mesh(body, b.commit(0.0, true), _glow(Color(1.0, 0.62, 0.05)))
		bmi.visible = false
		blinkers.append(bmi)
	root.set_meta("blinkers", blinkers)
	for m: Array in [["body", body], ["front_wheels", []], ["rear_wheels", null], ["wheel_r", d.wheel_r], ["length", d.length], ["width", d.width], ["roof_y", d.roof]]:
		root.set_meta(m[0], m[1])
	return root


## The cruiser of the asset pack, baked from its many parts into seven meshes. It is modelled facing +Z.
static func _police() -> Dictionary:
	var src := (load(POLICE) as PackedScene).instantiate() as Node3D
	var parts := {"body": [], "tail": [], "head": [], "red": [], "blue": []}
	var wheels := {}
	var turn := Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
	for ch in src.find_children("*", "MeshInstance3D", true, false):
		var mi := ch as MeshInstance3D
		var nm := str(mi.name).to_lower()
		if nm.contains("col") and nm.contains("conv"):
			continue
		var xf := Transform3D.IDENTITY
		var wheel := ""
		var up: Node = mi
		while up != src and up != null:
			xf = (up as Node3D).transform * xf
			if str(up.name).begins_with("Wheel_"):
				wheel = str(up.name).substr(0, 8)
			up = up.get_parent()
		xf = turn * xf
		for s in mi.mesh.get_surface_count():
			var mat := mi.mesh.surface_get_material(s) as BaseMaterial3D
			var name_ := mat.resource_name if mat != null else ""
			var col := mat.albedo_color if mat != null else Color.GRAY
			var item := [mi.mesh, s, xf, col]
			if wheel != "":
				wheels.get_or_add(wheel, []).append(item)
			elif name_.contains("Light_Red"):
				parts.red.append(item)
			elif name_.contains("Light_Blue"):
				parts.blue.append(item)
			elif name_.contains("Tail") or name_.contains("Rear"):
				parts.tail.append(item)
			elif name_.contains("Head"):
				parts.head.append(item)
			else:
				parts.body.append(item)
	src.free()
	var body := _bake(parts.body, Vector3.ZERO)
	var box := body.get_aabb()
	var front := []
	var rear_items := []
	var rear_at := Vector3.ZERO
	var r := 0.33
	for id: String in wheels:
		var c := _bake(wheels[id], Vector3.ZERO).get_aabb()
		var at := c.get_center()
		r = c.size.y * 0.5
		if at.z < 0.0:
			front.append([_bake(wheels[id], at), at])
		else:
			rear_items.append_array(wheels[id])
			rear_at = Vector3(0.0, at.y, at.z)
	var tail: ArrayMesh = _bake(parts.tail, Vector3.ZERO) if not parts.tail.is_empty() else _lamps(box.size.x * 0.36, 0.72, box.end.z)
	var head: ArrayMesh = _bake(parts.head, Vector3.ZERO) if not parts.head.is_empty() else _lamps(box.size.x * 0.36, 0.68, box.position.z)
	return {"body": body, "tail": tail, "head": head, "head_lamps": _head_centers(head, box.size.x * 0.36, 0.68, box.position.z),
		"bar": [_bake(parts.red, Vector3.ZERO), _bake(parts.blue, Vector3.ZERO)], "front": front, "rear": [_bake(rear_items, rear_at), rear_at],
		"wheel_r": r, "length": box.size.z, "width": box.size.x, "roof": box.end.y}


static func _bake(items: Array, off: Vector3) -> ArrayMesh:
	var mb := MeshBuilder.new()
	for it: Array in items:
		var arr: Array = (it[0] as Mesh).surface_get_arrays(it[1])
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var ix: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(v.size()))
		var xf: Transform3D = it[2]
		for k in range(0, ix.size(), 3):
			mb.tri(xf * v[ix[k]] - off, xf * v[ix[k + 1]] - off, xf * v[ix[k + 2]] - off, it[3])
	return mb.commit(0.0)


static func _lamps(x: float, y: float, z: float, tall: float = 0.14) -> ArrayMesh:
	var mb := MeshBuilder.new()
	for k: float in [-1.0, 1.0]:
		mb.box(Vector3(x * k, y, z), Vector3(0.3, tall, 0.06), Color.WHITE)
	return mb.commit(0.0)


## Left and right headlight bulb front-face centers from a baked head mesh.
static func _head_centers(mesh: ArrayMesh, fb_x: float, fb_y: float, fb_z: float) -> Array[Vector3]:
	var out: Array[Vector3] = [Vector3(-fb_x, fb_y, fb_z), Vector3(fb_x, fb_y, fb_z)]
	if mesh == null or mesh.get_surface_count() == 0:
		return out
	var sum := [Vector3.ZERO, Vector3.ZERO]
	var n := [0, 0]
	var front_z := [INF, INF]
	for s in mesh.get_surface_count():
		var verts: PackedVector3Array = mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
		for v: Vector3 in verts:
			var side := 0 if v.x < 0.0 else 1
			sum[side] += v
			n[side] += 1
			front_z[side] = minf(front_z[side], v.z)
	for s in 2:
		if n[s] > 0:
			var avg: Vector3 = sum[s] / float(n[s])
			out[s] = Vector3(avg.x, avg.y, lerpf(avg.z, front_z[s], 0.8))
	return out


# --- traffic: eight low-poly models, 500 to 730 triangles (docs/DRIFTLINE_Traffic_Models_Reference.txt) --------------

## st: [z, y0, y1, half width low, mid, top] from nose to tail.
static func _hull(mb: MeshBuilder, st: Array, side: Color, top: Color) -> void:
	var ring := func(s: Array, k: float) -> Array:
		var m: float = lerpf(s[1], s[2], 0.55)
		return [Vector3(s[3] * k, s[1], s[0]), Vector3(s[4] * k, m, s[0]), Vector3(s[5] * k, s[2], s[0])]
	for i in st.size() - 1:
		var a: Array = ring.call(st[i], 1.0)
		var b: Array = ring.call(st[i + 1], 1.0)
		var c: Array = ring.call(st[i], -1.0)
		var e: Array = ring.call(st[i + 1], -1.0)
		for k in 2:
			_q(mb, a[k], b[k], b[k + 1], a[k + 1], side, Vector3.RIGHT)
			_q(mb, c[k], e[k], e[k + 1], c[k + 1], side, Vector3.LEFT)
		_q(mb, a[2], b[2], e[2], c[2], top, Vector3.UP + Vector3(0, 0, signf(st[i + 1][2] - st[i][2]) * -0.5))
	for end: Array in [[st[0], Vector3.FORWARD], [st[st.size() - 1], Vector3.BACK]]:
		var a: Array = ring.call(end[0], 1.0)
		var c: Array = ring.call(end[0], -1.0)
		for k in 2:
			_q(mb, a[k], a[k + 1], c[k + 1], c[k], side, end[1])


## A quad facing n, whichever way round its corners come (clockwise is the front in Godot).
static func _q(mb: MeshBuilder, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color, n: Vector3) -> void:
	if ((b - a).cross(c - a) + (c - a).cross(d - a)).dot(n) > 0.0:
		mb.tri(a, c, b, col)
		mb.tri(a, d, c, col)
	else:
		mb.tri(a, b, c, col)
		mb.tri(a, c, d, col)


static func _bx(mb: MeshBuilder, at: Vector3, size: Vector3, col: Color) -> void:
	mb.box(at, size, col, true)


## Head lamps go to the head mesh (controllable glow), red lamps to the tail mesh, grille and bumpers on the body.
static func _ends(mb: MeshBuilder, tail: MeshBuilder, head: MeshBuilder, w: float, y: float, zf: float, zr: float, h: float = 0.14) -> void:
	for s: float in [-1.0, 1.0]:
		_bx(head, Vector3(s * (w - 0.24), y, zf), Vector3(0.36, h, 0.06), Color.WHITE)
		_bx(tail, Vector3(s * (w - 0.2), y + 0.06, zr), Vector3(0.28, h + 0.06, 0.06), Color.WHITE)
	_bx(mb, Vector3(0, y - 0.02, zf), Vector3((w - 0.5) * 2.0, h * 0.9, 0.04), DARK)
	_bx(mb, Vector3(0, y - 0.28, zf - 0.03), Vector3(w * 1.9, 0.16, 0.1), Color("#33383f"))
	_bx(mb, Vector3(0, y - 0.28, zr + 0.03), Vector3(w * 1.9, 0.18, 0.1), Color("#33383f"))
	_bx(mb, Vector3(0, y - 0.05, zr + 0.03), Vector3(0.44, 0.13, 0.03), Color("#f2f2ee"))


## Glass house: z = [cowl, windscreen top, roof end, bottom of the rear glass]; posts: shares along it for more pillars.
static func _house(mb: MeshBuilder, z: Array, y0: float, y1: float, w: float, wt: float, paint: Color, posts: Array = []) -> void:
	var f := [Vector3(w, y0, z[0]), Vector3(wt, y1, z[1])]
	var r := [Vector3(w, y0, z[3]), Vector3(wt, y1, z[2])]
	var flip := Vector3(-1, 1, 1)
	for s: Vector3 in [Vector3.ONE, flip]:
		_q(mb, f[0] * s, r[0] * s, r[1] * s, f[1] * s, GLASS, Vector3(s.x, 0, 0))
	_q(mb, f[0], f[1], f[1] * flip, f[0] * flip, GLASS, Vector3(0, 0.4, -1))
	_q(mb, r[0], r[1], r[1] * flip, r[0] * flip, GLASS, Vector3(0, 0.4, 1))
	_bx(mb, Vector3(0, y1 + 0.02, (z[1] + z[2]) * 0.5), Vector3(wt * 2.0 + 0.04, 0.07, z[2] - z[1] + 0.06), paint)
	for t: float in [0.0, 1.0] + posts:   # pillars as thin plates over the glass
		for s: float in [1.0, -1.0]:
			var b := lerpf(z[0], z[3], t)
			var u := lerpf(z[1], z[2], t)
			var d := 0.075
			_q(mb, Vector3((w + 0.012) * s, y0, b - d), Vector3((w + 0.012) * s, y0, b + d),
					Vector3((wt + 0.012) * s, y1, u + d), Vector3((wt + 0.012) * s, y1, u - d), paint, Vector3(s, 0, 0))
			if t == 0.0 or t == 1.0:
				var o := -0.012 if t == 0.0 else 0.012
				_q(mb, Vector3(w * s, y0, b + o), Vector3((w - 0.1) * s, y0, b + o),
						Vector3((wt - 0.1) * s, y1, u + o), Vector3(wt * s, y1, u + o), paint, Vector3(0, 0.3, signf(o)))


static func _disc(mb: MeshBuilder, c: Vector3, r: float, s: float, col: Color) -> void:
	for k in WHEEL_SIDES:
		var a := TAU * k / WHEEL_SIDES
		var b := TAU * (k + 1) / WHEEL_SIDES
		var p := c + Vector3(0, sin(a) * r, cos(a) * r)
		var q := c + Vector3(0, sin(b) * r, cos(b) * r)
		if (p - c).cross(q - c).x * s > 0.0:
			mb.tri(c, q, p, col)
		else:
			mb.tri(c, p, q, col)


## A wheel around `at`; s: the side of the car it is on (its face looks that way).
static func _wheel(mb: MeshBuilder, at: Vector3, s: float, r: float, w: float) -> void:
	_disc(mb, at + Vector3(s * 0.02, 0, 0), r, s, TYRE)
	_disc(mb, at + Vector3(s * 0.03, 0, 0), r * 0.62, s, CHROME)
	_disc(mb, at + Vector3(s * 0.035, 0, 0), r * 0.2, s, DARK)
	for k in WHEEL_SIDES:
		var a := TAU * k / WHEEL_SIDES
		var b := TAU * (k + 1) / WHEEL_SIDES
		var p := Vector3(0, sin(a) * r, cos(a) * r)
		var q := Vector3(0, sin(b) * r, cos(b) * r)
		var out := at + Vector3(s * 0.02, 0, 0)
		var deep := at - Vector3(s * w, 0, 0)
		_q(mb, out + p, out + q, deep + q, deep + p, TYRE, p + q)


static func _traffic(kind: String, col: Color) -> Dictionary:
	var mb := MeshBuilder.new()
	var tail := MeshBuilder.new()
	var head := MeshBuilder.new()
	var lo := col.darkened(0.12)
	var axle := [-1.2, 1.2]   # front and rear axle
	var track := 0.84         # half of it
	var r := 0.31
	var wide := 0.2
	var lamp := Vector3(-1.88, 1.87, 0.68)   # nose, tail, height
	var load_mb: MeshBuilder = null
	match kind:
		"hatch":
			_hull(mb, [[-1.9, .3, .62, .72, .78, .66], [-1.72, .24, .8, .8, .84, .74], [-.85, .24, .93, .82, .86, .78],
					[1.6, .24, .98, .82, .86, .78], [1.88, .32, .9, .74, .8, .72]], lo, col)
			_house(mb, [-.95, -.35, 1.25, 1.72], .93, 1.46, .76, .62, col, [.45])
			_ends(mb, tail, head, .8, lamp.z, lamp.x, lamp.y)
		"sedan":
			_hull(mb, [[-2.25, .3, .6, .74, .8, .68], [-2.05, .24, .76, .82, .87, .76], [-.95, .24, .92, .84, .88, .8],
					[1.35, .24, .96, .84, .88, .8], [2.05, .26, .94, .82, .86, .76], [2.25, .34, .84, .74, .8, .7]], lo, col)
			_house(mb, [-1.05, -.35, .75, 1.5], .92, 1.42, .78, .62, col, [.5])
			axle = [-1.4, 1.36]
			track = 0.86
			r = 0.32
			lamp = Vector3(-2.23, 2.24, 0.66)
			_ends(mb, tail, head, .82, lamp.z, lamp.x, lamp.y)
		"suv":
			_hull(mb, [[-2.25, .42, .86, .78, .84, .74], [-2.1, .34, 1.0, .86, .92, .82], [-1.0, .34, 1.12, .88, .93, .86],
					[2.05, .34, 1.14, .88, .93, .86], [2.25, .44, 1.05, .8, .86, .78]], lo, col)
			_house(mb, [-1.05, -.5, 1.85, 2.12], 1.11, 1.72, .84, .72, col, [.38, .7])
			for s: float in [-1.0, 1.0]:
				_bx(mb, Vector3(.66 * s, 1.82, .65), Vector3(.05, .06, 2.0), DARK)
			axle = [-1.36, 1.38]
			track = 0.92
			r = 0.38
			wide = 0.24
			lamp = Vector3(-2.24, 2.24, 0.84)
			_ends(mb, tail, head, .88, lamp.z, lamp.x, lamp.y, .18)
		"pickup", "hauler":
			_hull(mb, [[-2.6, .46, .9, .8, .86, .76], [-2.42, .38, 1.02, .88, .94, .84], [-1.35, .38, 1.14, .9, .95, .88],
					[.35, .38, 1.14, .9, .95, .88]], lo, col)
			_hull(mb, [[.35, .38, .72, .9, .95, .93], [2.6, .42, .72, .88, .93, .9]], lo, Color("#3a4048"))
			for s: float in [-1.0, 1.0]:
				_bx(mb, Vector3(.9 * s, .93, 1.5), Vector3(.1, .44, 2.3), col)
			_bx(mb, Vector3(0, .93, .42), Vector3(1.8, .44, .08), col)
			_bx(mb, Vector3(0, .9, 2.6), Vector3(1.86, .38, .08), col)
			_house(mb, [-1.4, -.85, .15, .33], 1.13, 1.74, .86, .74, col, [.55])
			axle = [-1.65, 1.6]
			track = 0.94
			r = 0.4
			wide = 0.26
			lamp = Vector3(-2.6, 2.62, 0.86)
			_ends(mb, tail, head, .9, lamp.z, lamp.x, lamp.y, .18)
		"van":
			_hull(mb, [[-2.4, .36, .9, .8, .88, .8], [-2.28, .3, 1.05, .88, .93, .86], [2.4, .3, 1.08, .88, .93, .88]], lo, col)
			_hull(mb, [[-.85, 1.0, 1.98, .9, .9, .76], [2.38, 1.0, 2.02, .9, .9, .78]], col, col.lightened(.08))
			_house(mb, [-2.05, -1.1, -.95, -.82], 1.04, 1.9, .86, .74, col)
			for s: float in [-1.0, 1.0]:
				_bx(mb, Vector3(.895 * s, 1.42, 1.0), Vector3(.02, .03, 2.6), DARK)
			_bx(mb, Vector3(0, 1.5, 2.39), Vector3(1.3, .42, .02), GLASS)
			axle = [-1.55, 1.5]
			track = 0.92
			r = 0.34
			wide = 0.22
			lamp = Vector3(-2.4, 2.42, 0.88)
			_ends(mb, tail, head, .88, lamp.z, lamp.x, lamp.y, .18)
		"truck":
			_hull(mb, [[-3.3, .5, 1.3, .94, 1.0, .96], [-1.65, .46, 1.34, .98, 1.04, 1.0]], lo, col)
			_house(mb, [-3.25, -2.95, -1.75, -1.65], 1.3, 2.2, .98, .88, col)
			_bx(mb, Vector3(0, .62, .9), Vector3(1.5, .2, 4.8), DARK)
			_bx(mb, Vector3(0, 1.98, .95), Vector3(2.2, 2.3, 4.7), Color("#eceef0"))
			for s: float in [-1.0, 1.0]:
				_bx(mb, Vector3(1.105 * s, 1.98, .95), Vector3(.01, .36, 4.7), col)
			axle = [-2.45, 2.0]
			track = 1.03
			r = 0.46
			wide = 0.3
			lamp = Vector3(-3.3, 3.3, 0.92)
			_ends(mb, tail, head, .98, lamp.z, lamp.x, lamp.y, .2)
		"forklift":
			_bx(mb, Vector3(0, .75, .25), Vector3(1.4, .8, 1.9), col)
			_bx(mb, Vector3(0, .9, 1.05), Vector3(1.44, 1.0, .5), col.darkened(.25))
			for s: float in [-1.0, 1.0]:
				for z: float in [-.45, .75]:
					_bx(mb, Vector3(.6 * s, 1.75, z), Vector3(.08, 1.3, .08), DARK)
				_bx(mb, Vector3(.45 * s, 1.45, -.85), Vector3(.12, 2.6, .12), DARK)
				_bx(mb, Vector3(.35 * s, .2, -1.5), Vector3(.14, .08, 1.3), CHROME)
				_bx(tail, Vector3(.55 * s, .95, 1.32), Vector3(.18, .16, .05), Color.WHITE)
				_bx(head, Vector3(.5 * s, 1.15, -.72), Vector3(.18, .16, .06), Color.WHITE)
			_bx(mb, Vector3(0, 2.43, .15), Vector3(1.36, .08, 1.36), DARK)
			# Separate pallet and five crates on the forks so a hit can hide and burst them.
			load_mb = MeshBuilder.new()
			var wood_a := Color("#c9975b")
			var wood_b := Color("#b07f45")
			var wood_c := Color("#d4a86a")
			for rx: float in [-0.46, 0.0, 0.46]:
				_bx(load_mb, Vector3(rx, 0.3, -1.52), Vector3(0.1, 0.08, 1.0), wood_b)
			_bx(load_mb, Vector3(0.0, 0.36, -1.52), Vector3(1.1, 0.04, 1.05), wood_a)
			for cx: float in [-0.36, 0.0, 0.36]:
				_bx(load_mb, Vector3(cx, 0.59, -1.52), Vector3(0.32, 0.42, 0.72), wood_c if cx == 0.0 else wood_a)
			for cx: float in [-0.2, 0.2]:
				_bx(load_mb, Vector3(cx, 0.99, -1.52), Vector3(0.34, 0.38, 0.62), wood_b if cx > 0.0 else wood_c)
			axle = [-.55, .9]
			track = 0.72
			r = 0.3
			lamp = Vector3(-.75, 1.3, 1.0)
		"container_truck":
			_hull(mb, [[-7.4, .5, 1.3, 1.1, 1.18, 1.12], [-5.4, .46, 1.34, 1.14, 1.22, 1.18]], lo, col)
			_house(mb, [-7.35, -7.0, -5.6, -5.45], 1.3, 2.6, 1.14, 1.02, col)
			_bx(mb, Vector3(0, .9, 1.0), Vector3(2.1, .26, 12.8), DARK)
			_bx(mb, Vector3(0, 2.33, 1.2), Vector3(2.44, 2.6, 12.2), col.lerp(Color("#8b4a2f"), 0.6))
			for s: float in [-1.0, 1.0]:
				for z: float in [-4.0, 4.6]:
					_disc(mb, Vector3(s * 1.1, .5, z), .58, s, Color("#0c0d10"))
					_wheel(mb, Vector3(s * 1.18, .5, z), s, .5, .3)
			axle = [-6.4, 6.2]
			track = 1.18
			r = 0.5
			wide = 0.3
			lamp = Vector3(-7.4, 7.35, 0.92)
			_ends(mb, tail, head, 1.12, lamp.z, lamp.x, lamp.y, .2)
		_:   # "bus"
			_hull(mb, [[-4.7, .5, 1.35, 1.08, 1.16, 1.14], [-4.55, .42, 1.4, 1.14, 1.2, 1.18], [4.7, .42, 1.4, 1.14, 1.2, 1.18]], lo, col)
			_house(mb, [-4.62, -4.45, 4.55, 4.66], 1.38, 2.5, 1.17, 1.1, col, [.12, .24, .36, .48, .6, .72, .84])
			_bx(mb, Vector3(0, 2.72, 0), Vector3(2.24, .36, 9.1), col)
			_bx(mb, Vector3(0, 2.7, -4.58), Vector3(1.5, .26, .05), Color("#ffb020"))
			axle = [-3.0, 2.7]
			track = 1.18
			r = 0.48
			wide = 0.3
			lamp = Vector3(-4.72, 4.72, 0.86)
			_ends(mb, tail, head, 1.14, lamp.z, lamp.x, lamp.y, .22)
	# the wheels are part of the body: they are round, so turning them shows nothing, and each mesh costs a draw call
	for s: float in [-1.0, 1.0]:
		for z: float in axle:
			_disc(mb, Vector3(s * (track - 0.05), r, z), r * 1.17, s, Color("#0c0d10"))   # the wheel arch
			_wheel(mb, Vector3(s * track, r, z), s, r, wide)
	var blinkers := []
	for s: float in [-1.0, 1.0]:
		var b := MeshBuilder.new()
		for z: float in [lamp.x - 0.04, lamp.y + 0.04]:
			_bx(b, Vector3(s * (track - 0.04), lamp.z + 0.16, z), Vector3(0.2, 0.1, 0.08), Color.WHITE)
		blinkers.append(b.commit(0.0, true))
	var body := mb.commit(0.12, true)
	var head_mesh := head.commit(0.0, true)
	var box := body.get_aabb()
	var out := {"body": body, "tail": tail.commit(0.0, true), "head": head_mesh,
			"head_lamps": _head_centers(head_mesh, track * 0.72, lamp.z, lamp.x),
			"front": [], "blinkers": blinkers, "wheel_r": r, "length": box.size.z, "width": box.size.x, "roof": box.end.y}
	if load_mb != null:
		out["load"] = load_mb.commit(0.0, true)
	return out


# --- what the police put on the road, and the chopper ------------------------------------------------------------------

static func strip_mesh(width: float) -> ArrayMesh:
	var mb := MeshBuilder.new()
	var n := maxi(int(width / 0.5), 1)
	for k in n:
		var x := (k + 0.5) * width / n - width * 0.5
		mb.box(Vector3(x, 0.03, 0), Vector3(width / n, 0.05, 0.95), Color(1.0, 0.78, 0.24) if k % 2 == 0 else Color(0.09, 0.1, 0.12))
		for z: float in [-0.28, 0.0, 0.28]:
			mb.pyramid(Vector3(x, 0.05, z), 0.11, 0.11, 0.2, Color(0.75, 0.79, 0.84))
	return mb.commit(0.0)


static func barrier_mesh(width: float) -> ArrayMesh:
	var mb := MeshBuilder.new()
	for x: float in [-1.0, 1.0]:
		mb.box(Vector3(x * (width * 0.5 - 0.25), 0.5, 0), Vector3(0.1, 1.0, 0.1), Color(0.3, 0.33, 0.38))
		mb.box(Vector3(x * (width * 0.5 - 0.25), 0.04, 0), Vector3(0.14, 0.08, 0.9), Color(0.3, 0.33, 0.38))
		mb.box(Vector3(x * (width * 0.5 - 0.25), 1.1, 0), Vector3(0.18, 0.18, 0.14), Color(1.0, 0.66, 0.12))
	for y: float in [0.45, 0.85]:
		for k in 6:
			mb.box(Vector3(-width * 0.5 + width / 6.0 * (k + 0.5), y, 0), Vector3(width / 6.0, 0.26, 0.06), Color(0.9, 0.2, 0.16) if k % 2 == 0 else Color(0.95, 0.96, 0.97))
	return mb.commit(0.0)


static func chopper_meshes() -> Array[ArrayMesh]:
	var navy := Color(0.11, 0.19, 0.31)
	var white := Color(0.94, 0.95, 0.96)
	var dark := Color(0.13, 0.16, 0.2)
	var mb := MeshBuilder.new()
	var ring := func(z: float, w: float, h: float, y: float, c: int, n: int) -> Vector3: return Vector3(cos(TAU * c / n) * w, y + sin(TAU * c / n) * h, z)
	var secs := [[-2.5, 0.25, 0.2, -0.25], [-2.1, 0.75, 0.62, -0.12], [-1.3, 1.08, 0.98, 0.0], [0.0, 1.16, 1.12, 0.05], [1.2, 0.9, 0.85, 0.2], [2.1, 0.34, 0.34, 0.42], [6.2, 0.16, 0.16, 0.55]]
	for i in secs.size() - 1:
		for k in 10:
			var a: Array = secs[i]
			var b: Array = secs[i + 1]
			var glass := i < 2 and k < 6
			var stripe := i in [2, 3] and k in [4, 9]
			var col := Color(0.46, 0.68, 0.82) if glass else (white if stripe or i == 5 and k > 5 else navy)
			mb.quad(ring.call(a[0], a[1], a[2], a[3], k, 10), ring.call(a[0], a[1], a[2], a[3], k + 1, 10), ring.call(b[0], b[1], b[2], b[3], k + 1, 10), ring.call(b[0], b[1], b[2], b[3], k, 10), col)
	mb.box(Vector3(0, 1.3, -0.1), Vector3(0.6, 0.45, 1.2), navy)
	mb.box(Vector3(0, 1.65, -0.1), Vector3(0.14, 0.4, 0.14), dark)
	mb.box(Vector3(0, 1.25, 6.1), Vector3(0.12, 1.5, 0.8), white)
	mb.box(Vector3(0, 0.6, 5.7), Vector3(1.8, 0.08, 0.5), navy)
	for x: float in [-1.0, 1.0]:
		mb.box(Vector3(x, -1.6, -0.1), Vector3(0.1, 0.1, 3.4), dark)
		for z: float in [-1.0, 0.8]:
			mb.box(Vector3(x * 0.92, -1.25, z), Vector3(0.08, 0.7, 0.08), dark)
	mb.box(Vector3(0, -1.15, -1.5), Vector3(0.34, 0.3, 0.34), Color(0.95, 0.97, 1.0))
	var rb := MeshBuilder.new()
	rb.box(Vector3.ZERO, Vector3(0.26, 0.05, 9.6), dark)
	rb.box(Vector3.ZERO, Vector3(9.6, 0.05, 0.26), dark)
	var tb := MeshBuilder.new()
	tb.box(Vector3.ZERO, Vector3(0.05, 1.7, 0.16), dark)
	tb.box(Vector3.ZERO, Vector3(0.05, 0.16, 1.7), dark)
	return [mb.commit(0.15), rb.commit(0.0), tb.commit(0.0)]
