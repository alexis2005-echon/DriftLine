extends GutTest
## MAP-07: the three City crossings are real bridges: river under the deck, road on the deck, walls at the railings.


func _track(spec: String, meshes: bool = false) -> Track:
	var t := Track.new()
	add_child_autofree(t)
	t.load_from(Config.track_data(spec), meshes, true)
	return t


## Samples of the map's drawn roads that lie on a deck (MAP-05 draws every road, whichever event is loaded).
func _on_deck(t: Track, span: BridgeSpan) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for path: PathSamples in t.world_roads:
		for i in path.count:
			var p := path.points[i]
			var s := span.s_of(p)
			if s > 0.0 and s < span.length and span.in_deck(p) and absf(path.tangents[i].dot(span.u)) > 0.8:
				out.append(p)
	return out


func test_the_data_lists_the_three_city_crossings() -> void:
	var ids: Array = []
	for b in BridgeSpan.load_map("city"):
		ids.append(b.id)
	assert_eq(ids, ["creek", "north", "south"])
	assert_eq(BridgeSpan.load_map("coastal").size(), 0)


func test_water_runs_under_every_deck_and_the_deck_is_well_above_it() -> void:
	var t := _track("city:pursuit")
	for b: BridgeSpan in t.bridges:
		var mid := b.centre_point(b.length * 0.5)
		for off: float in [-12.0, 0.0, 12.0]:
			var q := mid + b.n * off
			assert_true(t.terrain.is_water(q.x, q.y), "%s water at %.0f m beside the centre" % [b.id, off])
			assert_lt(t.terrain.height_at(q.x, q.y), t.terrain.water_level - 2.0, "%s river bed" % b.id)
		assert_gt(t.height_at(mid), t.terrain.water_level + 2.0, "%s deck is above the water" % b.id)
		assert_almost_eq(t.height_at(mid) - t.terrain.height_at(mid.x, mid.y), 6.0, 2.0, "%s bed about 6 m under the deck" % b.id)


func test_deck_height_meets_the_ground_at_both_ends_and_rises_in_the_middle() -> void:
	var t := _track("city:pursuit")
	for b: BridgeSpan in t.bridges:
		for end: float in [-b.margin, b.length + b.margin]:
			var inner := b.centre_point(end + (0.4 if end < 0.0 else -0.4))
			var outer := b.centre_point(end - (0.4 if end < 0.0 else -0.4))
			assert_almost_eq(t.height_at(inner), t.height_at(outer), 0.3, "%s end at s = %.0f" % [b.id, end])
		var flat := (b.deck_y(-b.margin) + b.deck_y(b.length + b.margin)) * 0.5
		assert_almost_eq(b.deck_y(b.length * 0.5) - flat, b.hump, 0.1, b.id + " gentle rise")


func test_the_road_on_a_deck_has_no_wall_and_the_railings_push_inward() -> void:
	for spec: String in ["city:bridge_run", "city:pursuit"]:
		var t := _track(spec)
		var hw := t.road_width * 0.5
		var seen := 0
		for b: BridgeSpan in t.bridges:
			var road := _on_deck(t, b)
			if not b.has_road:
				continue
			seen += 1
			assert_gt(road.size(), 3, "%s %s road on the deck" % [spec, b.id])
			for p in road:
				assert_false(t.wall_at(p, 0.0), "%s %s wall on the road" % [spec, b.id])
				assert_true(t.on_deck(p))
			for p in road:
				for side: float in [-1.0, 1.0]:
					var q := p + b.n * side * (hw + 1.8)
					assert_true(t.wall_at(q, hw + 1.8), "%s %s railing at %s" % [spec, b.id, str(q)])
					assert_gt(t.wall_normal(q, p, hw + 1.8).dot((p - q).normalized()), 0.99, "%s %s normal points to the road" % [spec, b.id])
		assert_gte(seen, 2, spec + " crosses bridges")


func test_each_bridge_mesh_is_small_and_nothing_hangs_over_the_road() -> void:
	var t := _track("city:pursuit")
	var hw := t.road_width * 0.5
	for b: BridgeSpan in t.bridges:
		var mesh := BridgeBuilder.mesh_for(t, b)
		var verts: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		assert_lt(verts.size() / 3, 2500, b.id + " triangles")
		for v in verts:
			var p := Vector2(v.x, v.z)
			var s := b.s_of(p)
			if absf(b.offset_of(p) - b.centre_at(s)) < hw - 0.05:
				assert_lt(v.y, b.deck_y(s) + 0.05, "%s vertex above the road at s %.0f" % [b.id, s])


func test_bridge_run_has_a_mesh_per_bridge_and_no_river_arch() -> void:
	var t := _track("city:bridge_run", true)
	for id: String in ["creek", "north", "south"]:
		assert_not_null(t.get_node_or_null("Bridge_" + id), id)
	assert_null(t.get_node_or_null("Landmark_river_arch"))
