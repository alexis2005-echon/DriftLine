extends GutTest
## UI-12 the Online preview: every page opens, nothing pretends to work, and back leads out step by step.


func test_every_page_says_it_is_coming_and_its_main_button_is_off() -> void:
	var s := OnlineScreen.new()
	add_child_autofree(s)
	for step: Array in [["home", 0, ""], ["home", 1, "Share"], ["host", 0, "Start"], ["join", 0, "JoinRoom"]]:
		OnlineScreen.tab = step[1]
		s.show_page(step[0])
		assert_not_null(s.find_child("Notice", true, false), "%s has the notice" % step[0])
		if step[2] != "":
			var b := s.find_child(step[2], true, false) as Button
			assert_true(b.disabled and b.text.contains(OnlineScreen.SOON), step[2])
	OnlineScreen.tab = 0
	watch_signals(s)
	s.go_back()
	assert_eq(s.page, "home")
	assert_signal_not_emitted(s, "back")
	s.go_back()
	assert_signal_emitted(s, "back")


func test_every_mode_has_routes_in_every_tier_and_a_room_has_its_seats() -> void:
	for t: String in Config.tiers.order:
		for m: String in OnlineScreen.MODES:
			assert_gt(OnlineScreen.routes_for(m, t).size(), 0, "%s %s" % [m, t])
	var s := OnlineScreen.new()
	add_child_autofree(s)
	for i in 3:
		OnlineScreen.mode = i
		s.show_page("host")
		assert_eq(s.find_child("Players", true, false).get_child(0).get_child_count() - 1, OnlineScreen.SEATS[OnlineScreen.MODES[i]])
	OnlineScreen.mode = 0
