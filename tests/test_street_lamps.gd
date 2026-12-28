extends GutTest
## ENV-11: street lamps: layout per map from data/street_lamps.json, poles off the road, additive pools on it.

const ROUTES := ["city:bridge_run", "city:pursuit", "suburban:hilltop_loop", "coastal:coastal_run", "mountain_pass:summit_run", "dirt_rally:dirt_rally_loop", "closed_circuit:closed_circuit_lap"]

var _cfg: Dictionary
var _tracks := {}
var _lamps := {}


func before_all() -> void:
	_cfg = LampPlacer.load_config()


func after_all() -> void:
	for t: Track in _tracks.values():
		t.free()


func _track(spec: String) -> Track:
	if not _tracks.has(spec):
		var t := Track.new()
		add_child(t)
		t.load_from(Config.track_data(spec), false, true)
		_tracks[spec] = t
	return _tracks[spec]


func _place(spec: String) -> Array[Dictionary]:
	if not _lamps.has(spec):
		var placed: Array[Dictionary] = LampPlacer.place(_track(spec), _cfg)
		_lamps[spec] = placed
	return _lamps[spec]


## Gaps (m along the main road) between neighbouring lamps of the main road.
func _gaps(spec: String) -> Array[float]:
	var ss: Array[float] = []
	for l in _place(spec):
		if int(l.path) == 0:
			ss.append(float(l.s))
	ss.sort()
	var out: Array[float] = []
	for i in range(1, ss.size()):
		out.append(ss[i] - ss[i - 1])
	return out


func _check_spacing(spec: String, every: float) -> void:
	var gaps := _gaps(spec)
	assert_gt(gaps.size(), 5, spec)
	var close := 0
	var even := 0
	for g in gaps:
		if g < every * 0.85:
			close += 1
		if absf(g - every) <= every * 0.12:
			even += 1
	assert_eq(close, 0, "%s: no two lamps closer than the spacing" % spec)
	assert_gt(float(even) / gaps.size(), 0.8, "%s: lamps every %d m" % [spec, int(every)])


func test_no_pole_stands_on_a_road_in_a_building_or_in_the_water() -> void:
	for spec: String in ROUTES:
		var t := _track(spec)
		var index := PropPlacer.new()
		index.setup(t, JsonData.load_file("res://data/props.json"))
		var hw := t.road_width * 0.5
		assert_gt(_place(spec).size(), 0, spec)
		for l in _place(spec):
			var p: Vector2 = l.pos
			assert_gte(index.road_distance(p, hw + 3.0), hw + 0.5, "%s pole off the road at %s" % [spec, p])
			if not t.on_deck(p):
				assert_false(t.terrain.is_building(p.x, p.y) or t.terrain.is_water(p.x, p.y) or t.terrain.is_cliff(p.x, p.y), "%s pole clear at %s" % [spec, p])
			if t.edge_walls and int(l.path) == 0:
				var lat := t.main.lateral_distance(p, t.main.nearest_index(p, -1))
				assert_gt(absf(lat - hw - t.guardrail_offset), 0.4, "%s pole not in the guardrail" % spec)


func test_city_lamps_alternate_every_32_m_and_cross_all_bridges() -> void:
	_check_spacing("city:bridge_run", 32.0)
	var sides: Array[float] = []
	var by_s := _place("city:bridge_run").filter(func(l: Dictionary) -> bool: return int(l.path) == 0)
	by_s.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.s) < float(b.s))
	var swaps := 0
	for i in range(1, by_s.size()):
		if float(by_s[i].side) != float(by_s[i - 1].side):
			swaps += 1
	assert_gt(float(swaps) / (by_s.size() - 1), 0.8, "alternate sides")
	var t := _track("city:pursuit")
	for br: BridgeSpan in t.bridges:
		var on := _place("city:pursuit").filter(func(l: Dictionary) -> bool: return br.in_deck(l.pos))
		assert_gt(on.size(), 0 if br.length < 30.0 else 1, "lamps on the %s bridge" % br.id)


func test_suburban_lamps_stand_on_one_side_every_45_m() -> void:
	_check_spacing("suburban:hilltop_loop", 45.0)
	for l in _place("suburban:hilltop_loop"):
		assert_eq(float(l.side), 1.0)


