extends GutTest
## UI-21: the Shop. Four tabs, one car stage, kits tried on before buying, and Gold never spent without being asked.

const SAVE := "user://test_shop.json"

var _path: String
var _profile: Profile


func before_each() -> void:
	_path = GameState.save_path
	_profile = GameState.profile
	GameState.save_path = SAVE
	GameState.profile = Profile.new_game(1)


func after_each() -> void:
	if ConfirmPrompt.current != null:
		ConfirmPrompt.current.close(false)
	GameState.save_path = _path
	GameState.profile = _profile
	DirAccess.remove_absolute(SAVE)


func _shop(tab: String) -> ShopScreen:
	var s := ShopScreen.new()
	s.start_tab = tab
	add_child_autofree(s)
	await wait_process_frames(3)
	return s


func _btn(s: ShopScreen, name_: String) -> Button:
	var found := s.find_children(name_, "Button", true, false)
	return null if found.is_empty() else found[-1] as Button   # a rebuilt list leaves the old one until the frame ends


func _press(s: ShopScreen, name_: String) -> void:
	var b := _btn(s, name_)
	assert_not_null(b, name_)
	if b != null:
		b.pressed.emit()
	await get_tree().process_frame   # the confirm prompt pauses the tree, which stops GUT's own waits
	await get_tree().process_frame


func _text(root: Node) -> String:
	var out := ""
	for n: Node in root.find_children("*", "Control", true, false):
		if n is Label or n is Button:
			out += str(n.get("text")) + "\n"
	return out


func test_there_are_four_tabs_and_the_old_ids_still_open() -> void:
	assert_eq(ShopScreen.TAB_IDS, ["parts", "kits", "paint", "roulette"])
	for pair: Array in [["upgrades", "parts"], ["customize", "kits"], ["paint", "paint"], ["", "parts"]]:
		var s := await _shop(pair[0])
		assert_eq(s._tab, pair[1], "start_tab '%s'" % pair[0])


func test_the_car_stage_stands_above_the_list_except_on_roulette() -> void:
	for tab: String in ["parts", "kits", "paint"]:
		var s := await _shop(tab)
		assert_true(s._stage.is_visible_in_tree(), tab)
		assert_between(s._stage.size.y / s.get_viewport().get_visible_rect().size.y, 0.25, 0.4, "about a third of the screen: " + tab)
		var p := s._stage.get_parent()
		while p != null:
			assert_false(p is ScrollContainer, "the stage does not scroll away")
			p = p.get_parent()
	var r := await _shop("roulette")
	assert_false(r._stage.visible)


func test_the_stage_arrows_switch_between_owned_cars() -> void:
	GameState.profile.owned.append(2)
	var s := await _shop("parts")
	assert_eq(s._stage.car_id, 1)
	await _press(s, "NextCar")
	assert_eq(s._stage.car_id, 2)
	await _press(s, "PrevCar")
	assert_eq(s._stage.car_id, 1)


func test_tapping_a_kit_tries_it_on_without_buying() -> void:
	GameState.profile.wallet.dd = 100000
	var s := await _shop("kits")
	await _press(s, "Kit_track_spoiler" if s._slot == "spoiler" else "Slot_spoiler")
	await _press(s, "Kit_track_spoiler")
	assert_eq(str((s._stage.kits.get("spoiler", {}) as Dictionary).get("id", "")), "track_spoiler", "on the car")
	assert_eq(GameState.profile.owned_kits.size(), 0, "not bought")
	assert_eq(GameState.profile.wallet.dd, 100000)
	assert_not_null(_btn(s, "BuyKitDD"))
	assert_not_null(_btn(s, "BuyKitGold"))
	await _press(s, "BuyKitDD")
	assert_has(GameState.profile.owned_kits, "track_spoiler")
	await _press(s, "EquipKit")
	assert_eq(str(KitShop.equipped_on(GameState.profile, 1).get("spoiler", "")), "track_spoiler")
	assert_eq(str((s._stage.kits.spoiler as Dictionary).id), "track_spoiler", "the fitted kit shows on the car")
	await _press(s, "RemoveKit")
	assert_false(KitShop.equipped_on(GameState.profile, 1).has("spoiler"))


