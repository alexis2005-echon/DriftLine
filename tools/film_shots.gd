extends Node
## Dev tool: pictures from the chase films, to look them over. Needs a renderer (not --headless):
##   godot --path . --fixed-fps 60 res://tools/film_shots.tscn -- shots=<folder> [parked=1] [track=map:route]


func _ready() -> void:
	GameState.save_path = "user://save_bot.json"   # never the real save
	GameState.reset_progress()
	var args := {}
	for a in OS.get_cmdline_user_args():
		args[a.get_slice("=", 0)] = a.get_slice("=", 1)
	var out := str(args.get("shots", "user://"))
	ChaseFilm.parked_next = args.get("parked", "0") == "1"
	var d := RaceDirector.new()
	d.hold = true
	add_child(d)
	await d.setup("pursuit", 1, {}, {"track": str(args.get("track", "city:pursuit")), "tier": "F"})
	d.begin()
	await _capture(d, out, "start", [1.0, 2.5, 3.6, 4.9, 6.6, 7.7])
	for i in 60:
		await get_tree().process_frame
	d._play_chase_film(func(film: ChaseFilm) -> void:
		film.takedown(d.rivals[0], d.player, true, true, d._suspect_look(0), false), func() -> void: pass)
	await _capture(d, out, "take", [0.8, 2.2, 3.4, 4.8, 6.6, 8.6])
	get_tree().quit()


func _capture(d: RaceDirector, out: String, name: String, at: Array) -> void:
	var film := d.chase_film
	for k in at.size():
		while is_instance_valid(film) and film.time < float(at[k]):
			await get_tree().physics_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s_%d.png" % [out, name, k])
	while d.chase_film != null:
		await get_tree().process_frame
