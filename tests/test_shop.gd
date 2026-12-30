extends GutTest
## UI-21: the Shop. Its tabs, one car stage, kits tried on before buying, and Gold never spent without being asked.

const SAVE := "user://test_shop.json"

var _path: String
var _profile: Profile


func before_each() -> void:
	_path = GameState.save_path
	_profile = GameState.profile
	GameState.save_path = SAVE
	GameState.profile = Profile.new_game(1)
	GameState.profile.level = 3   # the Tier F looks and Budget parts are open; 1-5 opens the story half of Sport
	GameState.profile.campaign.stars["1-5"] = Campaign.CLEARED


func after_each() -> void:
	GameDialog.clear()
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


func _title() -> String:
	return (GameDialog.current.find_child("Title", true, false) as Label).text


## A button of the open window.
func _win(name_: String) -> Button:
	return GameDialog.current.find_child(name_, true, false) as Button


func _tap(name_: String) -> void:
	assert_not_null(_win(name_), name_)
	if _win(name_) != null:
		_win(name_).pressed.emit()
	await get_tree().process_frame
	await get_tree().process_frame


## Answers the window a purchase opens.
func _answer(yes: bool) -> void:
	assert_not_null(GameDialog.current, "asks first")
	if GameDialog.current != null:
		(GameDialog.current.find_child("Yes" if yes else "No", true, false) as Button).pressed.emit()
	await get_tree().process_frame
	await get_tree().process_frame


func _text(root: Node) -> String:
	var out := ""
	for n: Node in root.find_children("*", "Control", true, false):
		if n is Label or n is Button:
			out += str(n.get("text")) + "\n"
	return out


func test_there_are_eight_tabs_and_the_old_ids_still_open() -> void:
	assert_eq(ShopScreen.TAB_IDS, ["parts", "tyres", "setup", "kits", "paint", "decals", "rims", "roulette"])
	for pair: Array in [["upgrades", "parts"], ["customize", "kits"], ["paint", "paint"], ["", "parts"]]:
		var s := await _shop(pair[0])
		assert_eq(s._tab, pair[1], "start_tab '%s'" % pair[0])


func test_the_car_stage_stands_beside_the_list_except_on_roulette() -> void:
	for tab: String in ["parts", "tyres", "setup", "kits", "paint", "rims"]:
		var s := await _shop(tab)
		assert_true(s._stage.is_visible_in_tree(), tab)
		var view := s.get_viewport().get_visible_rect().size
		assert_between(s._stage.size.x / view.x, 0.35, 0.55, "about half the width: " + tab)
		assert_lte(s._stage.get_global_rect().end.x, (s._body.get_parent() as Control).get_global_rect().position.x, "the list is beside it: " + tab)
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
	assert_eq(s.find_children("Kit_*", "Button", true, false).size(), 4, "Stock and three kits")
	assert_true(_btn(s, "KitEquipped").disabled, "Stock is on")
	await _press(s, "Kit_1_sport")
	assert_eq(str(s._stage.kit.get("id", "")), "1_sport", "on the car")
	assert_eq(GameState.profile.owned_kits.size(), 0, "not bought")
	assert_eq(GameState.profile.wallet.dd, 100000)
	assert_string_contains(_text(s), "XP x1.32")
	assert_not_null(_btn(s, "BuyKitGold"))
	await _press(s, "BuyKitDD")
	await _answer(true)
	assert_has(GameState.profile.owned_kits, "1_sport")
	assert_eq(KitShop.equipped_on(GameState.profile, 1), "1_sport", "bought and put on in one step")
	assert_true(_btn(s, "KitEquipped").disabled)
	await _press(s, "Kit_stock")
	assert_true(s._stage.kit.is_empty())
	await _press(s, "EquipKit")
	assert_eq(KitShop.equipped_on(GameState.profile, 1), "")
	assert_has(GameState.profile.owned_kits, "1_sport", "still owned")


func test_a_kit_is_never_bought_with_gold_without_being_asked() -> void:
	GameState.profile.wallet.dd = 0
	GameState.profile.wallet.gold = 500
	var s := await _shop("kits")
	await _press(s, "Kit_1_sport")
	var dd := _btn(s, "BuyKitDD")
	assert_string_contains(dd.text, "more")
	assert_string_contains(_btn(s, "BuyKitGold").text, "Gold")
	await _press(s, "BuyKitDD")
	assert_eq(GameDialog.current.spec.kind, "funds", "says how much is missing")
	await _answer(false)
	await _press(s, "BuyKitGold")
	assert_eq(GameState.profile.wallet.gold, 500)
	await _answer(false)
	assert_eq(GameState.profile.owned_kits.size(), 0)
	await _press(s, "BuyKitGold")
	await _answer(true)
	assert_has(GameState.profile.owned_kits, "1_sport")
	assert_lt(GameState.profile.wallet.gold, 500)


