extends GutTest
## Maker badges as 3D meshes (CarBadge) and where they sit on the cars.


func test_one_small_mesh_per_maker() -> void:
	var width := float(CarBadge.size().width)
	for id: String in Makers.ids():
		var mesh := CarBadge.mesh_for(id)
		assert_same(mesh, CarBadge.mesh_for(id), id)
		var box := mesh.get_aabb()
		assert_between(maxf(box.size.x, box.size.y), width * 0.7, width * 1.1, id)
		assert_between(box.size.z, 0.005, 0.03, id)
		assert_lt(mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX].size() / 3, 150, id)


func test_faces_point_out() -> void:   # front faces are clockwise: the cross product points away from the viewer
	for id: String in Makers.ids():
		var arr := CarBadge.mesh_for(id).surface_get_arrays(0)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		var wrong := 0
		for i in range(0, idx.size(), 3):
			var face := (v[idx[i + 2]] - v[idx[i]]).cross(v[idx[i + 1]] - v[idx[i]])
			if face.z < -1e-7:
				wrong += 1
		assert_eq(wrong, 0, id)


func test_both_badges_are_one_mesh() -> void:
	var node := CarBadge.node_for("hagane", [Transform3D.IDENTITY, Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, -2))])
	assert_eq(node.mesh.get_surface_count(), 1)
	assert_eq(node.mesh.get_faces().size(), CarBadge.mesh_for("hagane").get_faces().size() * 2)
	assert_same(node.material_override, CarBadge.material())
	node.free()


## The car's triangles, in car space, as the badges see them.
func _car(car_id: int, kit: Dictionary) -> Dictionary:
	var soup := (CarGlb._data(car_id, CarGlb.path_for(car_id)).mesh as ArrayMesh).get_faces()
	if not kit.is_empty():
		soup.append_array(KitMesh.mesh_for(kit).get_faces())
	var marks := CarGlb.marks_for(car_id)
	return {"soup": soup, "grille": marks.grille, "trim": marks.trim}


func test_badges_sit_on_the_surface_of_every_car_and_kit() -> void:
	var kits: Array = JsonData.load_file("res://data/kits.json").kits
	var rule: Dictionary = CarBadge.rules().place
	var bad: Array[String] = []
	var cases := 0
	for c: CarStats in CarDb.load_file("res://data/cars.json").roster:
		var worn: Array = [{}]
		worn.append_array(kits.filter(func(k: Dictionary) -> bool: return int(k.car) == c.id))
		for kit: Dictionary in worn:
			var car := _car(c.id, kit)
			var name := "%d %s %s" % [c.id, c.display_name, kit.get("level", "stock")]
			var at := CarBadge.places(name, c.id, c.maker, car)
			var tail := -INF
			for v: Vector3 in car.soup:
				tail = maxf(tail, v.z)
			for spot: String in at:
				cases += 1
				var xf: Transform3D = at[spot]
				var n := xf.basis.z.normalized()
				if absf(xf.origin.x) > 0.001:
					bad.append(name + " " + spot + " off centre")
				var gap := INF   # from the badge's back inwards to the metal
				for i in range(0, car.soup.size(), 3):
					var hit: Variant = Geometry3D.ray_intersects_triangle(xf.origin + n * 0.05 + Vector3(0.001, 0, 0), -n, car.soup[i], car.soup[i + 1], car.soup[i + 2])
					if hit != null:
						gap = minf(gap, (hit as Vector3).distance_to(xf.origin + Vector3(0.001, 0, 0)) * signf(((xf.origin - (hit as Vector3))).dot(n) + 0.00001))
				if gap > 0.022 or gap < -0.02:
					bad.append("%s %s gap %.3f" % [name, spot, gap])
			var low: Transform3D = at.trunk
			var half := CarBadge.mesh_for(c.maker).get_aabb().size.y * 0.5 * low.basis.get_scale().y
			if low.origin.y - half * absf(low.basis.y.normalized().y) < CarBadge.plate_top(car.trim, tail, rule) - 0.005:
				bad.append(name + " trunk on the plate")
			if (at.grille as Transform3D).basis.z.z > -0.2 or (at.grille as Transform3D).origin.y < 0.3:
				bad.append(name + " grille %v" % (at.grille as Transform3D).origin)
	for line in bad:
		print(line)
	assert_eq(bad, [] as Array[String], "%d cases" % cases)


