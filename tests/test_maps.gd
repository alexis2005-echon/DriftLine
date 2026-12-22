extends GutTest
## MAP-01/02/04: route lengths, checkpoint coverage, access rules, terrain import + flattening. Logic only.


func test_every_route_length_matches_the_map_json_within_1_percent() -> void:
	var routes := MapPack.all_routes()
	assert_gte(routes.size(), 10, "the pack has its routes")
	for r in routes:
		var spec: String = "%s:%s" % [r.map, r.route]
		var track := Track.new()
		track.load_from(TrackGen.track_data(spec), false, false)
		var want := float(r.rdef.length_m)
		assert_almost_eq(track.main.length, want, want * 0.01, "%s length %.0f vs JSON %.0f" % [spec, track.main.length, want])
		assert_eq(track.closed, bool(r.rdef.closed))
		track.free()


func test_checkpoints_cover_every_route_without_gaps() -> void:
	for r in MapPack.all_routes():
		var spec: String = "%s:%s" % [r.map, r.route]
		var data := TrackGen.track_data(spec)
		var track := Track.new()
		track.load_from(data, false, false)
		var fr := PackedFloat32Array(data.checkpoints)
		assert_gte(fr.size(), 4, "%s has at least 4 checkpoints" % spec)
		for i in fr.size():
			if i > 0:
				assert_gt(fr[i], fr[i - 1], "%s checkpoints in order" % spec)
			assert_gt(fr[i] * track.main.length, TrackGen.CHECK_MARGIN, "%s: none at the start" % spec)
			assert_lt(fr[i] * track.main.length, track.main.length - TrackGen.CHECK_MARGIN, "%s: none at the finish" % spec)
		assert_lte(TrackGen.max_checkpoint_gap(track.main, fr), TrackGen.CHECK_MAX_GAP, "%s: no gap above %d m" % [spec, int(TrackGen.CHECK_MAX_GAP)])
		track.free()
	# brake markers exist on a twisty route
	var t2 := Track.new()
	t2.load_from(TrackGen.track_data("closed_circuit:closed_circuit_lap"), false, false)
	assert_gt(t2.brake_markers.size(), 0, "AI brake markers are generated from curvature")
	t2.free()


func test_access_rules_apply_to_the_map_environments() -> void:
	var acc := JsonData.load_file("res://data/access.json")
	var roster: Array[CarStats] = CarDb.load_file("res://data/cars.json").roster
	var by_name := {}
	for c in roster:
		by_name[c.display_name] = c
	var dirt := MapPack.definition("dirt_rally")
	assert_eq(dirt.environment, "dirt")
	assert_eq(dirt.surface, "dirt")
	for tier_ok in ["Tsubame", "Pfennig", "Shiden", "Kanzler"]:
		assert_true(Access.can_enter(by_name[tier_ok], dirt.environment, acc).ok, "%s may race Dirt Rally" % tier_ok)
	assert_false(Access.can_enter(by_name["Blackjack"], dirt.environment, acc).ok, "Powerhouse: never on dirt")
	assert_false(Access.can_enter(by_name["Ryujin"], dirt.environment, acc).ok, "Tier B Import: hidden")
	assert_false(Access.can_enter(by_name["Nordlys"], dirt.environment, acc).ok, "Tier S Touring: hidden")
	for id in ["city", "suburban", "closed_circuit", "coastal", "mountain_pass"]:
		var env := str(MapPack.definition(id).environment)
		assert_true(Access.can_enter(by_name["Blackjack"], env, acc).ok, "%s is open to every category" % id)
		assert_true(Access.can_enter(by_name["Nordlys"], env, acc).ok, "%s is open to every tier" % id)


func test_terrain_import_flattens_roads_and_marks_cliffs_and_water() -> void:
	var def := MapPack.definition("mountain_pass")
	var t := TerrainMap.from_map(def)
	assert_eq(t.heights.size(), 296 * 599)
	assert_almost_eq(t.cell_m, 3.0 * MapPack.mpp(def), 0.001)
	var lo := float(def.height_range_m[0]) * float(def.vertical_exaggeration)
	var hi := float(def.height_range_m[1]) * float(def.vertical_exaggeration)
	for h in t.heights:
		assert_true(h >= lo - 0.01 and h <= hi + 0.01)
	var cliffs_before := 0
	for v in t.cliff:
		cliffs_before += v
	assert_gt(cliffs_before, 500, "dense contours give cliff walls (slope above 35 degrees)")
	var track := Track.new()
	track.load_from(TrackGen.track_data("mountain_pass:summit_run"), false, false)
	t.flatten_under(track.roads, track.road_width)
	var worst := 0.0
	for i in range(1, track.main.count):
		worst = maxf(worst, absf(t.height_v(track.main.points[i]) - t.height_v(track.main.points[i - 1])) / track.main.ds)
	assert_lt(worst, 0.30, "the road is draped on smoothed terrain: gradient under 30%% (worst %.2f)" % worst)
	var cliffs_on_road := 0
	for i in track.main.count:
		var p := track.main.points[i]
		if t.is_cliff(p.x, p.y):
			cliffs_on_road += 1
	assert_eq(cliffs_on_road, 0, "no cliff cell on the road itself")
	track.free()
	var coast := TerrainMap.from_map(MapPack.definition("coastal"))
	var water := 0
	for v in coast.water:
		water += v
	assert_gt(water, 5000, "Coastal has a sea")
	assert_true(coast.is_water(20.0, 900.0), "the sea is on the left")
	assert_false(coast.is_water(coast.size_m.x - 20.0, 900.0))


func test_buildings_never_overlap_a_road_on_city_and_suburban() -> void:
	for id in ["city", "suburban"]:
		var def := MapPack.definition(id)
		var m := MapPack.mpp(def)
		var half := float(def.road_width_m) * 0.5
		var segs: Array = []
		for road: Array in def.roads_px:
			for i in range(road.size() - 1):
				segs.append([Vector2(road[i][0], road[i][1]) * m, Vector2(road[i + 1][0], road[i + 1][1]) * m])
		assert_gt(def.buildings_px.size(), 100, "%s has buildings" % id)
		var worst := INF
		for b: Array in def.buildings_px:
			var rect := Rect2(float(b[0]) * m, float(b[1]) * m, float(b[2]) * m, float(b[3]) * m)
			var c := rect.get_center()
			for s: Array in segs:
				if c.distance_squared_to(s[0]) > 90000.0:
					continue   # cheap reject: more than 300 m from this segment's end
				var q := Geometry2D.get_closest_point_to_segment(c, s[0], s[1])
				# closest point of the footprint to the road: clamp the road point into the rectangle
				var inside := Vector2(clampf(q.x, rect.position.x, rect.end.x), clampf(q.y, rect.position.y, rect.end.y))
				worst = minf(worst, inside.distance_to(q))
		assert_gt(worst, half, "%s: every building clears the road edge (closest %.1f m, half width %.1f m)" % [id, worst, half])
