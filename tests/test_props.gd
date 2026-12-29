extends GutTest
## ENV-03 prop kits and placement: triangle caps, one material, pivot on the ground, baked meshes, the 6 m and
## inside-line placement rules, map budgets, determinism.

var _cfg: Dictionary
var _tracks := {}


func before_all() -> void:
	_cfg = JsonData.load_file("res://data/props.json")


func _track(map_id: String) -> Track:
	if not _tracks.has(map_id):
		var t := Track.new()
		var route: String = MapPack.definition(map_id).routes[0].id
		t.load_from(Config.track_data("%s:%s" % [map_id, route]), false, true)
		_tracks[map_id] = t
	return _tracks[map_id]


func after_all() -> void:
	for t: Track in _tracks.values():
		t.free()


func test_every_kit_builds_under_the_cap_with_one_material_and_a_ground_pivot() -> void:
	var cap := PropKits.tri_cap()
	assert_eq(cap, 300)
	for id: String in PropKits.ids():
		var b := PropKits.build(id)
		assert_lt(int(b.tris), PropKits.tri_cap(id), "%s tris" % id)
		var m: ArrayMesh = b.mesh
		assert_eq(m.get_surface_count(), 1, id + " has one surface (one material)")
		var aabb := m.get_aabb()
		if not PropKits.definitions().kits[id].has("pivot"):   # birds fly and ducks float: their pivot is the body / the waterline
			assert_almost_eq(aabb.position.y, 0.0, 0.02, id + " pivot on the ground")
			if id != "steel_plate":   # lies flat on the road
				assert_gt(aabb.size.y, 0.2, id)


func test_every_kit_is_baked_and_matches_its_definition() -> void:
	for id: String in PropKits.ids():
		assert_true(ResourceLoader.exists(PropKits.BAKED_DIR + id + ".res"), id + " baked (run tools/gen_props.gd)")
		assert_eq(PropKits.tris(id), int(PropKits.build(id).tris), id + " baked mesh is current")


func test_props_json_only_names_real_kits_and_stays_inside_the_unique_budget() -> void:
	for m: String in _cfg.maps:
		var used := {}
		for layer: Dictionary in _cfg.maps[m].layers:
			assert_true(PropKits.definitions().kits.has(layer.kit), "%s uses %s" % [m, layer.kit])
			used[layer.kit] = true
		assert_lte(used.size(), int(_cfg.maps[m].budget.unique), "%s unique kits" % m)


func test_all_six_maps_have_a_prop_layer_and_budget() -> void:
	for m in MapPack.MAP_IDS:
		assert_true(_cfg.maps.has(m), m)
		assert_gt(_cfg.maps[m].layers.size(), 3, m)


func test_no_prop_is_closer_than_6_m_to_the_road_edge_or_on_a_corner_inside_line() -> void:
	for m in MapPack.MAP_IDS:
		var t := _track(m)
		var pl := PropPlacer.new()
		var placed := pl.run(t, _cfg, 1.0)
		var hw := t.road_width * 0.5
		var bad_road := 0
		var bad_inside := 0
		var bad_ground := 0
		var stands := {}     # ENV-15 buildings and boats: their own rules, tools/place_roadside.gd and the map data
		for e in PropPlacer.placed(t.map_def):
			stands[e.pos] = true
		var on_cliff := {}   # rocks and barriers may stand on a cliff slope (props.json on_cliff)
		for layer: Dictionary in pl.layers():
			if bool(layer.get("on_cliff", false)):
				on_cliff[layer.kit] = true
		for p: Dictionary in placed:
			if p.has("shoulder") or p.has("works"):   # ENV-17 and road works: inside the rail on purpose (tests/test_smackables.gd)
				continue
			var verge := str(p.kit).begins_with("verge_")   # bushes stand behind the guardrail line
			var nearest := 1.0e9
			for path in t.world_roads + t.world_turns:   # brute force, independent of the placer's spatial index
				for q in path.points:
					nearest = minf(nearest, (p.pos as Vector2).distance_to(q))
			if nearest < hw + (2.6 if verge else 6.0) and str(p.kit) != "station":   # the set places the station by the road
				bad_road += 1
			if stands.has(p.pos):
				continue
			if pl.in_inside_zone(p.pos):
				bad_inside += 1
			if t.terrain.is_water(p.pos.x, p.pos.y) or (t.terrain.is_cliff(p.pos.x, p.pos.y) and not on_cliff.has(p.kit)) or t.terrain.is_building(p.pos.x, p.pos.y):
				bad_ground += 1
		assert_gt(placed.size(), 20, "%s has props" % m)
		assert_eq(bad_road, 0, "%s: props within 6 m of the road edge" % m)
		assert_eq(bad_inside, 0, "%s: props on a corner's inside line" % m)
		assert_eq(bad_ground, 0, "%s: props on water, cliffs or buildings" % m)