func test_every_car_wears_two_visible_badges() -> void:
	var kits: Array = JsonData.load_file("res://data/kits.json").kits
	var bad: Array[String] = []
	var cars: Array = CarDb.load_file("res://data/cars.json").roster.duplicate()
	for v: Dictionary in JsonData.load_file("res://data/special_vehicles.json").vehicles:
		cars.append(Config.car(int(v.id)))
	for c: CarStats in cars:
		var worn: Array = [{}]
		worn.append_array(kits.filter(func(k: Dictionary) -> bool: return int(k.car) == c.id))
		for kit: Dictionary in worn:
			var name := "%d %s %s" % [c.id, c.display_name, kit.get("level", "stock")]
			var node := CarModels.instance_for(c.id, Config.car_models, null, kit)
			var body: Node3D = node.get_meta("body", node.get_child(0))
			var badges := body.get_node_or_null("Badges") as MeshInstance3D
			if badges == null or badges.mesh.get_faces().size() != CarBadge.mesh_for(c.maker).get_faces().size() * 2:
				bad.append(name + " has no two badges")
				node.free()
				continue
			# something must not stand between a badge and whoever looks at it
			var soup := CarBadge.faces(node)
			var key := "%d/%s" % [c.id, kit.get("id", "")]
			var at: Dictionary = CarBadge._places[key]
			for spot: String in at:
				var xf: Transform3D = at[spot]
				var n := xf.basis.z.normalized()
				var view := Vector3.UP if n.y > 0.7 else Vector3(0, 0, signf(n.z))
				var from := xf.origin + n * 0.022 + Vector3(0.001, 0, 0)
				for i in range(0, soup.size(), 3):
					if Geometry3D.ray_intersects_triangle(from, view, soup[i], soup[i + 1], soup[i + 2]) != null:
						bad.append("%s %s covered" % [name, spot])
						break
			node.free()
	for line in bad:
		print(line)
	assert_eq(bad, [] as Array[String])


const CHROME_IDS := [3, 4, 5, 6, 11, 12, 13, 19, 20, 22, 23, 24, 25, 26, 28, 36, 37, 39, 47, 48, 49, 52, 56, 57, 58, 59, 60, 61, 62, 64, 65, 68, 69]


func test_exactly_the_listed_cars_have_a_chrome_name() -> void:
	var got: Array = []
	var cars: Array = CarDb.load_file("res://data/cars.json").roster.duplicate()
	for v: Dictionary in JsonData.load_file("res://data/special_vehicles.json").vehicles:
		cars.append(Config.car(int(v.id)))
	for c: CarStats in cars:
		var node: Node3D = CarModels.instance_for(c.id, Config.car_models)
		if (node.get_meta("body", node.get_child(0)) as Node).get_node_or_null("TrunkName") != null:
			got.append(c.id)
		node.free()
	assert_eq(got, CHROME_IDS)


func test_chrome_names_lie_on_the_trunk_clear_of_badge_plate_and_lamps() -> void:
	var kits: Array = JsonData.load_file("res://data/kits.json").kits
	var bad: Array[String] = []
	for c: CarStats in CarDb.load_file("res://data/cars.json").roster:
		if not c.trunk_name:
			continue
		var worn: Array = [{}]
		worn.append_array(kits.filter(func(k: Dictionary) -> bool: return int(k.car) == c.id))
		for kit: Dictionary in worn:
			var name := "%d %s %s" % [c.id, c.display_name, kit.get("level", "stock")]
			var node := CarModels.instance_for(c.id, Config.car_models, null, kit)
			var key := "%d/%s" % [c.id, kit.get("id", "")]
			var made: Dictionary = TrunkName._cache[key]
			var soup := CarBadge.faces(node)
			var out := Vector3.UP if made.lid else Vector3.BACK
			var up := Vector3.FORWARD if made.lid else Vector3.UP
			var mesh: ArrayMesh = made.mesh
			var tris := mesh.surface_get_array_index_len(0) / 3
			var size: Vector2 = made.size
			if not made.fits:
				bad.append(name + " has no room")
			if tris > 1000:
				bad.append("%s %d triangles" % [name, tris])
			if size.x > 0.451 or size.y > 0.08:
				bad.append("%s size %v" % [name, size])
			var badge: Transform3D = CarBadge._places[key].trunk
			var half := CarBadge.mesh_for(c.maker).get_aabb().size * 0.5 * badge.basis.get_scale().x
			if absf(made.u) - size.x * 0.5 < half.x and absf(made.v - badge.origin.dot(up)) < half.y + size.y * 0.5 - 0.002:
				bad.append(name + " overlaps the badge")
			if not made.lid and made.v - size.y * 0.5 < CarBadge.plate_top(CarGlb.marks_for(c.id).trim, _tail(soup), CarBadge.rules().place):
				bad.append(name + " on the plate")
			var lamps: PackedVector3Array = CarGlb.marks_for(c.id).lamps
			var verts: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
			var worst := 0.0
			var on_lamp := false
			for i in range(0, verts.size(), maxi(verts.size() / 24, 1)):
				var v := verts[i]
				var surface := CarBadge.outer(soup, v, out)
				worst = maxf(worst, absf(v.dot(out) - surface))
				on_lamp = on_lamp or CarBadge.outer(lamps, v, out) > surface - 0.005
			if worst > 0.022:
				bad.append("%s off the surface %.3f" % [name, worst])
			if on_lamp:
				bad.append(name + " on a tail lamp")
			node.free()
	for line in bad:
		print(line)
	assert_eq(bad, [] as Array[String])


func _tail(soup: PackedVector3Array) -> float:
	var tail := -INF
	for v in soup:
		tail = maxf(tail, v.z)
	return tail


## 24 Condor and 61 Carbonio: the trunk badge is on the lid, not on the wing blade above it.
func test_a_winged_car_keeps_its_badge_on_the_lid() -> void:
	for id: int in [24, 61]:
		var car: Node3D = autofree(CarModels.instance_for(id, Config.car_models))
		var at: Dictionary = CarBadge.places("%d/" % id, id, Makers.of_car(id), {})
		assert_lt((at.trunk as Transform3D).origin.y, float(CarBadge.rules().cars[str(id)].below), "car %d" % id)
