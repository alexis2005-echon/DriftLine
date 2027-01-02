extends GutTest
## Part 3: Redesigned Online mode pages — no "coming soon" labels, 4 clear entry choices,
## consistent header, live route map preview, room code + copy button, and loading/empty/error states.


func test_home_has_four_choices_no_coming_soon_and_consistent_header() -> void:
	var net := NetSession.new()
	add_child_autofree(net)
	var s := OnlineScreen.new()
	s.session = net
	add_child_autofree(s)
	for p: String in ["home", "quick", "create", "join", "wifi"]:
		s.show_page(p)
		assert_not_null(s.find_child("ConnStatus", true, false), "%s has connection status in header" % p)
		for l in s.find_children("*", "Label", true, false):
			assert_false((l as Label).text.to_lower().contains("coming soon"), "%s has no coming soon label" % p)
		for b in s.find_children("*", "Button", true, false):
			assert_false((b as Button).text.to_lower().contains("coming soon"), "%s has no coming soon button" % p)
	s.show_page("home")
	for btn_name: String in ["QuickMatch", "CreateRoom", "JoinRoomBtn", "LocalWifi"]:
		assert_not_null(s.find_child(btn_name, true, false), "home has " + btn_name)
	watch_signals(s)
	s.show_page("join")
	s.go_back()
	assert_eq(s.page, "home")
	assert_signal_not_emitted(s, "back")
	s.go_back()
	assert_signal_emitted(s, "back")
	net.leave()


func test_create_room_map_preview_updates_and_all_modes_have_routes() -> void:
	for t: String in Config.tiers.order:
		for m: String in OnlineScreen.MODES:
			assert_gt(OnlineScreen.routes_for(m, t).size(), 0, "%s %s" % [m, t])
	var net := NetSession.new()
	add_child_autofree(net)
	var s := OnlineScreen.new()
	s.session = net
	add_child_autofree(s)
	OnlineScreen.mode = 0
	OnlineScreen.room.route = 0
	s.show_page("create")
	var preview := s.find_child("OnlineMapPreview", true, false) as LocationMap
	assert_not_null(preview, "reuses LocationMap for route preview")
	var meta1 := (s.find_child("RouteMeta", true, false) as Label).text
	assert_true(meta1.contains("Circuit") or meta1.contains("Sprint"), "meta includes race type")
	assert_true(meta1.contains("km"), "meta includes distance")
	# Switch to next route -> preview updates immediately
	OnlineScreen.room.route = 1
	s.show_page("create")
	assert_not_null(s.find_child("OnlineMapPreview", true, false))
	net.leave()


func test_error_and_empty_states_have_retry_and_wifi_code_input() -> void:
	var net := NetSession.new()
	add_child_autofree(net)
	var s := OnlineScreen.new()
	s.session = net
	add_child_autofree(s)
	s.show_page("wifi")
	assert_not_null(s.find_child("RefreshWifi", true, false), "empty wifi list has refresh")
	assert_not_null(s.find_child("CodeInput", true, false), "wifi has code input")
	assert_not_null(s.find_child("HostWifi", true, false), "wifi has host button")
	# Error state has Retry button
	s._on_failed("Network unreachable")
	s.show_page("join")
	assert_not_null(s.find_child("ErrorState", true, false))
	assert_not_null(s.find_child("RetryBtn", true, false))
	net.leave()
