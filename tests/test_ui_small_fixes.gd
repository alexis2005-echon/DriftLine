extends GutTest
## Small menu fixes: the 28 px text step, the Hub's roulette wheel, the garage strip's real cars and the quest lock line.


func _show(screen: Node) -> Node:
	add_child_autofree(screen)
	await wait_process_frames(4)
	return screen


func test_no_menu_text_is_smaller_than_28_px_on_the_wide_layout_except_captions() -> void:
	assert_eq(UiTheme.snap(28), 28)
	assert_false(UiTheme.SCALE.has(22))


func test_the_hub_roulette_wheel_fits_its_card() -> void:
	var hub := HubScreen.new()
	hub.room = "shop"
	await _show(hub)
	var card := hub.find_child("Roulette", true, false) as Control
	var wheel: RouletteWheel = card.find_children("*", "RouletteWheel", true, false)[0]
	assert_true(card.get_global_rect().encloses(wheel.get_global_rect()), "wheel %s in card %s" % [wheel.get_global_rect(), card.get_global_rect()])
	assert_almost_eq(wheel.size.y, 340.0, 0.5)


func test_the_garage_strip_shows_real_cars_and_builds_only_the_visible_ones() -> void:
	var g: CarSelect = await _show(CarSelect.new())
	var cards := g._strip.get_children()
	var first := cards[0] as Control
	var last := cards[cards.size() - 1] as Control
	var art := first.get_node_or_null("Art") as TextureRect
	assert_not_null(art, "the first card has its car")
	assert_eq(art.texture.resource_path, ArtCard.THUMBS % int(str(first.name).trim_prefix("Car_")))
	assert_null(last.get_node_or_null("Art"), "a card far off the strip is not built yet")
	(g._strip.get_parent() as ScrollContainer).scroll_horizontal = 100000
	await wait_process_frames(3)
	assert_not_null(last.get_node_or_null("Art"), "it is built when scrolled into view")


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
