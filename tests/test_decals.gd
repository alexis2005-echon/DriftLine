extends GutTest
## Decals: zones on every car, the clipped mesh, limits, the save and its migration.


func _roster() -> Array:
	return CarDb.load_file("res://data/cars.json").roster


func test_zones_and_limits() -> void:
	assert_eq(CarDecals.zone_ids(), ["door", "quarter", "hood", "windshield", "rear_window", "rear_bumper"])
	var limits := []
	for z: String in CarDecals.zone_ids():
		limits.append(CarDecals.limit(z))
	assert_eq(limits, [3, 2, 3, 1, 2, 2])


func test_zones_are_measured_from_each_car() -> void:
	var missing := {}
	var bad: Array[String] = []
	for c: CarStats in _roster():
		var zones := CarDecals.zones(c.id)
		var fit := CarGlb.fit_for(c.id)
		for z: String in CarDecals.zone_ids():
			if not zones.has(z):
				missing[z] = missing.get(z, []) + [c.id]
		for z: String in zones:
			for side: String in zones[z].frames:
				var f: Dictionary = zones[z].frames[side]
				if (f.right as Vector3).cross(f.up).dot(f.out) < 0.9:
					bad.append("%d %s %s is mirrored" % [c.id, z, side])
		if zones.has("door"):
			var door: Dictionary = zones.door.frames.right
			if door.centre.z <= float(fit.axle_front) or door.centre.z >= float(fit.axle_rear):
				bad.append("%d door not between the axles" % c.id)
	for z: String in missing:
		print("no %s: %s" % [z, missing[z]])
	assert_eq(bad, [] as Array[String])
	for z: String in ["door", "quarter", "hood", "rear_bumper"]:
		assert_false(missing.has(z), "every car has a %s" % z)


func _one(zone: String, id: String = "nowl") -> Dictionary:
	return {"zone": zone, "id": id, "size": 1.0, "along": 0.0, "up": 0.0, "turn": 0.0, "colour": "own", "side": "both"}


func _full() -> Array:
	var set_ := []
	var ids: Array = CarDecals.data().decals.map(func(d: Dictionary) -> String: return str(d.id))
	for z: String in CarDecals.zone_ids():
		for i in CarDecals.limit(z):
			var d := _one(z, ids[(set_.size() * 5) % ids.size()])
			d.along = -1.0 + i * 1.0
			set_.append(d)
	return set_


func test_every_zone_of_every_car_and_kit_takes_a_decal() -> void:
	var kits: Array = JsonData.load_file("res://data/kits.json").kits
	var full := _full()
	var bad: Array[String] = []
	var most := 0
	for c: CarStats in _roster():
		var worn: Array = [{}]
		worn.append_array(kits.filter(func(k: Dictionary) -> bool: return int(k.car) == c.id))
		for kit: Dictionary in worn:
			var name := "%d %s %s" % [c.id, c.display_name, kit.get("level", "stock")]
			for z: String in CarDecals.zones(c.id):
				if CarDecals.mesh_for(c.id, [_one(z)], kit) == null:
					bad.append(name + " " + z + " empty")
			var mesh := CarDecals.mesh_for(c.id, full, kit)
			var tris := mesh.surface_get_array_len(0) / 3
			most = maxi(most, tris)
			if tris >= 3000:
				bad.append("%s %d triangles" % [name, tris])
	print("most triangles for a full car: %d" % most)
	for line in bad:
		print(line)
	assert_eq(bad, [] as Array[String])


func test_text_is_not_mirrored_and_sides_can_be_picked() -> void:
	var both := CarDecals.mesh_for(1, [_one("door")])
	var left := _one("door")
	left.side = "left"
	var one := CarDecals.mesh_for(1, [left])
	for v: Vector3 in one.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		assert_lt(v.x, 0.0)
	assert_gt(both.surface_get_array_len(0), one.surface_get_array_len(0))
	# u grows to the viewer's right on both sides: forwards on the right flank, backwards on the left
	var arr := both.surface_get_arrays(0)
	var sum := {-1.0: 0.0, 1.0: 0.0}
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var uvs: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
	for i in range(0, verts.size(), 3):
		for k: int in [1, 2]:
			var dz := verts[i + k].z - verts[i].z
			var du := uvs[i + k].x - uvs[i].x
			sum[signf(verts[i].x)] += dz * du
	assert_gt(sum[-1.0], 0.0, "left flank")
	assert_lt(sum[1.0], 0.0, "right flank")


func test_the_car_model_wears_its_set_in_one_mesh() -> void:
	var node: Node3D = autofree(CarModels.instance_for(1, Config.car_models, null, {}, Color.TRANSPARENT, _full()))
	var body: Node3D = node.get_meta("body")
	var mi := body.get_node("Decals") as MeshInstance3D
	assert_eq(mi.mesh.get_surface_count(), 1)
	CarDecals.fit(node, 1, [])
	assert_null(body.get_node_or_null("Decals"))


func test_a_set_keeps_the_limits_and_drops_what_it_does_not_know() -> void:
	var raw := [_one("hood"), _one("hood"), _one("hood"), _one("hood"), {"zone": "hood", "id": "nope"}, {"zone": "roof", "id": "nowl"}, 7]
	assert_eq(DecalSet.clean(raw).size(), 3)
	var doors := [_one("door"), _one("door"), _one("door")]
	var left := _one("door")
	left.side = "left"
	assert_eq(DecalSet.clean(doors + [left]).size(), 3, "three per side, both counts twice")
	var wild: Dictionary = DecalSet.clean([{"zone": "door", "id": "nowl", "size": 9, "along": -5, "turn": 90, "colour": "puce", "side": "up"}])[0]
	assert_eq([wild.size, wild.along, wild.up, wild.turn, wild.colour, wild.side], [1.7, -1.0, 0.0, 45.0, "own", "both"])


func test_the_sets_survive_the_save() -> void:
	var p := Profile.new_game(1)
	DecalSet.put(p, 1, [_one("door")])
	p.decal_sets = [{}, {"name": "Set 2", "set": [_one("hood")]}]
	p.owned_decals.assign(["nowl"])
	var back := Profile.from_dict(JSON.parse_string(JSON.stringify(p.to_dict())))
	assert_eq(DecalSet.on(back, 1), DecalSet.on(p, 1))
	assert_eq(back.decal_sets[0], {})
	assert_eq(back.decal_sets[1].set, [_one("hood")])
	assert_eq(back.owned_decals, ["nowl"] as Array[String])


func test_an_old_save_gets_its_badge_text_as_a_crew_tag() -> void:
	var data := {"paint": {"1": {"color": "red", "stripe": 2, "badge": 2}, "67": {"badge": 6}, "3": {"badge": 0, "color": "livery:king_F"}}}
	var d := SaveSystem.migrate(data.duplicate(true), 11)
	assert_eq(d.paint["1"], {"color": "red", "stripe": 2})
	assert_eq(d.paint["3"], {"color": "stock", "livery": "king_F"})
	assert_eq(d.decals.keys(), ["1", "67"])
	assert_eq([d.decals["1"][0].zone, d.decals["1"][0].id], ["rear_window", "nowl"])
	assert_eq([d.decals["67"][0].zone, d.decals["67"][0].id], ["rear_bumper", "lbreak"])
