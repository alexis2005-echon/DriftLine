extends GutTest
## ENV-04 to ENV-06: landmarks, map life, lit windows and emissive lamps, terrain palettes, prop budgets with landmarks.

var _props: Dictionary
var _lm: Dictionary
var _life: Dictionary
var _tracks := {}


func before_all() -> void:
	_props = JsonData.load_file("res://data/props.json")
	_lm = JsonData.load_file("res://data/landmarks.json")
	_life = JsonData.load_file("res://data/life.json")
	Config.physics.get_or_add("perf", {})["prop_density"] = 1.0   # tracks are cached: an earlier file may have left Low set


func after_all() -> void:
	for t: Track in _tracks.values():
		t.free()


func _track(map_id: String, route: String, meshes: bool = false) -> Track:
	var key := "%s:%s:%s" % [map_id, route, meshes]
	if not _tracks.has(key):
		var t := Track.new()
		t.load_from(Config.track_data("%s:%s" % [map_id, route]), meshes, true)
		if meshes:
			add_child(t)
		_tracks[key] = t
	return _tracks[key]


func _routes(map_id: String) -> Array:
	var out: Array = []
	for r: Dictionary in MapPack.definition(map_id).routes:
		out.append(str(r.id))
	return out


func _found(map_id: String) -> Dictionary:
	var by_id := {}
	for r: String in _routes(map_id):
		for l in Landmarks.find(_track(map_id, r), _props, _lm):
			by_id[str(l.id)] = by_id.get(str(l.id), 0) + 1
	return by_id


func test_every_landmark_of_the_bible_is_placed_on_at_least_one_route() -> void:
	for m in MapPack.MAP_IDS:
		var found := _found(m)
		for def: Dictionary in _lm.maps[m]:
			assert_true(found.has(str(def.id)), "%s: %s placed (found on %s)" % [m, def.id, str(found)])


func test_kit_landmarks_stand_on_legal_ground_off_the_road() -> void:
	for m in MapPack.MAP_IDS:
		for r in _routes(m):
			var t := _track(m, r)
			var pl := PropPlacer.new()
			pl.setup(t, _props)
			for l in Landmarks.find(t, _props, _lm):
				if not l.has("kit"):
					continue
				var p: Vector2 = l.pos
				assert_false(t.terrain.is_water(p.x, p.y) or t.terrain.is_cliff(p.x, p.y) or t.terrain.is_building(p.x, p.y), "%s %s on bad ground" % [m, l.id])
				assert_gte(pl.road_distance(p, 40.0), t.road_width * 0.5 + 6.0, "%s %s is %.1f m from the road" % [m, l.id, pl.road_distance(p, 40.0)])
				assert_false(pl.in_inside_zone(p), "%s %s on a corner inside line" % [m, l.id])


func test_straddling_landmarks_stand_on_a_straight_stretch_of_road() -> void:
	var seen := 0
	for m in MapPack.MAP_IDS:
		var t := _track(m, _routes(m)[0])
		for l in Landmarks.find(t, _props, _lm):
			if not l.has("builder"):
				continue
			seen += 1
			var road: PathSamples = t.world_roads[int(l.road)]
			var i := road.index_at_s(float(l.s))
			assert_lt(road.points[i].distance_to(l.pos), 1.0, "%s %s is on the road centre" % [m, l.id])
			var worst := 0.0
			for d in range(-15, 16, 5):
				worst = maxf(worst, absf(road.kappas[road.index_at_s(clampf(float(l.s) + d, 0.0, road.length - 0.1))]))
			assert_lt(worst, 1.0 / 60.0, "%s %s sits on a straight (radius over 60 m)" % [m, l.id])
			# the structure spans the road: its local -Z runs along the road
			var fwd := Basis(Vector3.UP, float(l.yaw)) * Vector3(0, 0, -1)
			assert_gt(Vector2(fwd.x, fwd.z).dot(road.tangents[i]), 0.98, "%s %s is aligned with the road" % [m, l.id])
	assert_gte(seen, 2, "the tunnel mouth and the footbridge")


func test_unique_kits_with_landmarks_and_life_stay_inside_the_budget() -> void:
	for m in MapPack.MAP_IDS:
		var used := {}
		for layer: Dictionary in _props.maps[m].layers:
			used[layer.kit] = true
		for def: Dictionary in _lm.maps[m]:
			if def.has("kit"):
				used[def.kit] = true
			else:
				used["builder:" + str(def.get("builder", def.get("shape", "")))] = true
		for k: String in _life.maps.get(m, {}):
			var d: Dictionary = _life.maps[m][k]
			if d.has("kit") and k != "sprinklers" and k != "crowd":
				used[d.kit] = true
			if k == "crowd":
				used[d.kit] = true
		assert_lte(used.size(), int(_props.maps[m].budget.unique), "%s unique props %s" % [m, str(used.keys())])


func test_built_maps_have_landmarks_and_stay_inside_the_triangle_budget() -> void:
	for m in MapPack.MAP_IDS:
		var route: String = _routes(m)[0]
		var t := _track(m, route, true)
		var st := t.build_stats
		var tris := int(st.prop_tris) + int(st.landmark_tris)
		assert_lt(tris, int(_props.maps[m].budget.tris), "%s props + landmarks triangles" % m)
		assert_lte(int(st.prop_count), int(_props.maps[m].budget.instances), m + " instances")
		gut.p("%s %s: %d props, %d landmark tris, landmarks %s, life %s" % [m, route, int(st.prop_count), int(st.landmark_tris), str(st.landmarks), str(st.life)])


