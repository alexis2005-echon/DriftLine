extends GutTest
## GDM-11 wallet, GDM-14 XP/level, GDM-12 tier gates, GDM-13 dealer rules. Pure logic only.

var cfg: Dictionary
var tiers: Dictionary
var roster: Array[CarStats]


func before_all() -> void:
	cfg = JsonData.load_file("res://data/economy.json")
	var db := CarDb.load_file("res://data/cars.json")
	tiers = db.tiers
	roster = db.roster


func _car(id: int) -> CarStats:
	for c in roster:
		if c.id == id:
			return c
	return null


func _first_of_tier(tier: String) -> CarStats:
	for c in roster:
		if c.tier == tier and not c.starter:
			return c
	return null


func test_wallet_never_negative_and_logs_every_change() -> void:
	var w := Wallet.new()
	assert_false(w.spend("dd", 1, "x"), "cannot spend from an empty wallet")
	assert_false(w.add("dd", -5, "x"), "negative add rejected")
	w.grant(100, 5, "reward")
	assert_eq(w.dd, 100)
	assert_eq(w.gold, 5)
	assert_false(w.spend("dd", 101, "too much"))
	assert_eq(w.dd, 100, "failed spend changes nothing")
	assert_eq(w.shortfall("dd", 130), 30)
	assert_true(w.spend("gold", 5, "buy"))
	assert_eq(w.gold, 0)
	assert_eq(w.ledger.size(), 3, "grant of two currencies + one spend are logged")
	assert_eq(w.ledger[2].amount, -5)


func test_level_up_from_xp_with_rewards_and_cap() -> void:
	var p := Profile.new_game(1)
	assert_eq(Economy.xp_to_next(1, cfg), 300)
	var ups := Economy.add_xp(p, 299, cfg)
	assert_eq(p.level, 1)
	assert_eq(ups.size(), 0)
	ups = Economy.add_xp(p, 1, cfg)
	assert_eq(p.level, 2)
	assert_eq(p.xp, 0)
	assert_eq(ups[0].dd, int(cfg.level_rewards.dd_base) + 2 * int(cfg.level_rewards.dd_per_level))
	assert_eq(p.parts_packages, 1)
	assert_eq(p.wallet.gold, 0, "no Gold before the 5-level milestone")
	Economy.add_xp(p, 5000, cfg)   # 300 x (1 + 2.55 + 4.4 + 6.5) = ~4,340 XP reaches level 5
	assert_gte(p.level, 5)
	assert_gte(p.wallet.gold, 50, "level 5 milestone: +50 Gold")
	assert_gte(p.roulette_tickets, 1)
	Economy.add_xp(p, 100000000, cfg)
	assert_eq(p.level, 50, "level cap")
	assert_eq(p.xp, 0)


func test_tier_unlock_by_level_and_tier_c_purchasable_at_12() -> void:
	assert_false(Economy.tier_unlocked(4, "D", tiers))
	assert_true(Economy.tier_unlocked(5, "D", tiers))
	assert_eq(Economy.highest_unlocked_tier(11, tiers), "D")
	assert_eq(Economy.highest_unlocked_tier(12, tiers), "C")
	assert_eq(Economy.highest_unlocked_tier(40, tiers), "S")
	var c := _first_of_tier("C")
	var p := Profile.new_game(1)
	p.wallet.add("dd", 10000000, "test")
	p.level = 11
	assert_eq(Economy.can_buy(p, c, "dd", cfg).reason, "level")
	p.level = 12
	assert_true(Economy.can_buy(p, c, "dd", cfg).ok, "Lv 12: Tier C cars become purchasable")


func test_purchase_rules_dd_gold_level_gate_funds_and_owned() -> void:
	var p := Profile.new_game(1)
	var d := _first_of_tier("D")
	p.wallet.grant(d.price_dd + 100, 0, "test")
	assert_eq(Economy.buy(p, d, "dd", cfg).reason, "level", "DD path needs the level gate")
	assert_eq(p.wallet.dd, d.price_dd + 100, "blocked purchase costs nothing")
	p.level = 5
	var f := _first_of_tier("F")
	var short := Economy.buy(p, f, "gold", cfg)
	assert_eq(short.reason, "funds")
	assert_eq(short.need, f.price_gold, "need X more hint")
	var r := Economy.buy(p, d, "dd", cfg)
	assert_true(r.ok)
	assert_eq(p.wallet.dd, 100)
	assert_true(p.is_owned(d.id))
	assert_eq(Economy.buy(p, d, "dd", cfg).reason, "owned")
	# Gold skips the level gate (GDM-13 / CAR-02)
	p.level = 1
	var c := _first_of_tier("C")
	p.wallet.grant(0, c.price_gold, "test")
	assert_true(Economy.buy(p, c, "gold", cfg).ok)
	assert_eq(p.wallet.gold, 0)
	assert_false(Economy.set_active(p, 99), "cannot activate a car you do not own")
	assert_true(Economy.set_active(p, c.id))


func test_first_win_once_daily_reward_and_race_payout() -> void:
	var p := Profile.new_game(1)
	var ev := {"mode": "circuit", "track": "circuit_loop", "tier": "F", "place": 1, "points": 3000.0}
	var a := Economy.race_award(p, ev, cfg)
	var div: float = cfg.drift_dd_divisor.F
	assert_eq(a.place_dd, 440)
	assert_eq(a.drift_dd, roundi(3000.0 / div), "drift bonus = points / tier divisor")
	assert_eq(a.first_win_dd, roundi(440.0 * float(cfg.first_win_purse_mult)), "first win on a track: purse x multiplier")
	assert_gt(a.first_win_dd, 0)
	assert_eq(Economy.race_award(p, ev, cfg).first_win_dd, 0, "only once per track")
	var lose := Economy.race_award(p, {"mode": "circuit", "track": "other", "tier": "F", "place": 4, "points": 0.0}, cfg)
	assert_eq(lose.place_dd, 132)
	assert_eq(lose.first_win_dd, 0)
	var d1 := Economy.claim_daily(p, 100, cfg)
	assert_true(d1.claimed)
	assert_false(Economy.claim_daily(p, 100, cfg).claimed, "once per day")
	assert_eq(Economy.claim_daily(p, 101, cfg).streak, 2)
	assert_eq(Economy.claim_daily(p, 105, cfg).streak, 1, "a missed day resets the streak")


func test_drift_bonus_is_about_a_quarter_of_the_purse_in_every_tier_and_capped() -> void:
	for tier: String in cfg.purse_dd:
		var purse := float(cfg.purse_dd[tier])
		var typical := float(cfg.sim.drift_points_per_race[tier])
		var p := Profile.new_game(1)
		var a := Economy.race_award(p, {"mode": "circuit", "tier": tier, "place": 2, "points": typical}, cfg)
		assert_between(a.drift_dd / purse, 0.23, 0.27, "%s: a typical score" % tier)
		var b := Economy.race_award(p, {"mode": "circuit", "tier": tier, "place": 2, "points": typical * 20.0}, cfg)
		assert_eq(b.drift_dd, roundi(purse * 0.5), "%s: capped at half the purse" % tier)
