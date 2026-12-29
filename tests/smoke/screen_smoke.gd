extends Node
## Renders each menu screen for a few frames so Movie Maker (or a person) can look at it. It runs as a scene so the
## autoloads exist. Use with a renderer (not --headless):
##   godot --path . --write-movie shots/s.png --fixed-fps 30 --quit-after 400 res://tests/smoke/screen_smoke.tscn
## screens=shop_kits,room_garage,room_race,room_events,room_driver,events,garage,shop,quests,settings,results selects some of them; each shows for 20 frames.

const FRAMES := 20


func _ready() -> void:
	var want := ["shop_parts", "shop_tyres", "shop_kits", "shop_roulette", "room_garage", "room_race", "room_events", "room_driver", "events", "garage", "shop", "quests", "settings", "results", "splash", "picker", "story_card", "loading"]
	for a in OS.get_cmdline_user_args():
		if a.begins_with("screens="):
			want = a.substr(8).split(",")
	for name in want:
		var screen: Node = _make(name)
		if screen == null:
			continue
		add_child(screen)
		for i in (FRAMES * 3 if name in ["results", "splash"] else FRAMES):
			await get_tree().process_frame
		print("SCREEN %s shown" % name)
		screen.queue_free()
		await get_tree().process_frame
	print("SCREENS done")
	get_tree().quit(0)


func _make(name: String) -> Node:
	match name:
		"room_garage", "room_race", "room_events", "room_driver":
			var hub := HubScreen.new()
			hub.room = name.trim_prefix("room_")
			return hub
		"splash":
			var sp := SplashScreen.new()
			sp.ready.connect(sp.begin)
			return sp
		"picker":
			return ControlPicker.new()
		"story_card":
			return StoryCard.new("1-3_before")
		"loading":
			var ld := LoadingScreen.new()
			ld.title = "1-7 Full Grid"
			ld.sub = "Suburban, Meadow Loop. 3 laps"
			ld.tier = "F"
			ld.tags = [["Police", "cop"]]
			ld.ready.connect(func() -> void:
				var rows: Array = []
				for who: Dictionary in Rivals.lineup(Config.ai.personality.archetypes.keys(), 5, 1):
					rows.append({"who": who, "car": "Harbor Roadster"})
				ld.show_lineup(rows))
			return ld
		"events":
			return EventSelect.new()
		"garage":
			return CarSelect.new()
		"shop":
			return ShopScreen.new()
		"quests":
			return QuestBoard.new()
		"settings":
			return SettingsScreen.new()
		"results":
			var r := ResultsScreen.new()
			r.ready.connect(func() -> void: r.show_race({"title": "1st of 6", "place": 1, "total": 6, "header": "HARBOR LOOP  ·  CIRCUIT  ·  TIER C", "time_text": "3:05.4", "best_text": "0:58.9", "stars": 2, "score": 61480, "dd": 2816, "place_dd": 1200, "drift_dd": 860, "first_win_dd": 500, "clean": true, "clean_dd": 256,
				"xp": 240, "style_mult": 1.0, "level_before": 8, "xp_before": 100, "xp_after": 20, "levels": [{"level": 9, "dd": 30, "gold": 0, "tickets": 0}],
				"unlocks": ["B"], "lines": []}, false))
			return r
		"pause":
			return PauseMenu.new()
		"roulette":
			var sh := ShopScreen.new()
			sh._tab = "roulette"
			return sh
		"customize":
			var sh2 := ShopScreen.new()
			sh2._tab = "customize"
			return sh2
	if name.begins_with("story"):
		var cm := CampaignMap.new()
		if name == "story_last":
			cm.start_event = "6-4"
		return cm if name != "story_card" else StoryCard.new("1-3_before")
	if name.begins_with("quick"):
		var es := EventSelect.new()
		if name != "quick":
			es.start_map = "city" if name == "quick_route" else "suburban"
			es.start_route = "bridge_run" if name == "quick_route" else "pursuit"
			es.start_tier = "F"
		return es
	if name == "prdlg" or name == "prdlg_tier":   # the King prompt over the quest board
		var qb := QuestBoard.new()
		qb.ready.connect(func() -> void:
			var q: Dictionary = (Config.quests.quests as Array).filter(func(x: Dictionary) -> bool: return x.mode == "tier_king_duel")[1 if name == "prdlg_tier" else 0]
			qb._ask_loaner(q, Quests.vehicle_ok(GameState.profile, q)))
		return qb
	if name == "daily":
		return DailyScreen.new()
	if name == "trials":
		return TimeTrialScreen.new()
	if name.begins_with("online"):
		var os := OnlineScreen.new()
		os.page = name.trim_prefix("online_") if name != "online" else "home"
		return os
	if name == "driver_editor":
		return DriverEditor.new()
	if name.begins_with("trophies"):
		TrophiesScreen.tab = int(name.trim_prefix("trophies_"))
		return TrophiesScreen.new()
	if name.begins_with("shop_"):   # one tab of the Workshop
		var tab := ShopScreen.new()
		tab.start_tab = name.trim_prefix("shop_")
		return tab
	return null
