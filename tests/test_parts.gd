extends GutTest
## PCU-01..04: part stats, one part per slot, Wizard not for sale, pity, spending rules, PR cap, v1 save migration.

var parts: Dictionary
var rc: Dictionary
var eco: Dictionary
var db: Dictionary


func before_all() -> void:
	parts = JsonData.load_file("res://data/parts.json")
	rc = JsonData.load_file("res://data/roulette.json")
	eco = JsonData.load_file("res://data/economy.json")
	db = CarDb.load_file("res://data/cars.json")


func _starter() -> CarStats:
	return db.roster[0]


func test_part_stats_apply_on_top_of_base() -> void:
	var c := _starter()
	var upgraded := Parts.apply(c, {"engine": "pro", "turbo": "wizard", "brakes": "budget", "transmission": "sport", "nitrous": "pro"}, parts)
	assert_eq(upgraded.acceleration, c.acceleration + 12.0, "Pro Engine = base + 12")
	assert_eq([upgraded.braking, upgraded.brake_mps2], [c.braking + 4.0, 16.0], "Budget brakes")
	assert_eq([upgraded.top_speed, upgraded.boost], [c.top_speed, c.boost], "the new slots add no stat points")
	assert_eq([upgraded.turbo_tier, upgraded.gearbox_tier, upgraded.nitrous_tier], [4, 2, 3])
	assert_eq(c.acceleration, 27.0, "the roster car itself is never modified")
	var maxed := CarStats.from_entry({"id": 9, "stats": {"acceleration": 95}})
	assert_eq(Parts.apply(maxed, {"engine": "wizard"}, parts).acceleration, 100.0, "stats cap at 100")
	var phys := JsonData.load_physics()
	var base_top: float = c.physics_values(phys).top_speed
	var pro_top: float = Parts.apply(c, {"transmission": "pro"}, parts).physics_values(phys).top_speed
	assert_almost_eq(pro_top / base_top, 1.039, 0.0005, "Pro Transmission: +3.9% top speed")


## The story gate of data/unlocks.json passed: this file tests the rest.
func _story_done(p: Profile, level: int) -> void:
	p.level = maxi(p.level, level)
	for ch: Dictionary in Campaign.config().chapters:
		for e: Dictionary in ch.events:
			p.campaign.stars[e.id] = Campaign.CLEARED


func test_one_part_per_slot_and_replacements_return_to_inventory() -> void:
	var p := Profile.new_game(1)
	_story_done(p, 8)
	p.part_tokens.append({"part": "engine", "tier": "budget"})
	p.part_tokens.append({"part": "engine", "tier": "sport"})
	assert_true(PartsShop.install_token(p, 1, 0, parts).ok)
	assert_eq(PartsShop.installed_tier(p, 1, "engine"), "budget")
	assert_true(PartsShop.install_token(p, 1, 0, parts).ok, "higher tier replaces the lower one")
	assert_eq(PartsShop.installed_tier(p, 1, "engine"), "sport")
	assert_eq(p.part_tokens.size(), 1, "the replaced Budget part is back in the inventory")
	assert_eq(p.part_tokens[0].tier, "budget")
	assert_eq(PartsShop.install_token(p, 1, 0, parts).reason, "not_upgrade", "no downgrade")
	assert_eq((p.installed["1"] as Dictionary).size(), 1, "one entry per slot")
	assert_true(PartsShop.uninstall(p, 1, "engine"))
	assert_eq(p.part_tokens.size(), 2)


func test_wizard_is_roulette_only_and_shop_gates_and_spending() -> void:
	var p := Profile.new_game(1)
	var car := _starter()
	p.wallet.grant(1000000, 1000, "test")
	p.campaign.stars["1-5"] = Campaign.CLEARED   # the story half of the Sport gate; the level half is tested here
	assert_eq(PartsShop.can_buy(p, car, "engine", "wizard", "dd", parts).reason, "roulette_only")
	assert_eq(Parts.price_dd("F", "wizard", parts), -1)
	assert_eq(PartsShop.can_buy(p, car, "engine", "sport", "dd", parts).reason, "level", "Sport needs Lv 8")
	assert_eq(PartsShop.can_buy(p, car, "engine", "sport", "dd", parts).need, 8)
	p.level = 7
	assert_eq(PartsShop.can_buy(p, car, "engine", "sport", "dd", parts).reason, "level", "Lv 7: Sport locked with Lv 8")
	p.level = 8
	var dd_before := p.wallet.dd
	assert_true(PartsShop.buy_and_install(p, car, "engine", "sport", "dd", parts).ok)
	assert_eq(p.wallet.dd, dd_before - 625, "Tier F Sport part costs 625 DD")
	assert_eq(PartsShop.can_buy(p, car, "engine", "budget", "dd", parts).reason, "not_upgrade")
	var poor := Profile.new_game(1)
	var r := PartsShop.buy_and_install(poor, car, "brakes", "budget", "dd", parts)
	assert_eq(r.reason, "funds")
	assert_eq(r.need, 250, "need X more")
	assert_eq(Parts.price_gold("F", "budget", parts), 5, "250 DD / 200 rounded to 5")
	assert_eq(poor.wallet.dd, 0, "a blocked purchase costs nothing")
	assert_eq(PartsShop.can_buy(poor, db.roster[5], "brakes", "budget", "dd", parts).reason, "not_owned")


