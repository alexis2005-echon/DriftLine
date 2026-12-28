extends GutTest
## GDM-23 PR requirements and loaners, GDM-24 pink slips, the x3 PR of parts and the rival PR cap.

var roster: Array
var parts: Dictionary
var quests: Dictionary
var order: Array


func before_all() -> void:
	roster = Config.roster
	parts = Config.parts
	quests = Config.quests
	order = Config.tiers.order


func _king(tier: String) -> Dictionary:
	return Quests.by_id(quests, "q_king_%s" % tier)


func _rng(s: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = s
	return r


func _set_of(tier: String) -> Dictionary:
	var out := {}
	for slot: String in parts.slots:
		out[slot] = tier
	return out


func test_a_full_part_set_moves_pr_enough_to_matter() -> void:
	var car: CarStats = Config.car(1)
	assert_eq(Parts.apply(car, _set_of("sport"), parts).pr_bonus, 24)
	assert_eq(Parts.apply(car, _set_of("pro"), parts).pr_bonus, 39)


func test_every_tier_can_reach_its_king_with_parts_and_has_a_loaner() -> void:
	var gap := int(quests.king_pr_gap)
	for tier: String in order:
		var boss := PrRules.boss(tier, roster, -1)
		var need := PrRules.king_need(tier, roster, -1, gap)
		assert_eq(need, boss.performance_rating - gap)
		var by_parts := roster.filter(func(c: CarStats) -> bool:
			return c.tier == tier and c.performance_rating < need and Parts.apply(c, _set_of("pro"), parts).total_rating() >= need)
		assert_gt(by_parts.size(), 0, "Tier %s: parts lift at least one car over the bar" % tier)
		var l := PrRules.loaner(tier, roster, gap)
		assert_ne(l.id, boss.id)
		assert_gte(l.performance_rating, need, "Tier %s loaner" % tier)
		assert_eq(l.tier, tier)


func test_a_weak_car_is_refused_and_offered_the_loaner() -> void:
	var p := Profile.new_game(1)
	var v := Quests.vehicle_ok(p, _king("F"))
	assert_false(v.ok)
	assert_eq([v.need_pr, v.have_pr], [120, 115])
	assert_eq(v.loaner.display_name, "Precinct")
	assert_eq(v.loaner.turbo_tier, 2, "a loaner has a Sport Turbo")
	assert_false(Quests.vehicle_ok(p, _king("D")).ok, "another tier")
	var kit: CarStats = roster.filter(func(c: CarStats) -> bool: return c.display_name == "Blackjack")[0]   # PR 115
	p.owned.append(kit.id)
	p.active_car = kit.id
	assert_false(Quests.vehicle_ok(p, _king("F")).ok)
	p.installed[str(kit.id)] = _set_of("sport")
	assert_true(Quests.vehicle_ok(p, _king("F")).ok, "115 + the Sport set passes 120")


func test_tier_events_ask_for_the_weakest_stock_car_of_the_tier() -> void:
	assert_eq(PrRules.tier_need("F", roster), 115, "the starter may always race")
	assert_eq(PrRules.tier_need("D", roster), 215)
	for c: CarStats in roster:
		assert_gte(c.performance_rating, PrRules.tier_need(c.tier, roster), "every car may race in its own tier")


func test_no_rival_is_far_above_the_player() -> void:
	var cap := int(Config.modes.rival_pr_cap)
	for me: CarStats in roster:
		var pool := roster.filter(func(c: CarStats) -> bool: return c.tier == me.tier and c.id != me.id)
		var ids := Matchmaking.pick(pool, me.performance_rating, 5, cap)
		assert_eq(ids.size(), 5)
		for id in ids:
			assert_lte(Config.car(id).performance_rating, me.performance_rating + cap, "%s meets %s" % [me.display_name, Config.car(id).display_name])
	var lone := Matchmaking.pick(roster.filter(func(c: CarStats) -> bool: return c.id == 6), 115, 3, cap)
	assert_eq(lone, [6, 6, 6] as Array[int], "with nobody fair the closest car still races")


func test_three_different_unowned_cars_of_the_next_tier() -> void:
	for tier: String in order:
		var p := Profile.new_game(1)
		var d := PinkSlips.deal(p, _king(tier), roster, order, parts.slots, _rng(3))
		assert_eq(d.options.size(), 3)
		var cars := {}
		var slots := {}
		for o: Dictionary in d.options:
			cars[o.car] = true
			slots[o.slot] = true
			assert_eq(Config.car(int(o.car)).tier, PinkSlips.slip_tier(tier, order))
			assert_false(p.is_owned(int(o.car)))
		assert_eq([cars.size(), slots.size()], [3, 3])
	assert_eq(PinkSlips.slip_tier("F", order), "D")
	assert_eq(PinkSlips.slip_tier("S", order), "S")



func test_a_nearly_full_garage_still_gets_what_is_left() -> void:
	var p := Profile.new_game(1)
	for c: CarStats in roster:
		if c.tier == "D" and c.id != 9 or c.tier == "F":
			p.owned.append(c.id)
	assert_eq(PinkSlips.deal(p, _king("F"), roster, order, parts.slots, _rng(1)).options.size(), 1)
	p.owned.append(9)
	assert_true(PinkSlips.deal(p, _king("F"), roster, order, parts.slots, _rng(1)).is_empty())


func test_the_picked_car_comes_with_its_part_and_early_sport_parts() -> void:
	var p := Profile.new_game(1)
	p.pink_slip = {"quest": "q_king_F", "tier": "D", "options": [{"car": 7, "slot": "turbo"}, {"car": 10, "slot": "engine"}, {"car": 11, "slot": "brakes"}]}
	p = Profile.from_dict(JSON.parse_string(JSON.stringify(p.to_dict())))   # the game was closed before the pick
	assert_eq(p.pink_slip.options.size(), 3, "the same slips wait")
	assert_eq(int(PinkSlips.take(p, 1).car), 10)
	assert_true(p.is_owned(10))
	assert_false(p.is_owned(7))
	assert_eq(PartsShop.installed_tier(p, 10, "engine"), "sport")
	assert_true(p.pink_slip.is_empty())
	assert_true(PinkSlips.take(p, 0).is_empty(), "one pick only")
	p.wallet.grant(100000, 0, "t")
	assert_true(PartsShop.can_buy(p, Config.car(10), "brakes", "sport", "dd", parts).ok, "Sport parts at level 1 on this car")
	assert_eq(PartsShop.can_buy(p, Config.car(1), "brakes", "sport", "dd", parts).reason, "level", "not on the others")
	assert_eq(PartsShop.can_buy(p, Config.car(10), "brakes", "pro", "dd", parts).reason, "level")
	p = Profile.from_dict(JSON.parse_string(JSON.stringify(p.to_dict())))
	assert_true(p.sport_cars.has(10))


func test_a_king_gives_his_slips_once_and_the_screen_hands_over_one_car() -> void:
	var path := GameState.save_path
	var was := GameState.profile
	GameState.save_path = "user://test_pink.json"
	GameState.profile = Profile.new_game(1)
	var r := GameState.complete_quest(_king("F"), true, "", 0)
	assert_true(str(r.items).contains("Pink slip"))
	assert_eq(r.gold, 10)
	assert_eq(GameState.profile.pink_slip.options.size(), 3)
	var s := PinkSlipScreen.new()
	add_child_autofree(s)
	await wait_physics_frames(3)
	watch_signals(s)
	for c in s._cards:
		assert_false(c.face_up, "face down until one is tapped")
	var want := int(s._options[2].car)
	s._cards[2].pressed.emit()
	s._cards[0].pressed.emit()
	assert_eq(GameState.profile.owned, [1, want] as Array[int], "only the first tap counts")
	assert_true(s._cards[0].face_up and s._cards[2].mine)
	(s.find_child("Drive", true, false) as Button).pressed.emit()
	assert_eq(GameState.profile.active_car, want)
	assert_signal_emitted(s, "done")
	GameState.complete_quest(_king("F"), true, "", 0)
	assert_true(GameState.profile.pink_slip.is_empty(), "a replay gives none")
	DirAccess.remove_absolute(GameState.save_path)
	GameState.save_path = path
	GameState.profile = was