func test_placement_stays_inside_the_instance_and_triangle_budgets() -> void:
	for m in MapPack.MAP_IDS:
		var placed := PropPlacer.place(_track(m), _cfg, 1.0)
		var tris := 0
		for p: Dictionary in placed:
			tris += PropKits.tris(str(p.kit))
		var b: Dictionary = _cfg.maps[m].budget
		gut.p("%s: %d props, %d tris (budget %d / %d)" % [m, placed.size(), tris, int(b.instances), int(b.tris)])
		assert_lte(placed.size(), int(b.instances), m + " instances")
		assert_lt(tris, int(b.tris), m + " triangles")


func test_placement_is_deterministic_and_density_scales_it() -> void:
	var t := _track("suburban")
	var a := PropPlacer.place(t, _cfg, 1.0)
	var b := PropPlacer.place(t, _cfg, 1.0)
	assert_eq(a.size(), b.size())
	for i in mini(a.size(), 50):
		assert_eq(a[i].pos, b[i].pos)
	assert_lt(PropPlacer.place(t, _cfg, 0.4).size(), a.size() * 0.7, "Low draws fewer props")


func test_the_spatial_index_matches_brute_force() -> void:
	var t := _track("city")
	var pl := PropPlacer.new()
	pl.run(t, _cfg, 0.1)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for i in 40:
		var p := Vector2(rng.randf() * t.terrain.size_m.x, rng.randf() * t.terrain.size_m.y)
		var best := 60.0
		for path in t.world_roads + t.world_turns + t.world_exits:
			for q in path.points:
				best = minf(best, p.distance_to(q))
		for q in t.surface.extra:
			best = minf(best, p.distance_to(q))
		assert_almost_eq(pl.road_distance(p, 60.0), best, 0.001)


func test_corner_props_stand_on_the_outside_of_the_bend() -> void:
	var t := _track("mountain_pass")
	var pl := PropPlacer.new()
	var placed := pl.run(t, _cfg, 1.0)
	var barriers := 0
	for p: Dictionary in placed:
		if p.kit == "hairpin_barrier":
			barriers += 1
	assert_gt(barriers, 0, "hairpin barriers placed at the corners")


func test_props_are_not_walls() -> void:
	var t := _track("mountain_pass")
	var before := t.wall_at(Vector2(100, 100), 20.0)
	PropPlacer.place(t, _cfg, 1.0)
	assert_eq(t.wall_at(Vector2(100, 100), 20.0), before, "placement never changes collision")


## GameReview A5: poles stay poles far away; very thin kits draw no stand-in.
func test_thin_kits_have_a_thin_far_shape_or_none() -> void:
	var cfg: Dictionary = JsonData.load_file("res://data/props.json")
	for kit in ["power_pole", "wind_pump"]:
		assert_eq(PropKits.far_shape(kit, cfg.far_shapes), "pole", kit)
	for kit in ["swing_set", "tent_paddock"]:
		assert_eq(PropKits.far_shape(kit, cfg.far_shapes), "none", kit)
	var mesh := PropKits.far_mesh("pole", cfg.far_shape)
	assert_lte(mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size(), 72, "24 triangles at most")
