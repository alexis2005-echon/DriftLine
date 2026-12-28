extends GutTest
## GDM-10: one-time rewards, completion rules, availability, special-vehicle access, quest data.

var cfg: Dictionary
var kits: Array


func before_all() -> void:
	cfg = JsonData.load_file("res://data/quests.json")
	kits = JsonData.load_file("res://data/kits.json").kits


func _rng() -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = 5
	return r


func test_first_clear_rewards_are_granted_exactly_once_and_replays_pay_25_percent() -> void:
	var p := Profile.new_game(1)
	var q := Quests.by_id(cfg, "q_delivery_1")      # gold 40 + Mochi unlock
	var a := Quests.complete(p, q, true, "", cfg, kits, _rng())
	assert_true(a.first)
	assert_eq(a.gold, 40)
	assert_eq(p.wallet.gold, 40)
	assert_true(p.unlocked_vehicles.has("mochi"))
	var b := Quests.complete(p, q, true, "", cfg, kits, _rng())
	assert_false(b.first)
	assert_eq(b.gold, 10, "replay pays 25%")
	assert_eq(p.wallet.gold, 50)
	assert_eq(p.unlocked_vehicles.size(), 1, "unlock is not granted twice")
	assert_eq(b.items.size(), 0)
	assert_eq(Quests.clears(p, "q_delivery_1"), 2)
	# items are first-clear only: package, ticket, livery
	var g := Quests.by_id(cfg, "q_gymkhana_1")       # parts package
	Quests.complete(p, g, true, "", cfg, kits, _rng())
	Quests.complete(p, g, true, "", cfg, kits, _rng())
	assert_eq(p.parts_packages, 1, "Parts Package granted once")
	var k := Quests.by_id(cfg, "q_king_F")           # gold 20 + livery
	Quests.complete(p, k, true, "", cfg, kits, _rng())
	Quests.complete(p, k, true, "", cfg, kits, _rng())
	assert_eq(p.liveries.size(), 1)
	var t := Quests.by_id(cfg, "q_neon_1")           # a rare kit
	Quests.complete(p, t, true, "", cfg, kits, _rng())
	assert_eq(p.owned_kits, ["1_sport"] as Array[String], "the Rare kit of the only car owned")
	assert_eq(Quests.complete(p, t, true, "", cfg, kits, _rng()).items.size(), 0)
	assert_eq(p.owned_kits.size(), 1)
	var again := Quests.complete(p, Quests.by_id(cfg, "q_taxi_1"), true, "", cfg, kits, _rng())
	assert_eq(p.kit_tokens, 1, "no Rare kit left: a token instead")
	assert_has(again.items, "1 Kit token")


func test_failed_attempts_pay_nothing_and_medals_keep_the_best() -> void:
	var p := Profile.new_game(1)
	var q := Quests.by_id(cfg, "q_driftking_1")
	var f := Quests.complete(p, q, false, "", cfg, kits, _rng())
	assert_eq(f.gold, 0)
	assert_eq(p.wallet.gold, 0)
	assert_false(p.quests.has("q_driftking_1"), "a failed attempt is not a clear")
	Quests.complete(p, q, true, "silver", cfg, kits, _rng())
	Quests.complete(p, q, true, "bronze", cfg, kits, _rng())
	assert_eq(p.quests["q_driftking_1"].best, "silver", "best medal is kept")
	Quests.complete(p, q, true, "gold", cfg, kits, _rng())
	assert_eq(p.quests["q_driftking_1"].best, "gold")
	assert_eq(p.roulette_tickets, 1, "ticket only on the first clear")


func test_quests_unlock_by_level_and_chapter_order() -> void:
	var p := Profile.new_game(1)
	var d1 := Quests.by_id(cfg, "q_delivery_1")
	var d2 := Quests.by_id(cfg, "q_delivery_2")
	var taxi := Quests.by_id(cfg, "q_taxi_1")
	assert_eq(Quests.availability(p, d1, cfg).reason, "level")
	assert_eq(Quests.availability(p, d1, cfg).need, 3)
	p.level = 3
	assert_true(Quests.availability(p, d1, cfg).ok)
	assert_eq(Quests.availability(p, d2, cfg).reason, "requires", "chapter order: clear the first quest first")
	p.level = 10
	assert_eq(Quests.availability(p, taxi, cfg).reason, "requires")
	Quests.complete(p, d1, true, "", cfg, kits, _rng())
	assert_true(Quests.availability(p, d2, cfg).ok)
	assert_true(Quests.availability(p, taxi, cfg).ok)
	var king_s := Quests.by_id(cfg, "q_king_S")
	assert_eq(Quests.availability(p, king_s, cfg).need, 40, "Tier Kings unlock with each tier gate")


