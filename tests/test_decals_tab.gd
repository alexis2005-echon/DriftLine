extends GutTest
## The Shop's Decals tab: buying, not enough credits, trying on and leaving, and the six saved sets.

const SAVE := "user://test_decals.json"
const PAID := "rasptone"   # second brand of its group

var _path: String
var _profile: Profile


func before_each() -> void:
	_path = GameState.save_path
	_profile = GameState.profile
	GameState.save_path = SAVE
	GameState.profile = Profile.new_game(1)
	GameState.profile.owned.assign([1, 67])
	GameState.profile.level = 2   # the cheapest paid decals are open


func after_each() -> void:
	GameDialog.clear()
	if ConfirmPrompt.current != null:
		ConfirmPrompt.current.close(false)
	GameState.save_path = _path
	GameState.profile = _profile
	DirAccess.remove_absolute(SAVE)


func _shop() -> ShopScreen:
	var s := ShopScreen.new()
	s.start_tab = "decals"
	add_child_autofree(s)
	await wait_process_frames(3)
	return s


func _press(s: ShopScreen, name_: String) -> void:
	var found := s.find_children(name_, "Button", true, false)
	assert_false(found.is_empty(), name_)
	if not found.is_empty():
		(found[-1] as Button).pressed.emit()
	await get_tree().process_frame
	await get_tree().process_frame


func _ids(set_: Array) -> Array:
	return set_.map(func(d: Dictionary) -> String: return str(d.id))


func _worn(s: ShopScreen) -> Node:
	var car: Node3D = s.stage()._viewer._car
	return (car.get_meta("body") as Node).get_node_or_null("Decals")


func test_a_free_decal_is_kept_at_once() -> void:
	var s := await _shop()
	await _press(s, "Decal_vorno")
	assert_eq(_ids(DecalSet.on(GameState.profile, 1)), ["vorno"])
	assert_not_null(_worn(s), "on the car")
	await _press(s, "Mode_adjust")
	await _press(s, "RemoveDecal")
	assert_eq(DecalSet.on(GameState.profile, 1), [])


func test_a_paid_decal_is_tried_on_and_leaving_takes_it_off() -> void:
	var s := await _shop()
	await _press(s, "Decal_" + PAID)
	assert_eq(DecalSet.on(GameState.profile, 1), [], "not saved")
	assert_eq(_ids(s.decals.preview()), [PAID])
	assert_not_null(_worn(s), "but seen on the car")
	assert_false(s.find_children("BuyDecal", "Button", true, false).is_empty())
	s.decals.save_set(0)
	assert_eq(DecalSet.slot(GameState.profile, 0).set, [], "a try-on is never saved in a set")
	await _press(s, "NextCar")
	await _press(s, "PrevCar")
	assert_eq(s.decals.preview(), [], "gone after leaving")


func test_buying_and_not_enough_credits() -> void:
	GameState.profile.wallet = Wallet.new()
	var s := await _shop()
	await _press(s, "Decal_" + PAID)
	await _press(s, "BuyDecal")
	assert_eq(str(GameDialog.current.spec.kind), "funds")
	assert_false(DecalSet.owned(GameState.profile, PAID))
	GameDialog.clear()
	GameState.profile.wallet.add("dd", 5000, "test")
	var price := int(CarDecals.decal(PAID).price)
	await _press(s, "BuyDecal")
	(GameDialog.current.find_child("Yes", true, false) as Button).pressed.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_true(DecalSet.owned(GameState.profile, PAID))
	assert_eq(GameState.profile.wallet.dd, 5000 - price)
	assert_eq(_ids(DecalSet.on(GameState.profile, 1)), [PAID])


func test_saved_sets_are_copies() -> void:
	var p := GameState.profile
	DecalSet.put(p, 1, [DecalSet.entry("door", "vorno"), DecalSet.entry("rear_window", "nowl")])
	DecalSet.save_slot(p, 0, DecalSet.on(p, 1))
	assert_eq(DecalSet.slot(p, 0).name, "Set 1")
	DecalSet.rename_slot(p, 0, "Night")
	DecalSet.put(p, 1, [])
	assert_eq(DecalSet.slot(p, 0).set.size(), 2, "editing the car leaves the set alone")
	assert_eq(DecalSet.apply(p, 1, DecalSet.slot(p, 0).set), 0)
	assert_eq(DecalSet.apply(p, 67, DecalSet.slot(p, 0).set), 1, "car 67 has no rear window")
	assert_eq(_ids(DecalSet.on(p, 67)), ["vorno"])
	DecalSet.put(p, 67, [DecalSet.entry("hood", "tofu")])
	assert_eq(_ids(DecalSet.on(p, 1)), ["vorno", "nowl"])
	assert_eq(_ids(DecalSet.slot(p, 0).set), ["vorno", "nowl"])
	assert_eq(DecalSet.slot(p, 0).name, "Night")


func test_save_use_and_copy_from_the_tab() -> void:
	var s := await _shop()
	await _press(s, "Decal_vorno")
	await _press(s, "Mode_sets")
	await _press(s, "SaveSet_0")
	await _press(s, "Mode_adjust")
	await _press(s, "RemoveAllDecals")
	await _press(s, "Mode_sets")
	await _press(s, "UseSet_0")
	assert_eq(_ids(DecalSet.on(GameState.profile, 1)), ["vorno"])
	await _press(s, "CopySet_0")
	await _press(s, "CopyTo_67")
	assert_eq(_ids(DecalSet.on(GameState.profile, 67)), ["vorno"])
	await _press(s, "SaveSet_0")
	assert_not_null(ConfirmPrompt.current, "asks before overwriting a slot")


func test_the_filter_window_and_one_view_at_a_time() -> void:
	var s := await _shop()
	assert_true((s.find_children("Mode_adjust", "Button", true, false)[-1] as Button).disabled, "nothing to adjust yet")
	await _press(s, "Filter")
	var all := s.decals.groups()
	(GameDialog.current.find_child("Group_%d" % all.find("Brakes"), true, false) as Button).pressed.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_null(GameDialog.current)
	assert_eq(s.find_children("Decal_*", "Button", true, false).size(), 3, "three brake brands")
	await _press(s, "Decal_bite9")
	await _press(s, "Mode_adjust")
	assert_eq(s.find_children("Decal_*", "HSlider", true, false).size(), 4)
	assert_true(s.find_children("Filter", "Button", true, false).is_empty())


func test_the_line_breaker_tag_needs_rank_8_and_a_missing_zone_is_greyed() -> void:
	GameState.profile.active_car = 67
	var s := await _shop()
	assert_true((s.find_children("Decal_lbreak", "Button", true, false)[-1] as Button).disabled)
	assert_true((s.find_children("Zone_rear_window", "Button", true, false)[-1] as Button).disabled)
