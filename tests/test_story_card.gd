extends GutTest
## GDM-16 story cards: the way out of a card into the race, and the portrait on a landscape screen.

var _path: String
var _profile: Profile


func before_each() -> void:
	_path = GameState.save_path
	_profile = GameState.profile
	GameState.save_path = "user://test_story_card.json"
	GameState.profile = Profile.new_game(1)


func after_each() -> void:
	DirAccess.remove_absolute(GameState.save_path)
	GameState.save_path = _path
	GameState.profile = _profile


## Skipping the card before 1-2 in a damaged car: the repair window has to come up, not wait behind the card.
func test_the_card_before_a_race_gives_way_to_the_repair_window() -> void:
	var p := GameState.profile
	p.tutorial_done = true
	p.damage[str(p.active_car)] = 40.0
	Story.mark(p, "ch1_open")
	Story.mark(p, Ftue.COURSE_OFFERED)   # already asked about the lessons: that question would hold the window back
	var main: Node = load("res://scripts/main.gd").new()
	add_child(main)
	await wait_process_frames(5)   # the splash builds the hub a frame or two after boot
	main._open_story("1-2", Campaign.choices(p, Campaign.event("1-2"))[0])
	assert_not_null(main._card, "the card before 1-2 is up")
	main._card.end()
	await wait_process_frames(3)
	assert_null(main._card, "the card is gone")
	assert_not_null(GameDialog.current, "the repair window is open")
	GameDialog.clear()
	main._clear()
	main.free()
	GameDialog.on_go_race = Callable()


func test_the_portrait_is_on_screen_and_clear_of_the_words() -> void:
	for screen: Vector2i in [Vector2i(2340, 1080), Vector2i(1920, 1080), Vector2i(2340, 1755)]:
		var view := SubViewport.new()
		view.size = screen
		add_child_autofree(view)
		var card := StoryCard.new("1-2_before")
		view.add_child(card)
		await wait_process_frames(3)
		var figure: Rect2 = card._art.figure()
		assert_true(Rect2(Vector2.ZERO, Vector2(screen)).grow(1.0).encloses(figure), "%s: portrait on screen, got %s" % [screen, figure])
		assert_false(figure.intersects(card._panel.get_global_rect()), "%s: words beside the portrait, not on it" % screen)
