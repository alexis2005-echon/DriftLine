extends Node
## Dev tool: a lesson as main runs it, with pictures. Needs a renderer (not --headless):
##   godot --path . --fixed-fps 60 res://tools/lesson_shots.tscn -- shots=<folder> lesson=gutter


func _ready() -> void:
	GameState.save_path = "user://save_bot.json"   # never the real save
	GameState.reset_progress()
	var args := {}
	for a in OS.get_cmdline_user_args():
		args[a.get_slice("=", 0)] = a.get_slice("=", 1)
	var out := str(args.get("shots", "user://"))
	var id := str(args.get("lesson", "gutter"))
	var l := LessonRule.by_id(id)
	var cfg := LessonRule.config()
	var d := RaceDirector.new()
	d.hold = true
	add_child(d)
	await d.setup("circuit", int(cfg.car_id), {}, {"track": str(cfg.track), "tier": "F",
		"ctx": {"kind": "lesson", "lesson": id, "rivals": int(l.rivals), "police": int(l.police), "night": bool(l.night), "laps": 99, "loaner": true}})
	d.begin()
	while d.lesson.card == null:
		await get_tree().process_frame
	await _shot(out, id + "_card")
	d.lesson.card.got_it()
	for i in int(args.get("frames", "240")):
		await get_tree().physics_frame
	await _shot(out, id + "_drive")
	get_tree().quit()


func _shot(out: String, name: String) -> void:
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, name])