func test_a_part_offers_both_prices_and_says_what_is_missing() -> void:
	GameState.profile.wallet.dd = 10
	GameState.profile.wallet.gold = 500
	var s := await _shop("parts")
	await _press(s, "Upgrade_engine")
	assert_string_contains(_title(), "Choose a tier", "no spare engine: the shop's tiers")
	assert_string_contains(_win("Buy_engine_budget_dd").text, "240 more", "250 to pay, 10 in the wallet")
	assert_null(_win("Buy_engine_sport_dd"), "Sport is locked below level 8")
	assert_string_contains(_text(GameDialog.current), "Reach Lv 8")
	await _tap("Buy_engine_budget_gold")
	assert_eq(PartsShop.installed_tier(GameState.profile, 1, "engine"), "")
	await _answer(true)
	assert_eq(_title(), "Fitted!")
	assert_eq(PartsShop.installed_tier(GameState.profile, 1, "engine"), "budget")


func test_a_level_18_player_can_skip_tiers() -> void:
	GameState.profile.level = 18
	GameState.profile.campaign.stars["2-K"] = Campaign.CLEARED
	GameState.profile.wallet.dd = 100000
	var s := await _shop("parts")
	await _press(s, "Upgrade_turbo")
	await _tap("Buy_turbo_pro_dd")
	await _answer(true)
	assert_eq(PartsShop.installed_tier(GameState.profile, 1, "turbo"), "pro")
	GameDialog.clear()
	await _press(s, "Upgrade_turbo")
	assert_string_contains(_text(GameDialog.current), "On the car")
	assert_string_contains(_text(GameDialog.current), "Yours is better")


func test_the_inventory_holds_every_spare_and_equal_ones_together() -> void:
	var p := GameState.profile
	p.level = 18
	p.campaign.stars["2-K"] = Campaign.CLEARED
	p.part_tokens.assign([{"part": "nitrous", "tier": "sport"}, {"part": "engine", "tier": "budget"}, {"part": "engine", "tier": "budget"}, {"part": "engine", "tier": "pro"}])
	p.spare_tyres.assign([{"type": "drift", "quality": "sport", "wear": 0.0}])
	p.installed["1"] = {"engine": "sport"}
	var list := PartsPicker.spares(p, Config.parts)
	assert_eq(list.map(func(x: Dictionary) -> Array: return [x.part, x.tier, x.count]), [["engine", "pro", 1], ["engine", "budget", 2], ["nitrous", "sport", 1]])
	assert_eq(PartsPicker.useful(p, 1, "engine", Config.parts), 1, "the two Budget ones are worse than what is fitted")
	var s := await _shop("parts")
	assert_string_contains(_btn(s, "Inventory").text, "5")
	await _press(s, "Inventory")
	assert_true(_win("Fit_engine_budget").disabled)
	assert_not_null(_win("FitTyres_0"))
	await _tap("Fit_engine_pro")
	assert_eq(PartsShop.installed_tier(p, 1, "engine"), "pro")
	assert_eq(PartsPicker.spares(p, Config.parts, "engine").map(func(x: Dictionary) -> Array: return [x.tier, x.count]), [["sport", 1], ["budget", 2]], "the old part went back")
	assert_null(GameDialog.current)
	p.part_tokens.assign([{"part": "engine", "tier": "budget"}])
	s.render()
	await _press(s, "Upgrade_engine")
	assert_string_contains(_title(), "Choose a tier", "a spare that is no better does not get in the way")


func test_the_roulette_wheel_stands_beside_the_buttons() -> void:
	var s := await _shop("roulette")
	var wheel := s._wheel.get_global_rect()
	assert_gt(wheel.size.y, 400.0)
	var spin := _btn(s, "Spin")
	assert_gte(spin.get_global_rect().position.x, wheel.end.x)
	assert_lte(_btn(s, "Odds").get_global_rect().end.y, s.get_viewport().get_visible_rect().end.y, "all of it without scrolling")
	await _press(s, "Odds")
	assert_string_contains(_text(GameDialog.current), "2.0%")


