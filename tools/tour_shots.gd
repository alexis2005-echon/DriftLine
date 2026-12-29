extends Node
## Dev tool: the menu tour in the real game, one picture per step. Needs a renderer (not --headless):
##   godot --path . res://tools/tour_shots.tscn -- shots=<folder>


func _ready() -> void:
	GameState.save_path = "user://save_bot.json"   # never the real save
	GameState.reset_progress()
	var out := "user://"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("shots="):
			out = a.substr(6)
	var p := GameState.profile
	Ftue.complete_tutorial(p, Config.tutorial, false)
	for id: String in LessonRule.ids():
		Story.mark(p, Ftue.lesson_mark(id))
	Ftue.finish_course(p, Config.tutorial, false)
	var main: Node = load("res://scripts/main.gd").new()
	add_child(main)
	var shown := -1
	for frame in 20000:
		await get_tree().process_frame
		var tour: ShopTour = main._tour
		if tour == null:
			if shown >= 0:
				break
			continue
		if main._busy or main._splash != null:
			continue
		var found := tour.targets()
		if found.is_empty() or tour.step().get("tap", false) and not tour._hooked.has(found[0]):
			continue
		for i in 30:   # let the screen settle
			await get_tree().process_frame
		if not is_instance_valid(tour):
			break
		found = tour.targets()
		if found.is_empty():
			continue
		await RenderingServer.frame_post_draw
		shown = tour.i
		get_viewport().get_texture().get_image().save_png("%s/tour_%02d.png" % [out, tour.i + 1])
		if tour.step().get("tap", false):
			(found[0] as BaseButton).pressed.emit()
		else:
			tour.advance()
		for i in 3:
			await get_tree().process_frame
	get_tree().quit()
