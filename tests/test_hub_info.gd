extends GutTest
## UI-13 hub rules: last event, next tier, badges, slide side. Pure logic.


func test_a_new_player_and_an_old_save_get_suburban_hilltop_loop() -> void:
	for saved: Dictionary in [{}, {"map": "suburban"}]:
		var e := HubInfo.last_event(saved)
		assert_eq([e.map, e.route], ["suburban", "hilltop_loop"])
	var old := Profile.from_dict(_save_without_last_event())
	assert_not_null(old, "a save without last_event loads")
	assert_eq(old.last_event, {})


func test_the_last_event_survives_a_save() -> void:
	var d := _save_without_last_event()
	d["last_event"] = {"map": "city", "route": "a", "tier": "D"}
	var p := Profile.from_dict(Profile.from_dict(d).to_dict())
	assert_eq(HubInfo.last_event(p.last_event), {"map": "city", "route": "a", "tier": "D"})


func test_next_tier_names_the_next_level_only_when_it_is_further_off() -> void:
	var tiers := {"order": ["F", "D", "C"], "unlock_level": {"F": 1, "D": 5, "C": 12}}
	assert_eq(HubInfo.next_tier(1, tiers), {"tier": "D", "level": 5})
	assert_eq(HubInfo.next_tier_text(4, tiers), "Tier D opens at level 5")
	assert_eq(HubInfo.next_tier_text(7, tiers), "Tier C opens at level 12. Next: level 8.")
	assert_eq(HubInfo.next_tier(12, tiers), {})
	assert_eq(HubInfo.next_tier_text(12, tiers), "All tiers open")


func test_badges_hide_at_zero_and_cap_at_nine_plus() -> void:
	assert_eq(HubInfo.badge_text(0), "")
	assert_eq(HubInfo.badge_text(9), "9")
	assert_eq(HubInfo.badge_text(10), "9+")
	var p := Profile.new()
	p.parts_packages = 2
	p.roulette_tickets = 1
	p.kit_tokens = 0
	assert_eq(HubInfo.shop_badge(p), 3)


func test_a_room_slides_in_from_the_side_of_its_tab() -> void:
	assert_eq(HubInfo.slide_side("race", "events"), 1)
	assert_eq(HubInfo.slide_side("shop", "race"), -1)


func test_the_roster_lists_owned_then_buyable_then_locked_by_tier() -> void:
	var p := Profile.new()
	p.level = 5
	p.licences.clear()
	var cars := [_car(1, "D", 9), _car(2, "D", 1), _car(3, "F", 1), _car(4, "F", 9)]
	p.owned.clear()
	p.owned.append(2)
	var ids: Array = HubInfo.roster_view(cars, p, ["F", "D"], false, "All", "All").map(func(c: CarStats) -> int: return c.id)
	assert_eq(ids, [2, 3, 4, 1])
	assert_eq(HubInfo.car_state(p, cars[1]), "owned")
	assert_eq(HubInfo.car_state(p, cars[2]), "buy")
	assert_eq(HubInfo.car_state(p, cars[3]), "locked")
	assert_eq(HubInfo.roster_view(cars, p, ["F", "D"], true, "All", "All").size(), 1, "owned only")
	assert_eq(HubInfo.roster_view(cars, p, ["F", "D"], false, "Electric", "All").size(), 0, "category filter")
	assert_eq(HubInfo.owned_count(cars, p), 1)


func test_the_whole_roster_is_listed() -> void:
	var all := HubInfo.roster_view(Config.roster, GameState.profile, Config.tiers.order, false, "All", "All")
	assert_eq(all.size(), Config.roster.size())


func test_the_next_car_is_the_cheapest_the_player_has_the_level_for() -> void:
	var p := Profile.new()
	p.level = 5
	p.owned.clear()
	p.owned.append(1)
	var cars := [_car(1, "F", 1), _car(2, "F", 1), _car(3, "F", 1), _car(4, "D", 9)]
	for i in cars.size():
		cars[i].price_dd = [100, 900, 500, 10][i]
	assert_eq(HubInfo.next_car(p, cars).id, 3, "not owned, level reached, cheapest")
	p.owned.append_array([2, 3])
	assert_null(HubInfo.next_car(p, cars))


func test_the_lowest_unbeaten_king_and_the_first_three_side_jobs() -> void:
	var p := Profile.new()
	p.level = 1
	var order: Array = Config.tiers.order
	assert_eq(HubInfo.next_king(p, Config.quests, order).tier, "F")
	p.quests["q_king_F"] = {"clears": 1}
	assert_eq(HubInfo.next_king(p, Config.quests, order).tier, "D")
	var jobs := HubInfo.side_jobs(p, Config.quests)
	assert_eq(jobs.size(), 3)
	for q: Dictionary in jobs:
		assert_ne(q.mode, "tier_king_duel")
	p.level = 3
	assert_true(Quests.availability(p, HubInfo.side_jobs(p, Config.quests)[0], Config.quests).ok, "startable first")


func test_the_driver_totals_come_from_the_save() -> void:
	var p := Profile.new()
	p.active_car = 1
	p.installed = {"1": {"engine": "budget", "brakes": "sport"}, "2": {"engine": "pro"}}
	p.first_wins = {"suburban:hilltop_loop": true, "suburban:pursuit": true}
	p.quests = {"q_king_F": {"clears": 2}, "q_taxi_1": {"clears": 1}, "q_taxi_2": {"clears": 0}}
	assert_eq(HubInfo.parts_fitted(p), 2)
	assert_eq(HubInfo.routes_won(p, {"suburban": {"routes": [{"id": "hilltop_loop"}, {"id": "other"}]}}), Vector2i(1, 2), "pursuit is not a route")
	assert_eq(HubInfo.kings(Config.quests).size(), 6)
	assert_eq(HubInfo.kings_beaten(p, Config.quests), 1)
	assert_eq(HubInfo.quests_cleared(p, Config.quests).x, 2)


func _car(id: int, tier: String, unlock: int) -> CarStats:
	var c := CarStats.new()
	c.id = id
	c.tier = tier
	c.unlock_level = unlock
	return c


func _save_without_last_event() -> Dictionary:
	var d := GameState.profile.to_dict().duplicate(true)
	d.erase("last_event")
	return d
