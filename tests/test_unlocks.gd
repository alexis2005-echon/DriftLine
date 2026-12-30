extends GutTest
## The level and story gate for looks and parts (data/unlocks.json).


func after_each() -> void:
	UnlockAll.forced = false


func _player(level: int, cleared: Array = []) -> Profile:
	var p := Profile.new_game(1)
	p.level = level
	for id: String in cleared:
		p.campaign.stars[id] = Campaign.CLEARED
	p.wallet.add("dd", 10000000, "test")
	p.wallet.add("gold", 100000, "test")
	return p


func test_a_level_only_rule() -> void:
	assert_eq(Unlocks.state(_player(2), "rim", "Five"), {"open": false, "text": "Reach Lv 3"})
	assert_eq(Unlocks.state(_player(3), "rim", "Five"), {"open": true, "text": ""})
	assert_true(Unlocks.state(_player(1), "part", "budget").open)
	assert_true(Unlocks.state(_player(1), "part", "wizard").open, "no rule: from the roulette only")


func test_a_story_only_rule() -> void:
	var r := {"level": 1, "story": "3-5"}
	assert_eq(Unlocks.judge(_player(1), r).text, "Clear 3-5")
	assert_true(Unlocks.judge(_player(1, ["3-5"]), r).open)
	assert_eq(Unlocks.judge(_player(1), {"level": 1, "story": "king:D"}).text, "Beat the Tier D King")
	assert_true(Unlocks.judge(_player(1, ["2-K"]), {"level": 1, "story": "king:D"}).open)


func test_both_parts_must_be_met() -> void:
	assert_eq(Unlocks.state(_player(1), "part", "sport").text, "Reach Lv 8 and clear 1-5")
	assert_eq(Unlocks.state(_player(8), "part", "sport").text, "Clear 1-5")
	assert_eq(Unlocks.state(_player(7, ["1-5"]), "part", "sport").text, "Reach Lv 8")
	assert_true(Unlocks.state(_player(8, ["1-5"]), "part", "sport").open)


func test_kit_rules_follow_the_cars_tier() -> void:
	assert_eq(Unlocks.rule("kit", "minimal", "D"), {"level": 5, "story": ""})
	assert_eq(Unlocks.rule("kit", "sport", "C"), {"level": 14, "story": "3-5"})
	assert_eq(Unlocks.rule("kit", "widebody", "S"), {"level": 35, "story": "king:S"})


func test_part_levels_match_the_part_data() -> void:
	for tier: String in ["budget", "sport", "pro"]:
		assert_eq(int(Unlocks.rule("part", tier).level), Parts.shop_level(tier, Config.parts), tier)


func test_every_rule_names_a_real_item_and_event() -> void:
	var cfg := Unlocks.config()
	var names := {"rim": WheelStyle.config().rims.map(func(r: Dictionary) -> String: return r.name),
		"rim_color": WheelStyle.config().colors.map(func(r: Dictionary) -> String: return r.name),
		"stripe": JsonData.load_file("res://data/paint.json").stripes.map(func(r: Dictionary) -> String: return r.id),
		"decal": CarDecals.data().decals.map(func(r: Dictionary) -> String: return r.id)}
	for kind: String in names:
		for key: String in cfg[kind]:
			assert_has(names[kind], key, "%s %s" % [kind, key])
	for d: Dictionary in CarDecals.data().decals:
		assert_eq(cfg.decal.has(str(d.id)), int(d.price) > 0, "paid decals only: %s" % d.id)
	for kind: String in ["part", "kit", "rim", "rim_color", "stripe", "decal"]:
		for key: String in cfg[kind]:
			for tier: String in Config.tiers.order:
				var story := str(Unlocks.rule(kind, key, tier).story)
				if story != "":
					assert_false(Campaign.event(Unlocks.event_of(story)).is_empty(), "%s %s: %s" % [kind, key, story])


func test_gold_never_skips_a_rule() -> void:
	var p := _player(1)
	var car := Config.car(1)
	assert_eq(PartsShop.can_buy(p, car, "engine", "sport", "gold", Config.parts).reason, "level")
	assert_eq(KitShop.buy(p, Config.kits_by_id["1_widebody"], car.tier, "gold", Config.style, Config.tiers).reason, "locked")
	assert_false(DecalSet.buy(p, "km100").ok)
	assert_false(Paint.set_rim(p, 1, 6, 0))
	assert_eq(p.wallet.gold, 100000, "nothing was paid")
	assert_eq(PartsShop.can_buy(_player(8), car, "engine", "sport", "gold", Config.parts).reason, "story")


