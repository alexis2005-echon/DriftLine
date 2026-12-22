extends Node
## Renders each menu screen for a few frames so Movie Maker (or a person) can look at it. It runs as a scene so the
## autoloads exist. Use with a renderer (not --headless):
##   godot --path . --write-movie shots/s.png --fixed-fps 30 --quit-after 400 res://tests/smoke/screen_smoke.tscn
## screens=room_shop,room_garage,room_race,room_events,room_driver,events,garage,shop,quests,settings,results selects some of them; each shows for 20 frames.

const FRAMES := 20


func _ready() -> void:
	var want := ["room_shop", "room_garage", "room_race", "room_events", "room_driver", "events", "garage", "shop", "quests", "settings", "results"]
	for a in OS.get_cmdline_user_args():
		if a.begins_with("screens="):
			want = a.substr(8).split(",")
	for name in want:
		var screen: Node = _make(name)
		if screen == null:
			continue
		add_child(screen)
		for i in (FRAMES * 3 if name == "results" else FRAMES):
			await get_tree().process_frame
		print("SCREEN %s shown" % name)
		screen.queue_free()
		await get_tree().process_frame
	print("SCREENS done")
	get_tree().quit(0)


func _make(name: String) -> Node:
	match name:
		"room_shop", "room_garage", "room_race", "room_events", "room_driver":
			var hub := HubScreen.new()
			hub.room = name.trim_prefix("room_")
			return hub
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
	return null
