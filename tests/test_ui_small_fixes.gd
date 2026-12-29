extends GutTest
## Small menu fixes: the 28 px text step, the Hub's roulette wheel, the garage strip's real cars and the quest lock line.


func _show(screen: Node) -> Node:
	add_child_autofree(screen)
	await wait_process_frames(4)
	return screen


func test_no_menu_text_is_smaller_than_28_px_on_the_wide_layout_except_captions() -> void:
	assert_eq(UiTheme.snap(28), 30, "Expressway: nothing under 30 px")
	assert_false(UiTheme.SCALE.has(22))


func test_the_hub_roulette_wheel_fits_its_card() -> void:
	var hub := HubScreen.new()
	hub.room = "shop"
	await _show(hub)
	var card := hub.find_child("Roulette", true, false) as Control
	var wheel: RouletteWheel = card.find_children("*", "RouletteWheel", true, false)[0]
	assert_true(card.get_global_rect().encloses(wheel.get_global_rect()), "wheel %s in card %s" % [wheel.get_global_rect(), card.get_global_rect()])
	assert_almost_eq(wheel.size.y, 340.0, 0.5)


func test_the_garage_list_shows_real_cars_and_adds_them_a_few_per_frame() -> void:
	var h: HubScreen = HubScreen.new()
	h.room = "garage"
	await _show(h)
	var g := h._room_node as RoomGarage
	await wait_process_frames(12)
	var cards := g._grid.get_children()
	assert_eq(cards.size(), Config.roster.size())
	var art := (cards[0] as Node).find_child("Art", true, false) as TextureRect
	assert_not_null(art, "the card has its car")
	assert_eq(art.texture.resource_path, ArtCard.THUMBS % int(str(cards[0].name).trim_prefix("Car_")))
	assert_lt(RoomGarage.BATCH, Config.roster.size(), "not all in one frame")


func test_a_locked_quest_says_why_on_its_own_line() -> void:
	var real := GameState.profile
	GameState.profile = Profile.new()
	var q: QuestBoard = await _show(QuestBoard.new())
	var reasons := q.find_children("LockReason", "Label", true, false)
	assert_gt(reasons.size(), 0, "a new player has locked quests")
	for l: Label in reasons:
		assert_ne(l.text, "")
	for dim in q.find_children("*", "ColorRect", true, false):
		assert_ne((dim as ColorRect).color, UiTheme.LOCK_DIM, "nothing is laid over the quest text")
	GameState.profile = real
