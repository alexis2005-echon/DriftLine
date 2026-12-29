extends Node
## Dev tool: what the race HUD costs in draw calls. It runs one circuit race on Low with a bot and, at a few moments,
## reads the draw calls with the HUD shown and with every 2D layer of the race hidden. Needs a renderer (not --headless):
##   godot --path . --fixed-fps 60 res://tools/hud_calls.tscn
## After --: shots=<folder> saves a picture at each moment, ctl=tap|wheel|tilt, left=1 for the left-handed layout.

const AT_S: Array[float] = [8.0, 14.0, 20.0]


func _ready() -> void:
	GameState.save_path = "user://save_bot.json"   # never the real save
	GameState.reset_progress()
	GameState.profile.settings["quality"] = "low"
	var args := {}
	for a in OS.get_cmdline_user_args():
		args[a.get_slice("=", 0)] = a.get_slice("=", 1)
	GameState.profile.settings["control_type"] = args.get("ctl", "tap")
	GameState.profile.settings["left_handed"] = args.get("left", "") == "1"
	Prefs.apply_all()
	var d := RaceDirector.new()
	d.bot_enabled = true
	add_child(d)
	d.setup("circuit", GameState.profile.active_car, {}, {"track": "suburban:hilltop_loop", "tier": "F"})
	var sum := 0.0
	var clock := 0.0
	for at in AT_S:
		while clock < at:
			await get_tree().process_frame
			clock += 1.0 / 60.0
		var with := await _calls()
		if args.has("shots"):
			get_viewport().get_texture().get_image().save_png("%s/hud_%s_%d.png" % [args.shots, args.get("ctl", "tap"), int(at)])
		var layers: Array = d.find_children("*", "CanvasLayer", true, false).filter(func(n: CanvasLayer) -> bool: return n.visible)
		for l: CanvasLayer in layers:
			l.visible = false
		var without := await _calls()
		for l: CanvasLayer in layers:
			l.visible = true
		sum += with - without
		print("HUD at %.0f s: %d draw calls with, %d without, HUD %d" % [at, with, without, with - without])
	print("HUD average %.1f draw calls on low" % (sum / AT_S.size()))
	get_tree().quit()


func _calls() -> int:
	get_tree().paused = true
	for i in 3:
		await RenderingServer.frame_post_draw
	var out := int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	get_tree().paused = false
	return out