func test_special_vehicles_are_not_career_cars_not_sold_and_not_upgradable() -> void:
	var specials: Array = JsonData.load_file("res://data/special_vehicles.json").vehicles
	assert_eq(specials.size(), 6, "Mochi, Fare, Ember, Pipsqueak, Hauler, Lumen")
	var roster_ids := {}
	for c: CarStats in CarDb.load_file("res://data/cars.json").roster:
		roster_ids[c.id] = true
	var p := Profile.new_game(1)
	p.wallet.grant(1000000, 1000, "t")
	p.level = 50
	var parts := JsonData.load_file("res://data/parts.json")
	var eco := JsonData.load_file("res://data/economy.json")
	for e: Dictionary in specials:
		assert_false(roster_ids.has(int(e.id)), "%s is not in the 69-car roster" % e.name)
		assert_gte(int(e.id), 101)
		var car := CarStats.from_entry(e)
		car.special = true
		assert_false(Quests.career_allowed(car), "%s cannot enter career events" % e.name)
		assert_eq(Economy.can_buy(p, car, "dd", eco).reason, "special", "not sold in the dealer")
		assert_eq(Economy.can_buy(p, car, "gold", eco).reason, "special")
		assert_false(PartsShop.can_buy(p, car, "engine", "budget", "dd", parts).ok, "no upgrades for special vehicles")
	var duel := Quests.by_id(cfg, "q_king_C")
	p.active_car = 1   # Tier F starter
	assert_false(Quests.vehicle_ok(p, duel).ok, "Tier King Duel needs a car of that tier")
	assert_true(Quests.career_allowed(CarDb.load_file("res://data/cars.json").roster[0]))


func test_quest_data_covers_the_seven_modes_and_rules_exist() -> void:
	var modes := {}
	var ids := {}
	for q: Dictionary in cfg.quests:
		assert_false(ids.has(q.id), "unique id")
		ids[q.id] = true
		modes[q.mode] = true
		for r: String in q.requires:
			assert_true(Quests.by_id(cfg, r).size() > 0, "%s requires an existing quest" % q.id)
		assert_true(cfg.chapters.has(str(int(q.chapter))))
		if q.mode == "tier_king_duel":
			assert_null(QuestRules.create(q.mode), "the duel is a race, not a rule script")
		else:
			assert_not_null(QuestRules.create(q.mode), "rule script for %s" % q.mode)
		if str(q.vehicle) != "active":
			var found := false
			for v: Dictionary in JsonData.load_file("res://data/special_vehicles.json").vehicles:
				found = found or v.key == q.vehicle
			assert_true(found, "%s uses a defined special vehicle" % q.id)
	for m in ["delivery_run", "taxi_rush", "cone_gymkhana", "drift_king_zones", "neon_night_run", "truck_drift", "tier_king_duel"]:
		assert_true(modes.has(m), "mode %s has a quest" % m)


func test_medal_bonus_is_paid_once_per_medal_level() -> void:
	var cfg: Dictionary = {"medal_rewards": {"bronze": {"dd": 100}, "silver": {"dd": 200}, "gold": {"dd": 400, "gold": 5}}}
	var q: Dictionary = {}
	assert_eq(Quests.medal_bonus("", "gold", q, cfg).dd, 700, "gold on the first try pays all three")
	assert_eq(Quests.medal_bonus("silver", "gold", q, cfg).dd, 400)
	assert_eq(Quests.medal_bonus("gold", "gold", q, cfg).dd, 0, "no double pay")
	assert_eq(Quests.medal_bonus("silver", "bronze", q, cfg).dd, 0)
	assert_eq(Quests.medal_bonus("", "silver", {"medal_rewards": {"silver": {"dd": 9}}}, cfg).dd, 9, "per-quest override")
