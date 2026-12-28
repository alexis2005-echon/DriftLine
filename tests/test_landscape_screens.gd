extends GutTest
## Big Rework step 1: on a landscape phone each list screen keeps its detail column beside the list.

const SIZE := Vector2i(2340, 1080)

var _path: String
var _profile: Profile


func before_each() -> void:
	_path = GameState.save_path
	_profile = GameState.profile
	GameState.save_path = "user://test_landscape_screens.json"
	GameState.profile = Profile.new_game(1)


func after_each() -> void:
	DirAccess.remove_absolute(GameState.save_path)
	GameState.save_path = _path
	GameState.profile = _profile


func _open(screen: Node) -> Node:
	var view := SubViewport.new()
	view.size = SIZE
	add_child_autofree(view)
	view.add_child(screen)
	await wait_process_frames(3)
	return screen


func _assert_beside(screen: Node) -> void:
	var main := screen.find_child("Main", true, false) as Control
	var side := screen.find_child("Side", true, false) as Control
	assert_lte(main.get_global_rect().end.x, side.get_global_rect().position.x, "the side column is beside the list")
	assert_true(Rect2(Vector2.ZERO, Vector2(SIZE)).encloses(side.get_global_rect()), "side column on screen: %s" % side.get_global_rect())


func test_story_map_keeps_the_picked_event_beside_the_road() -> void:
	var s: Node = await _open(CampaignMap.new())
	_assert_beside(s)
	assert_true(s.find_child("Side", true, false).is_ancestor_of(s.find_child("Go", true, false)))


func test_time_trial_keeps_the_car_beside_the_routes() -> void:
	var s: Node = await _open(TimeTrialScreen.new())
	_assert_beside(s)
	assert_true(s.find_child("Side", true, false).is_ancestor_of(s.find_child("Drive", true, false)))


func test_quest_board_lists_two_columns() -> void:
	var s: Node = await _open(QuestBoard.new())
	assert_eq((s.find_child("Quests", true, false) as GridContainer).columns, 2)


func test_the_pause_map_stands_beside_the_buttons() -> void:
	var s: Node = await _open(PauseMenu.new())
	var map := s.find_child("Map", true, false) as Control
	var side := s.find_child("Side", true, false) as Control
	assert_lte(map.get_global_rect().end.x, side.get_global_rect().position.x)
	assert_true(Rect2(Vector2.ZERO, Vector2(SIZE)).encloses(side.get_global_rect()), "buttons on screen: %s" % side.get_global_rect())


func test_the_story_map_pins_every_event_at_its_start() -> void:
	var s: CampaignMap = await _open(CampaignMap.new())
	var road := s.find_child("Road", true, false) as Control
	var bad: Array[String] = []
	for no in Campaign.pages().size():
		s.show_chapter(no + 1)
		for e: Dictionary in Campaign.pages()[no].events:
			s.pick(str(e.id))
			var pin := s.find_child("Pin_%s" % e.id, true, false) as Control
			if pin == null or not road.get_global_rect().grow(1.0).encloses(pin.get_global_rect()):
				bad.append(str(e.id))
	assert_eq(bad, [] as Array[String])