func test_won_early_waits_in_the_inventory() -> void:
	var p := _player(1)
	p.part_tokens.append({"part": "engine", "tier": "pro"})
	var r := PartsShop.install_token(p, 1, 0, Config.parts)
	assert_eq([r.ok, r.text, p.part_tokens.size()], [false, "Reach Lv 18 and beat the Tier D King", 1])
	p.owned_kits.append("1_sport")
	assert_false(KitShop.equip(p, 1, Config.kits_by_id["1_sport"]))
	p.level = 3
	p.campaign.stars["1-5"] = Campaign.CLEARED
	assert_true(KitShop.equip(p, 1, Config.kits_by_id["1_sport"]))


func test_a_pink_slip_car_still_takes_sport_parts_at_once() -> void:
	var p := _player(1)
	p.sport_cars.append(1)
	assert_eq(PartsShop.part_lock(p, 1, "engine", "sport"), "")
	assert_ne(PartsShop.part_lock(p, 1, "engine", "pro"), "")


func test_an_older_save_keeps_what_it_has() -> void:
	var p := _player(1)
	p.installed = {"1": {"engine": "pro"}}
	p.part_tokens.append({"part": "brakes", "tier": "sport"})
	p.spare_tyres.append({"type": "drift", "quality": "pro", "wear": 0.0})
	p.owned_kits.append("1_widebody")
	p.equipped = {"1": "1_widebody"}
	p.paint = {"1": {"rim": 6, "rim_color": 2, "stripe": 3}}
	p.owned_decals.append("km100")
	var d: Dictionary = JSON.parse_string(JSON.stringify(p.to_dict()))
	d.erase("opened")
	var q := Profile.from_dict(SaveSystem.migrate(d, 15))
	for key: String in ["part:pro:engine", "part:sport:brakes", "part:pro:tyres", "kit:widebody:1_widebody", "rim:Block",
			"rim_color:Gold", "stripe:cyan", "decal:km100"]:
		assert_has(q.opened, key)
	assert_eq(PartsShop.part_lock(q, 1, "engine", "pro"), "")
	assert_ne(PartsShop.part_lock(q, 1, "suspension", "pro"), "", "only what it had")
	assert_true(KitShop.equip(q, 1, Config.kits_by_id["1_widebody"]))
	assert_true(Paint.set_rim(q, 1, 0, 0))
	assert_true(Paint.set_rim(q, 1, 6, 2), "back on")
	assert_eq([q.installed["1"].engine, q.equipped["1"], q.owned_kits], ["pro", "1_widebody", ["1_widebody"]], "nothing removed")
	assert_eq(Profile.from_dict(JSON.parse_string(JSON.stringify(q.to_dict()))).opened, q.opened)


func test_the_unlock_all_build_opens_everything() -> void:
	UnlockAll.forced = true
	assert_true(Unlocks.state(_player(1), "kit", "widebody", "S").open)
	assert_true(Paint.set_rim(_player(1), 1, 6, 2))


func test_a_race_names_what_it_opened_once_per_type() -> void:
	var p := _player(7)
	var before := Unlocks.snapshot(p)
	p.level = 8
	p.campaign.stars["1-5"] = Campaign.CLEARED
	p.campaign.stars["1-K"] = Campaign.CLEARED
	var news := Unlocks.news(before, p)
	assert_has(news, "New: Sport parts and tyres")
	assert_has(news, "New: Cyan, Pink, Yellow stripes")
	assert_has(news, "New: Sport kits for Tier F")
	assert_eq(Unlocks.news(Unlocks.snapshot(p), p), [] as Array[String])


## A story or King PR bar never needs a shop part that this event, or a later one, opens. Level can always be raised by
## racing again; story progress cannot. If this fails, loosen the rule, not the bar.
func test_no_story_bar_needs_a_part_opened_by_the_same_or_a_later_event() -> void:
	var order: Array[String] = []
	for ch: Dictionary in Campaign.config().chapters:
		for e: Dictionary in ch.events:
			order.append(str(e.id))
	var checked := 0
	for i in order.size():
		var e := Campaign.event(order[i])
		if not e.has("pr"):
			continue
		for car: CarStats in Config.roster:
			if car.tier != str(Campaign.chapter(e.id).tier):
				continue
			var need := Campaign.need_pr(e, car.id)
			if car.total_rating() >= need:
				continue
			for tier: String in ["budget", "sport", "pro"]:
				var fitted := {}
				for slot: String in Config.parts.slots:
					fitted[slot] = tier
				if Parts.apply(car, fitted, Config.parts).total_rating() < need:
					continue
				var story := str(Unlocks.rule("part", tier).story)
				checked += 1
				if story != "":
					assert_lt(order.find(Unlocks.event_of(story)), i, "%s car %d needs %s parts for PR %d" % [e.id, car.id, tier, need])
				break
	assert_gt(checked, 0)