func test_a_part_row_shows_the_stat_and_fits_a_spare() -> void:
	GameState.profile.level = 8
	GameState.profile.part_tokens.append({"part": "brakes", "tier": "sport"})
	var s := await _shop("parts")
	var row := s.find_child("Part_engine", true, false)
	assert_not_null(row)
	var text := _text(row)
	assert_string_contains(text, "Acceleration")
	assert_string_contains(_btn(s, "Upgrade_brakes").text, "1 spare")
	assert_false(_btn(s, "Upgrade_engine").text.contains("spare"), "no engine token owned")
	await _press(s, "Upgrade_brakes")
	assert_string_contains(_title(), "Your spare parts")
	assert_string_contains(_text(GameDialog.current), "→")
	assert_string_contains(_text(GameDialog.current), "PR")
	await _tap("Fit_brakes_sport")
	assert_eq(PartsShop.installed_tier(GameState.profile, 1, "brakes"), "sport")
	await _press(s, "Upgrade_brakes")
	await _tap("Remove_brakes")
	assert_eq(PartsShop.installed_tier(GameState.profile, 1, "brakes"), "")
	assert_eq(GameState.profile.part_tokens.size(), 1, "back in the inventory")


func test_a_token_shows_what_it_gave_and_asks_before_paying_gold() -> void:
	GameState.profile.kit_tokens = 2
	GameState.profile.owned_kits.append_array(["1_minimal", "1_sport"])
	var s := await _shop("kits")
	await _press(s, "OpenKitToken")
	assert_has(GameState.profile.owned_kits, "1_widebody")
	assert_eq(str(s._stage.kit.id), "1_widebody", "tried on at once")
	await _press(s, "OpenKitToken")
	assert_not_null(ConfirmPrompt.current, "every kit owned: asks before the token becomes Gold")
	assert_eq(GameState.profile.kit_tokens, 1)


func test_paint_and_stripe_are_choices_that_show_at_once() -> void:
	var s := await _shop("paint")
	await _press(s, "Swatch_red")
	assert_eq(str(GameState.profile.paint["1"].color), "red")
	await _press(s, "Stripe_1")
	assert_eq(int(GameState.profile.paint["1"].stripe), 1)
	assert_null(_btn(s, "Badge_1"), "the badge row went to the Decals tab")


func test_an_earned_livery_is_in_the_livery_row() -> void:
	GameState.profile.liveries.append("king_F")
	var s := await _shop("paint")
	assert_not_null(_btn(s, "Livery_none"))
	await _press(s, "Livery_king_F")
	assert_eq(Liveries.worn_id(GameState.profile, GameState.profile.active_car), "king_F")


func test_a_locked_signature_livery_is_shown_and_not_worn() -> void:
	var car := GameState.profile.active_car
	GameState.profile.campaign.stars.clear()
	var s := await _shop("paint")
	await _press(s, "Livery_sig")
	assert_eq(Liveries.worn_id(GameState.profile, car), "")


func test_a_gold_spin_asks_first() -> void:
	GameState.profile.wallet.gold = 500
	GameState.profile.roulette_tickets = 0
	var s := await _shop("roulette")
	await _press(s, "Spin")
	assert_eq(GameDialog.current.spec.kind, "buy")
	assert_eq(GameState.profile.wallet.gold, 500)
	assert_eq(GameState.profile.spins, 0)


func test_a_locked_rim_is_shown_on_the_car_and_not_kept() -> void:
	var s := await _shop("rims")
	assert_string_contains(_text(s), "Reach Lv 26 and beat the Tier B King")
	await _press(s, "Rim_5")
	assert_eq(int(Paint.wheels_of(GameState.profile, 1).rim), 0, "not saved")
	assert_eq(int(s._look.rim), 5, "shown")
	assert_string_contains(_text(s), "Weave: Reach Lv 26")
	await _press(s, "Rim_1")
	assert_eq(int(Paint.wheels_of(GameState.profile, 1).rim), 1, "Five is open at level 3")
	assert_eq(s._look, {})


func test_a_locked_kit_says_what_is_missing_and_cannot_be_bought() -> void:
	GameState.profile.wallet.gold = 500
	var s := await _shop("kits")
	await _press(s, "Kit_1_widebody")
	assert_null(_btn(s, "BuyKitGold"))
	assert_true(_btn(s, "KitLocked").disabled)
	assert_string_contains(_btn(s, "KitLocked").text, "Reach Lv 5 and beat the Tier F King")
	assert_eq(str(s._stage.kit.id), "1_widebody", "still tried on")