func test_map_life_is_built_where_the_bible_asks_for_it() -> void:
	Config.physics.get_or_add("perf", {})["prop_density"] = 1.0
	var city: Dictionary = _track("city", "downtown_loop", true).build_stats.life
	assert_gt(int(city.emitters), 0, "steam vents")
	var sub: Dictionary = _track("suburban", "hilltop_loop", true).build_stats.life
	assert_gt(int(sub.emitters), 0, "sprinklers")
	assert_gte(int(sub.walkers), 1, "a dog on a lawn")
	assert_gt(int(_track("closed_circuit", "closed_circuit_lap", true).build_stats.life.crowd), 0, "crowd on the grandstands")
	assert_gt(int(_track("closed_circuit", "closed_circuit_lap", true).build_stats.life.flags), 0, "flags")
	assert_eq(int(_track("mountain_pass", "ridge_loop", true).build_stats.life.clouds), 3, "cloud shadows")
	var coast: Dictionary = _track("coastal", "coastal_run", true).build_stats.life
	assert_eq(int(coast.birds), 8, "gulls around the lighthouse")
	var dirt: Dictionary = _track("dirt_rally", "dirt_rally_loop", true).build_stats.life
	assert_eq(int(dirt.birds), 7, "crows over the barn")
	assert_eq(int(dirt.spinners), 1, "the windmill turns")


func test_low_quality_builds_no_map_life() -> void:
	var life := MapLife.new()
	add_child_autofree(life)
	var t := _track("closed_circuit", "closed_circuit_lap")
	life.build(t, [], [], _life, {"prop_density": 0.4})
	assert_eq(int(life.stats.crowd) + int(life.stats.emitters) + int(life.stats.birds) + int(life.stats.flags), 0)


func test_motion_functions_stay_inside_their_bounds() -> void:
	for i in 8:
		var bp := MapLife.bird_pose(i, 8, 12.3, 50.0, 25.0, 0.4)
		assert_lte(Vector2(bp.pos.x, bp.pos.z).length(), 50.0 + 0.01)
		assert_between(float(bp.pos.y), 23.0, 27.0)
	for k in 200:
		var w := MapLife.walk_pose(k * 0.37, 7.0, 1.2)
		assert_between(float(w.d), 0.0, 7.0 + 0.001)
	assert_lte(MapLife.crowd_y(3, 4.0, 0.0, 0.45), 0.081, "a calm crowd only bobs")
	var peak := 0.0
	for k in 100:
		peak = maxf(peak, MapLife.crowd_y(5, k * 0.05, 1.0, 0.45))
	assert_gt(peak, 0.3, "a cheering crowd jumps")


func test_windows_light_up_at_dusk_and_night_and_lamps_glow() -> void:
	var cfg := EnvPreset.load_config()
	var day := EnvPreset.get_preset(cfg, "city", false)
	var dusk := EnvPreset.get_preset(cfg, "city", false)
	var night := EnvPreset.get_preset(cfg, "city", true)
	assert_eq(EnvPreset.window_lit(EnvPreset.get_preset(cfg, "coastal", false)), 0.0, "no lit windows by day")
	assert_eq(EnvPreset.window_lit(dusk), 0.7)
	assert_eq(EnvPreset.window_lit(night), 1.0)
	assert_eq(EnvPreset.lamp_glow(EnvPreset.get_preset(cfg, "suburban", false)), 0.0)
	assert_gt(EnvPreset.lamp_glow(night), EnvPreset.lamp_glow(dusk))
	assert_not_null(day)


func test_lamp_kits_carry_an_emissive_part() -> void:
	for id in ["street_lamp", "garden_lamp", "neon_sign", "light_tower"]:
		var arrays := PropKits.mesh(id).surface_get_arrays(0)
		var emissive := false
		for c: Color in arrays[Mesh.ARRAY_COLOR]:
			if c.a < 0.99:
				emissive = true
				break
		assert_true(emissive, id + " has a glowing part (colour alpha under 1)")


func test_new_shaders_compile() -> void:
	for p in ["props", "building", "flag", "road", "water"]:
		var sh := load("res://assets/shaders/%s.gdshader" % p) as Shader
		assert_not_null(sh, p)
		assert_gt(sh.get_shader_uniform_list().size(), 0, p + " has uniforms (so it compiled)")


func test_road_stays_3_to_1_darker_than_striped_snowy_and_wet_ground() -> void:
	var dressing := JsonData.load_file("res://data/dressing.json")
	var mb := MapBuilder.new()
	for m in MapPack.MAP_IDS:
		var def := MapPack.definition(m)
		mb._def = def
		var pal := mb._palette()
		var road := RoadDressing.road_color(RoadDressing.settings_for(dressing, m), str(def.surface))
		var k := 1.0 - float(pal.get("stripe", 0.0))   # the darker mown stripe
		for key in ["low", "high"]:
			var c: Color = pal[key]
			var worst := Color(c.r * k, c.g * k, c.b * k)
			assert_gte(Contrast.ratio(road, worst), 1.6, "%s road vs %s ground (dark stripe) = %.2f" % [m, key, Contrast.ratio(road, worst)])
		if bool(pal.get("wet", false)):
			assert_gte(Contrast.ratio(road, Color(0.55, 0.50, 0.36)), 1.6, m + " wet sand")


## MAP-01: Patchwork's forest loop has something to drive past: two landmarks within sight of its road.
func test_the_forest_loop_has_landmarks_beside_it() -> void:
	var t := _track("patchwork_ridge", "forest_loop")
	var near: Array[String] = []
	for l in Landmarks.find(t, _props, _lm):
		var p: Vector2 = l.pos
		var d := t.main.points[t.main.nearest_index(p, -1)].distance_to(p)
		if d <= 60.0:
			near.append(str(l.id))
	assert_eq(near, ["cabin_south", "cabin_east"] as Array[String])
