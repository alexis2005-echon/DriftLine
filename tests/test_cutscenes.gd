extends GutTest
## GDM-28 films: they fit the story they stand for.


func test_a_story_film_shows_every_line_once_on_the_route_of_its_event() -> void:
	for f: Dictionary in Cutscenes.config().films:
		if not f.has("scenes"):
			continue
		var used: Array = []
		for s: Dictionary in f.shots:
			for l: Dictionary in s.get("say", []):
				used.append(int(l.line))
		used.sort()
		assert_eq(used, range(Cutscenes.lines(f).size()), "%s: every line once" % f.id)
		var first := str(f.scenes[0])
		var event := first.trim_suffix("_before").trim_suffix("_after")
		if first.ends_with("_open"):
			event = "%s-1" % first.substr(2, 1)
		if first != "prologue":
			assert_eq(str(f.track), str(Campaign.event(event).route), "%s films its own event" % f.id)


func test_every_opening_king_and_jace_duel_has_a_film() -> void:
	for ch: Dictionary in Campaign.config().chapters:
		for e: Dictionary in ch.events:
			assert_eq(not Cutscenes.of_scene(str(e.id) + "_before").is_empty(), str(e.type) in ["duel", "touge"], e.id)
	for no in range(1, 7):
		assert_false(Cutscenes.of_scene("ch%d_open" % no).is_empty())
		assert_false(Cutscenes.look(str(Campaign.config().chapters[no - 1].king)).is_empty())


func test_steps_mix_films_and_cards() -> void:
	assert_eq(Cutscenes.steps(["ch1_open", "1-1_before"], true), [{"film": "ch1_open", "scenes": ["ch1_open"]}, {"card": "1-1_before"}] as Array[Dictionary])
	assert_eq(Cutscenes.steps(["6-K_after", "ch6_close"], true).size(), 1, "the ending covers both")
	assert_false(Cutscenes.has_film(Cutscenes.steps(["ch1_open"], false)), "setting off: cards")


func test_songs_and_sounds_are_in_the_build() -> void:
	var preset := FileAccess.get_file_as_string("res://export_presets.cfg")
	for f: Dictionary in Cutscenes.config().films:
		var songs: Array = [f.get("music", {})] + (f.shots as Array).map(func(s: Dictionary) -> Dictionary: return s.get("music", {}))
		for m: Dictionary in songs:
			if not m.is_empty():
				assert_true(ResourceLoader.exists("res://assets/audio/music/%s.ogg" % m.file), str(m.file))
				assert_false(preset.contains(str(m.file)), "%s is not left out of the export" % m.file)
		for s: Dictionary in f.shots:
			for x: Array in s.get("sfx", []):
				assert_true(ResourceLoader.exists("res://assets/audio/cutscene/%s.wav" % x[1]) or ResourceLoader.exists("res://assets/audio/%s.wav" % x[1]), str(x[1]))


func test_a_race_gives_its_cars_back_after_a_film() -> void:
	var d := RaceDirector.new()
	d.hold = true
	add_child_autofree(d)
	var e := Campaign.event("1-K")
	await d.setup.callv(Campaign.race_args(Profile.new_game(1), e, Campaign.choices(Profile.new_game(1), e)[0]))
	var at := d.rivals[0].model.pos
	var smoke := d.rivals[0]._smoke
	var film := CutscenePlayer.new()
	add_child(film)
	await film.prepare("1-K_before", d.film_ctx())
	d.film_mode(true)
	assert_eq(film.cars.king, d.rivals[0])
	film.play()
	film.time = film.length * 0.6
	film._physics_process(0.016)
	assert_ne(d.rivals[0].model.pos, at)
	film.release()
	film.free()
	d.film_mode(false)
	assert_eq(d.rivals[0].model.pos, at, "back on his grid slot")
	assert_eq(d.rivals[0]._smoke, smoke)
	assert_true(d.player.visible and d.rivals[0].visible and d.hud.visible)
	assert_eq(d.get_viewport().get_camera_3d(), d.cam)
	d.begin()
	assert_eq(d.state, RaceDirector.State.COUNTDOWN)
