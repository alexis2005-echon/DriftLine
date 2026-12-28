extends GutTest
## Big Rework page 2: the hunted suspect picks its way at each junction.


func _route(map: String, seed_value: int) -> SuspectRoute:
	var r := SuspectRoute.new()
	r.setup(MapPack.definition(map), seed_value)
	return r


func test_start_is_about_120_m_away_on_another_road() -> void:
	for map: String in ["city", "suburban"]:
		for i in 20:
			var r := _route(map, i)
			var at := r.start_spots(120.0, 20.0)
			assert_between((at.police.pos as Vector2).distance_to(at.suspect.pos), 99.0, 141.0, "%s %d" % [map, i])


func test_it_drives_on_and_uses_many_roads() -> void:
	for map: String in ["city", "suburban"]:
		var r := _route(map, 3)
		var path := r.begin(0, 1, Vector2.ZERO)
		var s := 0.0
		var passed := 0
		for i in 3000:
			s += 5.0
			if r.advance(s, path.pos_at_s(maxf(s - 100.0, 0.0))):
				path = r.path
				s = (path.nearest_index(path.pos_at_s(0.0), -1)) * path.ds + 20.0
				passed += 1
			assert_eq(r.legs.size(), SuspectRoute.LEGS)
			if passed > 30:
				break
		assert_gt(passed, 30, map)
		assert_gt(r.used.size(), r.road_count() / 3, map)


func test_each_way_differs() -> void:
	var seen := {}
	for i in 6:
		var r := _route("city", i)
		r.begin(0, 1, Vector2.ZERO)
		var way := str(r.legs)
		for n in 6:
			r.advance(INF, Vector2.ZERO)
			way += str(r.legs[r.legs.size() - 1])
		seen[way] = true
	assert_gt(seen.size(), 2)
