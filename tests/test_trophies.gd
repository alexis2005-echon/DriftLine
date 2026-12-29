extends GutTest
## GDM-17 trophies: data, one payment, the Driver Rank and what it opens.


func _grant(p: Profile) -> Dictionary:
	return Trophies.grant(p, 1798000000, Config.economy, Config.tiers)


func test_the_list_is_sound() -> void:
	var ids := {}
	var sum := 0
	var p := Profile.new_game(1)
	for t: Dictionary in Trophies.config().trophies:
		assert_false(ids.has(t.id), "%s twice" % t.id)
		ids[t.id] = true
		sum += int(Trophies.config().tiers[t.tier].points)
		assert_gte(StatReader.value(p, t.stat), 0.0, "%s reads %s" % [t.id, t.stat])
		assert_true(p.stats.size() > 0 and t.op in [">=", "<="])
	assert_gte(sum, 1400, "the top rank is reachable without a network")
	assert_eq(int(Trophies.by_id("quests_all").target), (Config.quests.quests as Array).size())


func test_a_trophy_pays_once_at_the_open_tier() -> void:
	var p := Profile.new_game(1)
	p.licences.append("D")
	Stats.apply(p.stats, RaceResult.make({"place": 1, "field": 4, "clean": true, "tier": "D", "route": "x:y", "win_gap_s": 3.0}))
	var r := _grant(p)
	assert_eq(r.ids, ["win_1", "clean_1"])
	var paid := int(Config.economy.purse_dd.D)   # two bronzes, half a D purse each
	assert_eq([p.wallet.dd, p.wallet.gold], [paid, 10], "two bronzes at half a purse and 5 Gold")
	assert_eq(_grant(p).ids, [], "never again")
	assert_eq(p.wallet.dd, paid)


func test_an_old_save_with_many_cars_is_paid_in_one_go() -> void:
	var p := Profile.new_game(1)
	for c: CarStats in Config.roster.slice(0, 20):
		if not p.owned.has(c.id):
			p.owned.append(c.id)
	assert_true(_grant(p).ids.has("own_5") and p.trophies.has("own_20"))
	assert_false(p.trophies.has("own_69"))


func test_low_spill_needs_a_delivery_and_a_double_condition_needs_both() -> void:
	var p := Profile.new_game(1)
	assert_false(Trophies.met(p, Trophies.by_id("no_spill")))
	p.stats.quest.best_spill = 8
	assert_true(Trophies.met(p, Trophies.by_id("no_spill")))
	for ch: Dictionary in Campaign.config().chapters.slice(0, 5):
		for e: Dictionary in ch.events:
			p.campaign.stars[e.id] = 7
	assert_eq(StatReader.value(p, "campaign.stars"), 165.0)
	assert_false(Trophies.met(p, Trophies.by_id("line_reunited")), "stars enough but five plates")
	p.campaign.stars["6-K"] = 1
	assert_true(Trophies.met(p, Trophies.by_id("line_reunited")))


func test_the_rank_pays_and_opens_a_look() -> void:
	var p := Profile.new_game(1)
	assert_eq([Trophies.rank_of(0), Trophies.rank_of(130), Trophies.rank_of(1400)], [1, 3, 10])
	var cfg := JsonData.load_file("res://data/paint.json")
	Paint.set_smoke(p, 1, 1, cfg)
	assert_null(Paint.smoke_for(p, 1, cfg), "Rank 3 look on Rank 1")
	for t: Dictionary in Trophies.config().trophies.slice(0, 6):   # the six plates: 190 points
		p.trophies[t.id] = 1
	assert_eq(Trophies.rank(p), 3)
	assert_not_null(Paint.smoke_for(p, 1, cfg))


func test_the_cabinet_builds_fast() -> void:
	var p := GameState.profile
	GameState.profile = Profile.new_game(1)
	var rows := 0
	for view in TrophyCabinet.views().filter(func(v: String) -> bool: return v != TrophyCabinet.NEAR):
		var t0 := Time.get_ticks_msec()
		var c := TrophyCabinet.new(view)
		add_child_autofree(c)
		assert_lt(Time.get_ticks_msec() - t0, 200, view)
		rows += c.find_children("Trophy_*", "PanelContainer", true, false).size()
	assert_eq(rows, (Trophies.config().trophies as Array).size(), "every trophy is on one tab")
	GameState.profile = p
