extends GutTest
## A signature livery for every car (data/liveries.json) and how one is worn.

var _cfg: Dictionary


func before_each() -> void:
	_cfg = JsonData.load_file("res://data/paint.json")


func after_each() -> void:
	UnlockAll.forced = false


func _cars() -> Array:
	return Config.roster


func test_every_car_has_its_own_design() -> void:
	var rows: Dictionary = Liveries.config().cars
	assert_eq(rows.size(), _cars().size())
	var names := {}
	var designs := {}
	for c: CarStats in _cars():
		var row := Liveries.signature(c.id)
		assert_false(row.is_empty(), "car %d" % c.id)
		names[str(row.name)] = true
		designs[JSON.stringify([row.color, row.pattern, row.colors])] = true
	assert_eq(names.size(), _cars().size(), "names are unique")
	assert_eq(designs.size(), _cars().size(), "designs are unique")


func test_patterns_colours_finishes_and_decals_are_valid() -> void:
	var rows: Array = []
	for c: CarStats in _cars():
		rows.append([c.id, Liveries.signature(c.id)])
	for id: String in _cfg.liveries:
		rows.append([1, _cfg.liveries[id]])
	for r: Array in rows:
		var row: Dictionary = r[1]
		var what := "%d %s" % [r[0], row.name]
		assert_gt(Liveries.PATTERNS.find(str(row.pattern)), 0, what)
		assert_between((row.colors as Array).size(), 1, 3, what)
		for tone: String in (row.colors as Array) + [row.color]:
			assert_true(Color.html_is_valid(tone), what)
		if row.has("finish"):
			assert_true(Liveries.config().finishes.has(row.finish), what)
		var set_ := Liveries.decals_of(row)
		assert_lte(set_.size(), 4, what)
		assert_eq(DecalSet.clean(set_).size(), set_.size(), what + ": unknown decal or a full zone")
		assert_eq(DecalSet.for_car(r[0], set_).skipped, 0, what + ": a zone this car does not have")


func test_police_cars_wear_police_liveries() -> void:
	for id: int in [4, 70, 71, 72, 73, 74]:
		assert_true(str(Liveries.signature(id).pattern).begins_with("police"), str(id))


func test_rules_rise_with_the_price_inside_the_tier() -> void:
	for tier: String in Config.tiers.order:
		var cars := _cars().filter(func(c: CarStats) -> bool: return c.tier == tier)
		cars.sort_custom(func(a: CarStats, b: CarStats) -> bool: return a.price_dd < b.price_dd or (a.price_dd == b.price_dd and a.id < b.id))
		var chapter := Unlocks.chapter_of(tier)
		var events: Array = range(2, 11).map(func(n: int) -> String: return "%d-%d" % [chapter, n])
		events.append("king:" + tier)
		var base := Config.tier_unlock_level(tier)
		var level := base
		var at := 0
		for c: CarStats in cars:
			var rule: Dictionary = Liveries.signature(c.id).unlock
			assert_between(int(rule.level), level, base + 5, str(c.id))
			assert_gte(events.find(str(rule.story)), at, str(c.id))
			level = int(rule.level)
			at = events.find(str(rule.story))
		assert_eq(str(Liveries.signature(cars[-1].id).unlock.story), "king:" + tier)


func test_only_an_owned_and_unlocked_car_wears_its_livery() -> void:
	var p := Profile.new_game(1)
	p.owned.assign([])
	assert_eq(Liveries.state(p, 1, "sig").text, "Buy the car first")
	p.owned.assign([1])
	assert_eq(Liveries.state(p, 1, "sig").text, "Clear 1-2")
	assert_false(Liveries.wear(p, 1, "sig"))
	p.campaign.stars["1-2"] = Campaign.CLEARED
	assert_true(Liveries.wear(p, 1, "sig"))
	UnlockAll.forced = true
	p.owned.assign([1, 68])
	assert_true(Liveries.wear(p, 68, "sig"))


func test_worn_livery_saves_and_a_colour_takes_it_off() -> void:
	var p := Profile.new_game(1)
	p.owned.assign([1])
	p.campaign.stars["1-2"] = Campaign.CLEARED
	Paint.set_color(p, 1, "red", _cfg)
	Liveries.wear(p, 1, "sig")
	var back := Profile.from_dict(p.to_dict())
	assert_eq(Liveries.worn_id(back, 1), "sig")
	assert_eq(Paint.color_for(back, 1, _cfg), Color.html(str(Liveries.signature(1).color)))
	assert_eq(Paint.finish_for(back, 1, _cfg).pattern, Liveries.PATTERNS.find(str(Liveries.signature(1).pattern)))
	Liveries.wear(back, 1, "")
	assert_eq(Paint.color_for(back, 1, _cfg), Color.html("#d9322b"), "the plain colour was kept")
	Liveries.wear(back, 1, "sig")
	Paint.set_color(back, 1, "blue", _cfg)
	assert_eq(Liveries.worn_id(back, 1), "")


func test_an_old_save_keeps_its_worn_king_livery() -> void:
	var d := Profile.new_game(1).to_dict()
	d["liveries"] = ["king_F"]
	d["paint"] = {"1": {"color": "livery:king_F", "stripe": 0}}
	var moved := SaveSystem.migrate(d, 15)
	var p := Profile.from_dict(moved)
	assert_eq(Liveries.worn_id(p, 1), "king_F")
	assert_eq(Paint.color_for(p, 1, _cfg), Color.html("#7ad06a"))


func test_livery_decals_are_not_the_players() -> void:
	var p := Profile.new_game(1)
	p.owned.assign([1])
	p.campaign.stars["1-2"] = Campaign.CLEARED
	DecalSet.put(p, 1, [DecalSet.entry("door", "vorno")])
	Liveries.wear(p, 1, "sig")
	var own := DecalSet.on(p, 1)
	var all := Liveries.dressed(p, 1, own, _cfg)
	assert_eq(own.size(), 1, "the player's slots are untouched")
	assert_eq(all.size(), 1 + (Liveries.signature(1).decals as Array).size())
	assert_eq(all[-1].id, "vorno", "the player's decals lie on top")
	assert_false(p.owned_decals.has("tofu"))


func test_the_paint_material_gets_the_pattern_and_the_cars_size() -> void:
	var node: Node3D = autofree(CarModels.instance_for(1, Config.car_models))
	CarGlb.apply_finish(node, Liveries.look(Liveries.signature(1)))
	var m := node.get_meta("paint_mat") as ShaderMaterial
	assert_eq(m.get_shader_parameter("pattern"), Liveries.PATTERNS.find("side_bands"))
	var dims: Vector4 = m.get_shader_parameter("car_dims")
	var fit := CarGlb.fit_for(1)
	assert_almost_eq(dims.y, float(fit.length), 0.001)
	assert_between(dims.w, 0.5, 1.5, "belt line")


func test_a_race_tells_of_a_new_livery() -> void:
	var p := Profile.new_game(1)
	p.owned.assign([1])
	var before := Unlocks.snapshot(p)
	p.campaign.stars["1-2"] = Campaign.CLEARED
	assert_has(Unlocks.news(before, p), "New: livery for %s" % Config.car(1).display_name)
