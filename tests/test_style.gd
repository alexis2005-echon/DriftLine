extends GutTest
## PCU-05/06: style score, XP multiplier cap, kit data, every kit fits every body base, kits are cosmetic.

var st: Dictionary
var kits: Array
var by_id := {}
var models: Dictionary


func before_all() -> void:
	st = JsonData.load_file("res://data/style.json")
	kits = JsonData.load_file("res://data/kits.json").kits
	for k: Dictionary in kits:
		by_id[k.id] = k
	models = JsonData.load_file("res://data/car_models.json")


func _eq(ids: Array) -> Dictionary:
	var eq := {}
	for id: String in ids:
		eq[by_id[id].slot] = id
	return eq


func test_stock_is_x1_and_five_common_street_kits_score_65() -> void:
	assert_eq(Style.score({}, by_id, st), 0.0)
	assert_eq(Style.xp_multiplier(0.0, st), 1.0, "stock car = x1.00")
	var eq := _eq(["street_front_bumper", "street_rear_bumper", "street_side_skirts", "street_spoiler", "street_hood_roof"])
	var s := Style.score(eq, by_id, st)
	assert_almost_eq(s, 65.0, 0.001, "(10+10+8+12+10) x 1.30 set bonus")
	assert_almost_eq(Style.xp_multiplier(s, st), 1.26, 0.0001)
	# 3 same-family kits: +15%; a different-family kit does not count towards the set
	var three := _eq(["street_front_bumper", "street_rear_bumper", "street_side_skirts"])
	assert_almost_eq(Style.score(three, by_id, st), 28.0 * 1.15, 0.001)
	var mixed := _eq(["street_front_bumper", "street_rear_bumper", "track_spoiler"])
	assert_almost_eq(Style.score(mixed, by_id, st), 10.0 + 10.0 + 12.0 * 1.3, 0.001, "no set bonus with 2+1; Rare x1.3")
	assert_eq(Style.set_info(eq, by_id, st).count, 5)


func test_multiplier_is_capped_and_neon_night_bonus_applies_only_at_night() -> void:
	var full := _eq(["showboat_front_bumper", "showboat_rear_bumper", "showboat_side_skirts", "showboat_wide_body", "showboat_spoiler", "showboat_hood_roof", "showboat_neon"])
	var s := Style.score(full, by_id, st)
	assert_gt(s, 125.0, "full Epic/Rare Showboat set is far past the cap point")
	assert_eq(Style.xp_multiplier(s, st), 1.5, "multiplier cap x1.50")
	assert_eq(Style.xp_multiplier(100000.0, st), 1.5)
	var neon := _eq(["street_neon"])
	assert_eq(Style.score(neon, by_id, st, false), 15.0)
	assert_eq(Style.score(neon, by_id, st, true), 30.0, "+15 on night maps")
	var no_neon := _eq(["street_front_bumper"])
	assert_eq(Style.score(no_neon, by_id, st, true), 10.0, "no neon kit, no night bonus")


func test_kit_catalogue_is_7_slots_x_4_families_and_race_xp_uses_the_multiplier() -> void:
	assert_eq(kits.size(), 28)
	for fam: String in st.families:
		for slot: String in st.slots:
			assert_true(by_id.has("%s_%s" % [fam, slot]), "kit %s_%s exists" % [fam, slot])
	var eco := JsonData.load_file("res://data/economy.json")
	var p := Profile.new_game(1)
	var a := Economy.race_award(p, {"mode": "circuit", "track": "t", "tier": "F", "place": 4, "points": 0.0}, eco)
	var q := Profile.new_game(1)
	var b := Economy.race_award(q, {"mode": "circuit", "track": "t", "tier": "F", "place": 4, "points": 0.0, "style_mult": 1.26}, eco)
	assert_eq(b.xp, roundi(a.xp * 1.26), "style multiplier applies to race XP")


func test_kits_are_cosmetic_and_equip_rules() -> void:
	var p := Profile.new_game(1)
	var car: CarStats = CarDb.load_file("res://data/cars.json").roster[0]
	var parts := JsonData.load_file("res://data/parts.json")
	var before := Parts.apply(car, {}, parts)
	var k: Dictionary = by_id["track_spoiler"]
	assert_false(KitShop.equip(p, 1, k), "cannot equip a kit you do not own")
	p.wallet.grant(100000, 100, "t")
	var tiers: Dictionary = CarDb.load_file("res://data/cars.json").tiers
	assert_true(KitShop.buy(p, k, "F", "dd", st, tiers).ok)
	assert_eq(KitShop.buy(p, k, "F", "dd", st, tiers).reason, "owned")
	assert_true(KitShop.equip(p, 1, k))
	assert_eq(KitShop.equipped_on(p, 1).spoiler, "track_spoiler")
	var after := Parts.apply(car, {}, parts)
	assert_eq(after.physics_values(JsonData.load_physics()), before.physics_values(JsonData.load_physics()), "any kit: car stats unchanged")
	assert_true(KitShop.unequip(p, 1, "spoiler"))
	assert_eq(KitShop.buy(Profile.new_game(1), k, "F", "dd", st, tiers).reason, "funds")


func test_every_kit_fits_every_body_base() -> void:
	var bases: Dictionary = models.bases
	assert_gte(bases.size(), 5)
	for base_id: String in bases:
		var b: Dictionary = bases[base_id]
		var hw := float(b.width) * 0.5
		var half_l := float(b.length) * 0.5
		for k: Dictionary in kits:
			var node := KitMesh.build(k.slot, k.family, b, Color.html("#3366cc"))
			var mi := node.get_child(0) as MeshInstance3D
			var tris: int = mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size() / 3
			var box := mi.mesh.get_aabb()
			var ok: bool = tris > 0 and tris <= 400 \
				and box.position.x >= -(hw + 0.7) and box.end.x <= hw + 0.7 \
				and box.position.z >= -(half_l + 1.0) and box.end.z <= half_l + 1.0 \
				and box.position.y >= -0.1 and box.end.y <= float(b.roof_h) + 1.3
			assert_true(ok, "%s on %s: %d tris, box %s" % [k.id, base_id, tris, str(box)])
			node.free()


func test_access_rules_dirt_only_touring_import_f_to_c() -> void:
	var acc := JsonData.load_file("res://data/access.json")
	var roster: Array[CarStats] = CarDb.load_file("res://data/cars.json").roster
	var by_name := {}
	for c in roster:
		by_name[c.display_name] = c
	assert_true(Access.can_enter(by_name["Tsubame"], "dirt", acc).ok, "Tier F Import: dirt ok")
	assert_true(Access.can_enter(by_name["Pfennig"], "dirt", acc).ok, "Tier F Touring: dirt ok")
	assert_true(Access.can_enter(by_name["Shiden"], "dirt", acc).ok, "Tier C Import: dirt ok")
	assert_false(Access.can_enter(by_name["Blackjack"], "dirt", acc).ok, "Powerhouse: no dirt event")
	assert_false(Access.can_enter(by_name["Ryujin"], "dirt", acc).ok, "Tier B Import: dirt hidden")
	assert_true(Access.can_enter(by_name["Ryujin"], "dirt", acc).reason.contains("Tier F to C"), "explains why")
	assert_false(Access.can_enter(by_name["Seraph"], "dirt", acc).ok, "Electric: no dirt")
	for c in roster:
		assert_true(Access.can_enter(c, "city", acc).ok and Access.can_enter(c, "track", acc).ok, "city and track are open to every car")
	assert_true(Access.can_enter(by_name["Nordlys"], "unknown_env", acc).ok, "no rule = open")