func test_coastal_lamps_stand_on_the_sea_side_every_40_m() -> void:
	_check_spacing("coastal:coastal_run", 40.0)
	var t := _track("coastal:coastal_run")
	var wrong := 0
	var seen := 0
	for l in _place("coastal:coastal_run"):
		var right := Vector2(-l.tangent.y, l.tangent.x)
		var near := LampPlacer.water_distance(t, l.road, right)
		var far := LampPlacer.water_distance(t, l.road, -right)
		if near == INF and far == INF:
			continue
		seen += 1
		if (near if float(l.side) > 0.0 else far) > (far if float(l.side) > 0.0 else near):
			wrong += 1
	assert_gt(seen, 5)
	assert_eq(wrong, 0)


func test_mountain_lamps_stand_only_at_sharp_corners_and_the_tunnel_mouth() -> void:
	var t := _track("mountain_pass:summit_run")
	var spots: Array[Vector2] = []   # s ranges that may hold a lamp
	for c in CornerFinder.find(t.main, float(_cfg.maps.mountain_pass.radius_m)):
		spots.append(Vector2(t.main.s_of(int(c.start)), t.main.s_of(int(c.start)) + float(c.count) * t.main.ds))
	for m in Landmarks.find(t, JsonData.load_file("res://data/props.json"), JsonData.load_file("res://data/landmarks.json")):
		if m.id == "tunnel_mouth":
			spots.append(Vector2(float(m.s) - 15.0, float(m.s) + 15.0))
	for l in _place("mountain_pass:summit_run"):
		var ok := spots.any(func(r: Vector2) -> bool: return float(l.s) >= r.x - 3.0 and float(l.s) <= r.y + 3.0)
		assert_true(ok, "lamp at s %.0f" % float(l.s))


func test_dirt_rally_lamps_light_the_start_area_only() -> void:
	var t := _track("dirt_rally:dirt_rally_loop")
	var rule: Dictionary = _cfg.maps.dirt_rally
	for l in _place("dirt_rally:dirt_rally_loop"):
		var s := float(l.s)
		assert_true(s <= float(rule.after_m) or s >= t.main.length - float(rule.before_m), "lamp at s %.0f" % s)


func test_closed_circuit_pools_come_from_the_light_towers() -> void:
	var t := _track("closed_circuit:closed_circuit_lap")
	var towers: Array = PropPlacer.place(t, JsonData.load_file("res://data/props.json"), 1.0).filter(func(p: Dictionary) -> bool: return p.kit == "light_tower")
	var lamps := _place("closed_circuit:closed_circuit_lap")
	assert_eq(lamps.size(), towers.size())
	for i in lamps.size():
		assert_false(bool(lamps[i].pole), "no second pole")
		assert_eq(lamps[i].pos, towers[i].pos)


func test_city_props_no_longer_place_street_lamps_themselves() -> void:
	var cfg := JsonData.load_file("res://data/props.json")
	for layer: Dictionary in cfg.maps.city.layers:
		assert_ne(str(layer.get("kit", "")), "street_lamp", "lamps would be doubled")


func test_pools_are_off_at_noon_and_on_at_night() -> void:
	var env := EnvPreset.load_config()
	var lamps := LampBuilder.build(_track("city:bridge_run"), false)
	add_child_autofree(lamps)
	lamps.set_glow(float(EnvPreset.sample(env, "city", 12.0).lamp))
	assert_eq(lamps.amount, 0.0)
	assert_false(lamps.pools.visible)
	lamps.set_glow(float(EnvPreset.sample(env, "city", 0.0).lamp))
	assert_eq(lamps.amount, 1.0)
	assert_true(lamps.pools.visible)
	assert_between(LampBuilder.amount_for(_cfg, 0.65), 0.1, 0.9, "part of the lamps are on while dusk comes")


func test_pool_light_never_adds_up_past_one_lamp_and_low_keeps_the_posts_by_the_road() -> void:
	var t := _track("city:bridge_run")
	var high := LampBuilder.build(t, false)
	var low := LampBuilder.build(t, true)
	add_child_autofree(high)
	add_child_autofree(low)
	var top := 0.0
	for mi: MeshInstance3D in high.pools.get_children():
		for c: Color in (mi.mesh as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_COLOR]:
			top = maxf(top, c.r)
	assert_between(top, 0.5, 1.0)
	assert_lte(float(_cfg.pool_strength), 0.5)
	assert_eq(low.pole_count, high.pole_count, "a post by the road can be hit, so every setting draws it")
	assert_eq(low.pools.get_child_count(), high.pools.get_child_count(), "Low keeps the pools")
	assert_lt(high.tris, 80000)