func test_pity_guarantees_wizard_on_spin_50_and_resets_only_on_wizard() -> void:
	var tiers: Dictionary = db.tiers
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var p := Profile.new_game(1)
	p.pity = 49
	var r := Roulette.roll_one(p, rc, parts, tiers, rng, "F")
	assert_eq(r.id, "wizard", "spin 50 after 49 misses yields a Wizard")
	assert_true(r.forced)
	assert_eq(p.pity, 0)
	p.pity = 10
	for i in 5:
		var x := Roulette.roll_one(p, rc, parts, tiers, rng, "F")
		if x.id == "wizard":
			p.pity = 99   # not reachable at 0.1% for 5 spins; keeps the test deterministic
	assert_gte(p.pity, 15, "pity counts up on non-Wizard spins")
	assert_eq(p.roulette_log.size(), 6, "every spin is in the audit log")


func test_roulette_costs_ticket_first_then_gold_and_published_odds_sum_to_one() -> void:
	var tiers: Dictionary = db.tiers
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var p := Profile.new_game(1)
	assert_eq(Roulette.spin(p, rc, parts, tiers, rng).reason, "funds")
	assert_eq(Roulette.spin(p, rc, parts, tiers, rng).need, 60)
	p.roulette_tickets = 1
	assert_true(Roulette.spin(p, rc, parts, tiers, rng).ok)
	assert_eq(p.roulette_tickets, 0, "ticket used before Gold")
	p.wallet.add("gold", 60, "t")
	assert_true(Roulette.spin(p, rc, parts, tiers, rng).ok)
	assert_eq(p.wallet.gold, 0 + _gold_gained(p), "60 Gold spent")
	var sum := 0.0
	for o: Dictionary in rc.outcomes:
		sum += float(o.odds)
	assert_almost_eq(sum, 1.0, 0.0001)
	var nat := 0.0
	for e in Roulette.natural_table(rc):
		nat += float(e.p)
	assert_almost_eq(nat, 1.0, 0.0001, "natural roll table is a full distribution")
	var pk := Profile.new_game(1)
	pk.parts_packages = 200
	for i in 200:
		for t: Dictionary in Roulette.open_package(pk, rc, parts, rng).tokens:
			assert_ne(t.tier, "wizard", "packages never hold a Drift Wizard part")
	assert_eq(pk.part_tokens.size() + pk.spare_tyres.size(), 600)
	assert_gt(pk.spare_tyres.size(), 0, "some of them are tyre sets")


func _gold_gained(p: Profile) -> int:
	var g := 0
	for e in p.wallet.ledger:
		if e.cur == "gold" and e.amount > 0 and e.source != "t":
			g += e.amount
	return g


func test_fully_upgraded_car_stays_within_next_tier_floor_plus_45() -> void:
	var order: Array = db.tiers.order
	var full := {}
	for slot: String in parts.slots:
		full[slot] = "wizard"
	var worst := 0
	for c: CarStats in db.roster:
		var ti := order.find(c.tier)
		if ti >= order.size() - 1:
			continue
		var next_floor := int(db.tiers.pr_base[order[ti + 1]])
		var pr := Parts.apply(c, full, parts).total_rating()
		worst = maxi(worst, pr - next_floor)
		assert_lte(pr, next_floor + 45, "%s fully upgraded PR %d" % [c.display_name, pr])


func test_v1_save_migrates_to_v2_with_parts_fields() -> void:
	var path := "user://test_v1.json"
	var p := Profile.new_game(1)
	var d := p.to_dict()
	for k in ["part_tokens", "installed", "kit_tokens", "pity", "spins", "xp_boost_races", "roulette_log", "roulette_seed"]:
		d.erase(k)
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": 1, "data": d}))
	f.close()
	var r := SaveSystem.load_profile(path, 1)
	assert_eq(r.source, "main", "a v1 save still loads")
	assert_eq(r.profile.pity, 0)
	assert_eq(r.profile.part_tokens.size(), 0)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func test_packages_opened_one_after_another_do_not_repeat_each_other() -> void:
	var path: String = GameState.save_path
	var keep: Profile = GameState.profile
	GameState.save_path = "user://test_packages.json"
	GameState.profile = Profile.new_game(1)
	GameState.profile.parts_packages = 6
	var seen := {}
	for i in 6:
		var toks: Array = GameState.open_package().tokens
		seen[JSON.stringify(toks)] = true
	assert_gt(seen.size(), 1, "six packages in a row are not all the same three parts")
	assert_eq(GameState.profile.packages_opened, 6)
	assert_eq(Profile.from_dict(GameState.profile.to_dict()).packages_opened, 6, "the count is saved")
	var old := GameState.profile.to_dict()
	old.erase("packages_opened")
	assert_eq(Profile.from_dict(old).packages_opened, 0, "an older save starts at 0")
	GameState.save_path = path
	GameState.profile = keep
	DirAccess.remove_absolute("user://test_packages.json")
