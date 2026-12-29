extends GutTest
## SYS-04 part 3: the tour of the Workshop and Garage, taken in the real game by pressing only what is lit.

var _path: String
var _profile: Profile


func before_each() -> void:
	_path = GameState.save_path
	_profile = GameState.profile
	GameState.save_path = "user://test_shop_tour.json"
	GameDialog.clear()
	HubScreen._guide_seen = false


func after_each() -> void:
	GameDialog.clear()
	GameDialog.on_go_race = Callable()
	DirAccess.remove_absolute(GameState.save_path)
	GameState.save_path = _path
	GameState.profile = _profile


## A player who has just done the last lesson: the reward is in, the tour is next.
func _new_player() -> void:
	GameState.profile = Profile.new_game(1)
	Ftue.complete_tutorial(GameState.profile, Config.tutorial, false)
	for id: String in LessonRule.ids():
		Story.mark(GameState.profile, Ftue.lesson_mark(id))
	Ftue.finish_course(GameState.profile, Config.tutorial, false)


func _main() -> Node:
	var main: Node = load("res://scripts/main.gd").new()
	add_child(main)
	for i in 900:
		if main._tour != null and main._splash == null:
			break
		await get_tree().process_frame
	return main


## Plays the tour: NEXT, or a press of a lit item. Stops at `upto`, or at the end.
func _take(main: Node, upto: int = 1000) -> void:
	for frame in 6000:
		var tour: ShopTour = main._tour
		if tour == null or tour.i >= upto:
			return
		await get_tree().process_frame
		if not is_instance_valid(tour) or main._busy:
			continue
		var found := tour.targets()
		if found.is_empty():
			continue
		if tour.step().get("tap", false):
			if not tour._hooked.has(found[0]):   # not lit yet: a player cannot touch it either
				continue
			(found[0] as BaseButton).pressed.emit()
		else:
			tour.advance()
		await get_tree().process_frame


func test_a_new_player_is_taken_through_every_step_and_ends_on_the_hub() -> void:
	_new_player()
	var dd := GameState.profile.wallet.dd
	var gold := GameState.profile.wallet.gold
	var main := await _main()
	assert_not_null(main._tour, "the tour starts over the hub")
	var tour: ShopTour = main._tour
	var lost := tour.lost
	await _take(main)
	assert_null(main._tour, "the tour ends")
	assert_eq(lost, [], "every needed item was on its screen")
	assert_true(Story.seen(GameState.profile, ShopTour.DONE))
	assert_false(ShopTour.pending(GameState.profile))
	assert_eq(GameState.profile.wallet.dd, dd, "nothing was bought")
	assert_eq(GameState.profile.wallet.gold, gold)
	assert_eq(GameState.profile.parts_packages, 0, "the reward package was opened")
	assert_false((GameState.profile.installed.get("1", {}) as Dictionary).is_empty(), "and a part fitted")
	for i in 60:
		await get_tree().process_frame
	assert_eq(main._screen, "hub")
	main.free()


func test_no_shop_tab_is_left_out() -> void:
	var taught: Array = ShopTour.config().map(func(s: Dictionary) -> String: return str(s.at))
	for id: String in ShopScreen.TAB_IDS:
		assert_has(taught, "shop:%s" % id)


func test_back_does_nothing_and_a_closed_game_goes_on_at_the_same_step() -> void:
	_new_player()
	var main := await _main()
	await _take(main, 7)
	var screen: String = main._screen
	main._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	for i in 30:
		await get_tree().process_frame
	assert_eq(main._screen, screen, "Back is ignored")
	assert_not_null(main._tour)
	main.free()
	GameDialog.clear()
	var again := await _main()
	assert_eq(again._tour.i, 7, "the same step")
	for i in 60:
		await get_tree().process_frame
	assert_eq(again._screen, "shop", "on its screen")
	assert_false(again._tour.targets().is_empty())
	await _take(again)
	assert_null(again._tour)
	again.free()


func test_a_player_from_before_the_lessons_has_no_tour() -> void:
	GameState.profile = Profile.new_game(1)
	GameState.profile.tutorial_done = true
	assert_false(ShopTour.pending(GameState.profile))
