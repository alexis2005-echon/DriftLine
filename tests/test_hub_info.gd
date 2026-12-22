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
	assert_eq(HubInfo.slide_side("race", "shop"), -1)


func test_the_roster_lists_owned_then_buyable_then_locked_by_tier() -> void:
	var p := Profile.new()
	p.level = 5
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