func test_a_kit_is_never_bought_with_gold_without_being_asked() -> void:
	GameState.profile.wallet.dd = 0
	GameState.profile.wallet.gold = 500
	var s := await _shop("kits")
	await _press(s, "Slot_spoiler")
	await _press(s, "Kit_track_spoiler")
	var dd := _btn(s, "BuyKitDD")
	assert_true(dd.disabled, "not enough Drift Dollars")
	assert_string_contains(dd.text, "more")
	assert_string_contains(_btn(s, "BuyKitGold").text, "Gold")
	await _press(s, "BuyKitGold")
	assert_not_null(ConfirmPrompt.current, "asks first")
	assert_eq(GameState.profile.wallet.gold, 500)
	ConfirmPrompt.current.close(false)
	await get_tree().process_frame
	assert_eq(GameState.profile.owned_kits.size(), 0)
	await _press(s, "BuyKitGold")
	ConfirmPrompt.current.close(true)
	await get_tree().process_frame
	assert_has(GameState.profile.owned_kits, "track_spoiler")
	assert_lt(GameState.profile.wallet.gold, 500)


func test_a_part_offers_both_prices_and_says_what_is_missing() -> void:
	GameState.profile.wallet.dd = 10
	GameState.profile.wallet.gold = 500
	var s := await _shop("parts")
	var dd := _btn(s, "Buy_engine_dd")
	assert_true(dd.disabled)
	assert_string_contains(dd.text, "240 more", "250 to pay, 10 in the wallet")
	await _press(s, "Buy_engine_gold")
	assert_not_null(ConfirmPrompt.current)
	assert_eq(PartsShop.installed_tier(GameState.profile, 1, "engine"), "")
	ConfirmPrompt.current.close(true)
	await get_tree().process_frame
	assert_eq(PartsShop.installed_tier(GameState.profile, 1, "engine"), "budget")


func test_a_part_row_shows_the_change_and_fits_an_owned_token() -> void:
	GameState.profile.part_tokens.append({"part": "tires", "tier": "sport"})
	var s := await _shop("parts")
	var row := s.find_child("Part_engine", true, false)
	assert_not_null(row)
	var text := _text(row)
	assert_string_contains(text, "Acceleration")
	assert_string_contains(text, "PR")
	assert_string_contains(text, "→")
	assert_null(s.find_child("Part_engine", true, false).find_child("Fit_*", true, false), "no engine token owned")
	await _press(s, "Fit_tires_0")
	assert_eq(PartsShop.installed_tier(GameState.profile, 1, "tires"), "sport")
	await _press(s, "Remove_tires")
	assert_eq(PartsShop.installed_tier(GameState.profile, 1, "tires"), "")
	assert_eq(GameState.profile.part_tokens.size(), 1, "back in the inventory")


func test_reset_to_stock_asks_first() -> void:
	GameState.profile.owned_kits.append("track_spoiler")
	GameState.equip_kit(1, "track_spoiler")
	var s := await _shop("kits")
	await _press(s, "ResetStock")
	assert_not_null(ConfirmPrompt.current)
	assert_true(KitShop.equipped_on(GameState.profile, 1).has("spoiler"), "nothing removed yet")
	ConfirmPrompt.current.close(true)
	await get_tree().process_frame
	assert_false(KitShop.equipped_on(GameState.profile, 1).has("spoiler"))


func test_the_matching_set_line_counts_what_is_missing() -> void:
	for id in ["street_spoiler", "street_neon"]:
		GameState.profile.owned_kits.append(id)
		GameState.equip_kit(1, id)
	var s := await _shop("kits")
	assert_string_contains(_text(s), "1 more")


func test_paint_stripe_and_badge_are_choices_that_show_at_once() -> void:
	var s := await _shop("paint")
	await _press(s, "Swatch_red")
	assert_eq(str(GameState.profile.paint["1"].color), "red")
	await _press(s, "Stripe_1")
	assert_eq(int(GameState.profile.paint["1"].stripe), 1)
	await _press(s, "Badge_2")
	assert_eq(int(GameState.profile.paint["1"].badge), 2)


func test_an_earned_livery_is_a_swatch() -> void:
	GameState.profile.liveries.append("king_F")
	var s := await _shop("paint")
	assert_not_null(_btn(s, "Swatch_livery_king_F"))


func test_a_gold_spin_asks_first() -> void:
	GameState.profile.wallet.gold = 500
	GameState.profile.roulette_tickets = 0
	var s := await _shop("roulette")
	await _press(s, "Spin")
	assert_not_null(ConfirmPrompt.current)
	assert_eq(GameState.profile.wallet.gold, 500)
	assert_eq(GameState.profile.spins, 0)


func test_the_stage_turns_to_the_end_of_the_car_the_kit_slot_is_on() -> void:
	var s := await _shop("kits")
	var front: float = s._stage._root.rotation.y
	assert_lt(cos(front), 0.0, "the nose (-Z) faces the camera for a front bumper")
	await _press(s, "Slot_spoiler")
	assert_almost_eq(absf(angle_difference(front, s._stage._root.rotation.y)), PI, 0.01, "a spoiler is seen from behind")
