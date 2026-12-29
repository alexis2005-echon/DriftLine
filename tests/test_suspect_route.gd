extends GutTest
## Big Rework page 2: the hunted suspect picks its way at each junction.


func _route(map: String, seed_value: int) -> SuspectRoute:
	var r := SuspectRoute.new()
	r.setup(MapPack.definition(map), seed_value)
	return r


## Both start on one road, the police behind, so that the suspect drives past them (the pursuit start film).
func test_the_police_start_behind_the_suspect_on_its_road() -> void:
	for map: String in ["city", "suburban"]:
		for i in 20:
			var r := _route(map, i)
			var at := r.start_spots(120.0, 20.0)
			var line := r.piece([int(at.suspect.road), int(at.suspect.dir)])
			var police: Vector2 = at.police.pos
			var off := INF
			for k in range(1, line.size()):
				off = minf(off, police.distance_to(Geometry2D.get_closest_point_to_segment(police, line[k - 1], line[k])))
			assert_lt(off, 1.0, "%s %d: on the suspect's road" % [map, i])
			var ahead := Vector2(sin(at.police.heading), -cos(at.police.heading)).dot((at.suspect.pos as Vector2) - police)
			assert_between(police.distance_to(at.suspect.pos), 40.0, 141.0, "%s %d" % [map, i])
			assert_gt(ahead, -20.0, "%s %d: facing the suspect" % [map, i])


## The start film drives the police car up to its place, so there has to be road behind it.
func test_the_police_have_road_behind_them_for_the_start_film() -> void:
	var p: Dictionary = PoliceRules.config().pursuit
	var need := ChaseScenes.police_run(ChaseScenes.start_length(), false, float(p.roll_police_mps))
	for map: String in ["city", "suburban"]:
		for i in 40:
			var r := _route(map, i)
			var at := r.start_spots(float(p.start_m), float(p.start_spread_m))
			var line := r.piece([int(at.suspect.road), int(at.suspect.dir)])
			var police: Vector2 = at.police.pos
			var gone := 0.0
			var behind := 0.0
			var off := INF
			for k in range(1, line.size()):
				var q := Geometry2D.get_closest_point_to_segment(police, line[k - 1], line[k])
				if police.distance_to(q) < off:
					off = police.distance_to(q)
					behind = gone + line[k - 1].distance_to(q)
				gone += line[k - 1].distance_to(line[k])
			assert_gt(behind, need, "%s %d: road behind the police" % [map, i])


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
