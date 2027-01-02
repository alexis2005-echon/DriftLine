extends GutTest

const GenKits := preload("res://tools/gen_kits.gd")
## PCU-05: 207 whole-car kits. Baked kits fit their own car (KitCheck), and each is the only one of its kind in its
## category; ownership, prices, tokens and the v5 save follow the kit rules.

var _data: Array
var _by_id := {}
var _style: Dictionary
var _tiers: Dictionary


func before_all() -> void:
	_data = JsonData.load_file("res://data/kits.json").kits
	for k: Dictionary in _data:
		_by_id[k.id] = k
	_style = JsonData.load_file("res://data/style.json")
	_tiers = CarDb.load_file("res://data/cars.json").tiers


func test_every_car_has_three_kits_and_no_two_in_a_category_are_alike() -> void:
	var total := Config.roster.size() * 3 + GenKits.EXTRA_KITS.size()
	assert_eq(_data.size(), total)
	var names := {}
	var seen := {}
	var roster: Array[CarStats] = CarDb.load_file("res://data/cars.json").roster
	for c in roster:
		for lv: String in _style.levels:
			var k: Dictionary = _by_id.get("%d_%s" % [c.id, lv], {})
			assert_false(k.is_empty(), "car %d %s" % [c.id, lv])
	for k: Dictionary in _data:
		var c: CarStats = Config.car(int(k.car))
		names[k.name] = true
		var look := "%s|%s|" % [c.category, k.level]
		for part in ["front", "skirts", "rear", "aero", "vents", "flares"]:
			look += JSON.stringify(k[part])
		assert_false(seen.has(look), "%s looks like %s" % [k.id, seen.get(look, "")])
		seen[look] = k.id
	assert_eq(names.size(), total, "every kit has its own name")


func test_every_kit_is_baked_inside_the_budget() -> void:
	for k: Dictionary in _data:
		var mesh := KitMesh.mesh_for(k)
		assert_not_null(mesh, "%s is baked" % k.id)
		assert_between(mesh.get_surface_count(), 1, 2, k.id)
		assert_between(mesh.get_faces().size() / 3, 50, KitMesh.MAX_TRIS, k.id)


## One car of every shape; tools/gen_kits.gd checks all 69 whenever kits are baked.
func test_kits_fit_their_car_and_the_baked_mesh_is_current() -> void:
	for id: int in [1, 6, 20, 43, 46, 50, 67]:
		var hull := KitHull.for_car(id)
		for lv: String in _style.levels:
			var k: Dictionary = _by_id["%d_%s" % [id, lv]]
			var b := KitMesh.build(k, hull)
			assert_eq(KitCheck.problems(b, hull), [] as Array[String], str(k.id))
			assert_eq(KitMesh.mesh_for(k).get_faces().size() / 3, b.commit().get_faces().size() / 3, "%s: run tools/gen_kits.gd" % k.id)


func test_a_kit_goes_on_its_own_car_only_and_shares_the_paint() -> void:
	var models := JsonData.load_file("res://data/car_models.json")
	var car: Node3D = autofree(CarModels.instance_for(6, models, Color.RED, _by_id["6_widebody"]))
	var body := car.get_child(0) as MeshInstance3D
	var kit := body.get_node("Kit") as MeshInstance3D
	assert_eq(kit.get_surface_override_material(0), body.get_surface_override_material(CarGlb.PAINT))
	var stock: Node3D = autofree(CarModels.instance_for(6, models))
	assert_gt((car.get_meta("front_wheels")[1] as Node3D).position.x, (stock.get_meta("front_wheels")[1] as Node3D).position.x, "wheels fill the flares")
	assert_eq(car.get_meta("width"), stock.get_meta("width"), "the hitbox does not grow")
	var other: Node3D = autofree(CarModels.instance_for(1, models, null, _by_id["6_widebody"]))
	assert_null(other.get_child(0).get_node_or_null("Kit"))


