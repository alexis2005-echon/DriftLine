extends GutTest
## Big Rework page 9: one window at a time, the rest in line, none during a race.

var _path: String
var _profile: Profile


func before_each() -> void:
	GameDialog.clear()
	_path = GameState.save_path
	_profile = GameState.profile
	GameState.save_path = "user://test_game_dialog.json"
	GameState.profile = Profile.new_game(1)


func after_each() -> void:
	GameDialog.clear()
	DirAccess.remove_absolute(GameState.save_path)
	GameState.save_path = _path
	GameState.profile = _profile


func _button(node_name: String) -> Button:
	await wait_process_frames(2)
	return GameDialog.current.find_child(node_name, true, false) as Button


func _title() -> String:
	await wait_process_frames(2)
	return (GameDialog.current.find_child("Title", true, false) as Label).text


func test_the_second_window_waits_for_the_first() -> void:
	GameDialog.reward("One", [["+1", "Parts package"]])
	GameDialog.reward("Two", [["+50 Gold", "Milestone"]])
	GameDialog.reward("Three", [["+1", "Parts package"]])
	assert_eq(await _title(), "One")
	assert_eq(GameDialog.waiting(), 2)
	assert_eq((GameDialog.current.find_child("More", true, false) as Label).text, "2 more rewards after this one")
	assert_true(GameDialog.close_top(), "Android back goes on to the next")
	assert_eq(await _title(), "Two")
	(await _button("Yes")).pressed.emit()
	assert_null(GameDialog.current, "Take all drops the rest")
	assert_eq(GameDialog.waiting(), 0)


func test_nothing_opens_during_a_race_and_levels_won_there_follow_it() -> void:
	GameDialog.hold(true)
	GameState.profile.level += 1
	GameDialog.reward("First win!", [["+600 DD", "First win bonus"]])
	assert_null(GameDialog.current)
	GameDialog.hold(false)
	assert_eq(await _title(), "First win!")
	GameDialog.close_top()
	assert_eq(await _title(), "Level up")
	assert_eq((GameDialog.current.find_child("Hero", true, false) as Label).text, str(GameState.profile.level))


func test_an_upgrade_says_fitted_and_a_refusal_runs_nothing() -> void:
	var bought: Array = []
	GameDialog.upgrade("Upgrade engine?", 1, "Sport engine", "Speed", 38.0, 46.0, 129, 134, "Upgrade 625 DD", func() -> bool:
		bought.append(1)
		return true)
	(await _button("No")).pressed.emit()
	assert_eq(bought.size(), 0)
	GameDialog.upgrade("Upgrade engine?", 1, "Sport engine", "Speed", 38.0, 46.0, 129, 134, "Upgrade 625 DD", func() -> bool:
		bought.append(1)
		return true)
	(await _button("Yes")).pressed.emit()
	assert_eq(bought.size(), 1)
	assert_eq(await _title(), "Fitted!")
	(await _button("Yes")).pressed.emit()
	assert_null(GameDialog.current)
	assert_eq(bought.size(), 1, "OK does not buy again")


func test_a_purchase_shows_the_money_before_and_after() -> void:
	GameState.profile.wallet.grant(1000, 0, "test")
	var have := GameState.profile.wallet.balance("dd")
	GameDialog.buy("Buy it?", -1, "", "dd", 625, func() -> void: pass)
	await wait_process_frames(2)
	for row: Array in [["Price", 625], ["Youhave", have], ["Leftafter", have - 625]]:
		var value := GameDialog.current.find_child("Value_%s" % row[0], true, false) as Label
		assert_eq(value.text if value else "", GameDialog.money("dd", row[1]), str(row[0]))


func test_not_enough_money_names_the_best_race_and_goes_there() -> void:
	var asked: Array = []
	var before := GameDialog.on_go_race
	GameDialog.on_go_race = func(id: String) -> void: asked.append(id)
	var best := Campaign.best_paying(GameState.profile, Config.economy)
	assert_eq(best.id, "1-1", "a new player has one open event")
	GameDialog.funds("dd", 250)
	(await _button("Yes")).pressed.emit()
	assert_eq(asked, ["1-1"])
	GameDialog.on_go_race = before


func test_race_anyway_still_goes_to_the_race() -> void:
	var went: Array = []
	GameDialog.repair(1, "Repair first?", "Health 55 of 100.", 300, func() -> void: went.append("repair"), func() -> void: went.append("race"))
	(await _button("No")).pressed.emit()
	assert_eq(went, ["race"])


func test_the_window_fits_a_phone_screen() -> void:
	GameDialog.upgrade("Upgrade brakes?", 1, "Sport brakes for a car with a long name", "Braking", 38.0, 46.0, 129, 134, "Upgrade 625 DD", func() -> bool: return true)
	await wait_process_frames(3)
	var window := GameDialog.current.find_child("Window", true, false) as Control
	assert_true(window.get_viewport_rect().encloses(window.get_global_rect()), str(window.get_global_rect()))


func test_android_back_on_repair_first_does_not_start_the_race() -> void:
	var ran: Array = []
	GameDialog.repair(1, "Repair first?", "Health 40 of 100.", 500, func() -> void: ran.append("repair"), func() -> void: ran.append("race"))
	await wait_process_frames(2)
	assert_true(GameDialog.close_top())
	assert_eq(ran, [], "Back is neither Repair nor Race anyway")
	assert_null(GameDialog.current)
	GameDialog.repair(1, "Repair first?", "Health 40 of 100.", 500, func() -> void: ran.append("repair"), func() -> void: ran.append("race"))
	(await _button("No")).pressed.emit()
	assert_eq(ran, ["race"], "the button still races")