func test_prices_follow_the_tier_and_gold_has_a_floor() -> void:
	var dd: Array = _style.levels.map(func(lv: String) -> int: return KitShop.price_dd(_by_id["1_" + lv], "F", _style, _tiers))
	assert_eq(dd, [250, 625, 1250])
	var gold: Array = _style.levels.map(func(lv: String) -> int: return KitShop.price_gold(_by_id["1_" + lv], "F", _style, _tiers))
	assert_eq(gold, [5, 10, 15])
	assert_eq(KitShop.price_dd(_by_id["69_widebody"], "S", _style, _tiers), 275000)


## The story gate of data/unlocks.json passed: this file tests the rest.
func _story_done(p: Profile, level: int) -> void:
	p.level = maxi(p.level, level)
	for ch: Dictionary in Campaign.config().chapters:
		for e: Dictionary in ch.events:
			p.campaign.stars[e.id] = Campaign.CLEARED


func test_buying_equips_and_a_kit_never_fits_another_car() -> void:
	var p := Profile.new_game(1)
	_story_done(p, 3)
	p.owned.append(2)
	assert_eq(KitShop.buy(p, _by_id["1_sport"], "F", "dd", _style, _tiers).reason, "funds")
	p.wallet.grant(10000, 0, "t")
	assert_eq(KitShop.buy(p, _by_id["6_sport"], "F", "dd", _style, _tiers).reason, "car", "not your car")
	assert_true(KitShop.buy(p, _by_id["1_sport"], "F", "dd", _style, _tiers).ok)
	assert_eq(KitShop.equipped_on(p, 1), "1_sport")
	assert_eq(KitShop.buy(p, _by_id["1_sport"], "F", "dd", _style, _tiers).reason, "owned")
	assert_false(KitShop.equip(p, 2, _by_id["1_sport"]))
	assert_true(KitShop.unequip(p, 1))
	assert_eq(KitShop.equipped_on(p, 1), "")


func test_a_token_only_gives_kits_for_owned_cars_then_gold() -> void:
	var p := Profile.new_game(6)
	p.kit_tokens = 4
	var rng := RandomNumberGenerator.new()
	for i in 3:
		assert_eq(int(KitShop.open_token(p, _data, rng).kit.car), 6)
	assert_eq(p.owned_kits.size(), 3)
	var gold := p.wallet.gold
	assert_eq(KitShop.open_token(p, _data, rng).gold, 20)
	assert_eq(p.wallet.gold, gold + 20)
	assert_false(KitShop.open_token(p, _data, rng).ok)


func test_old_saves_turn_part_kits_into_tokens() -> void:
	var d := Profile.new_game(1).to_dict()
	d.kit_tokens = 2
	d.owned_kits = ["street_neon", "track_spoiler", "rally_wide_body", "street_spoiler"]
	d.equipped = {"1": {"neon": "street_neon"}}
	d.paint = {"1": {"color": "red", "stripe": 2}}
	var p := Profile.from_dict(SaveSystem.migrate(d.duplicate(true), 5))
	assert_eq(p.kit_tokens, 6)
	assert_eq(p.owned_kits.size(), 0)
	assert_eq(KitShop.equipped_on(p, 1), "")
	assert_eq(str(p.paint["1"].color), "red", "paint stays")
	var first := {"wallet": d.wallet, "xp": 0, "level": 1, "owned": [1]}
	assert_eq(Profile.from_dict(SaveSystem.migrate(first, 1)).kit_tokens, 0, "a v1 save still loads")
	_story_done(p, 3)
	p.owned_kits.append("1_sport")
	KitShop.equip(p, 1, _by_id["1_sport"])
	assert_eq(KitShop.equipped_on(Profile.from_dict(p.to_dict()), 1), "1_sport", "round trip")


func test_every_kit_survives_a_save_and_reload() -> void:
	var p := Profile.new_game(1)
	for k: Dictionary in _data:
		p.owned_kits.append(k.id)
		p.equipped[str(int(k.car))] = k.id
	var q := Profile.from_dict(p.to_dict())
	assert_eq(q.owned_kits.size(), _data.size(), "no kit is dropped on reload")
	assert_eq(q.equipped.get("42"), "42_gtr_widebody", "and it stays worn")
	assert_has(q.owned_kits, "42_gtr_widebody")
	assert_eq(Unlocks.owned_keys({"owned_kits": ["42_gtr_widebody", "1_sport"]}), ["kit:widebody:42_gtr_widebody", "kit:sport:1_sport"])
