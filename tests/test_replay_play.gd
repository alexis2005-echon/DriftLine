extends GutTest
## A real Closed Circuit race, then its replay: the TV cameras run, the commentator speaks, pause, seek and speed work,
## and another map's replay has no commentator.


func _race(route: String) -> RaceDirector:
	var d := RaceDirector.new()
	add_child(d)
	await d.setup("circuit", 1, {}, {"track": route, "tier": "F"})
	d._go()
	await wait_physics_frames(240)
	d._finish_race()
	await wait_physics_frames(2)
	d.open_replay()
	return d


func test_closed_circuit_replay_with_commentary() -> void:
	var keep := bool(Prefs.get_s("replay_commentary"))
	Prefs.set_s("replay_commentary", true)
	var d: RaceDirector = await _race("closed_circuit:closed_circuit_lap")
	var r := d._replay
	assert_not_null(r.commentary)
	await wait_physics_frames(30)
	assert_ne(r.commentary.subtitle(), "", "the start is called")
	assert_eq(r.camera_mode, ReplayPlayer.TV)
	assert_false(r.director.shot.is_empty())

	r.set_playing(false)
	await wait_physics_frames(5)
	assert_true(r.commentary._voice.stream_paused or not r.commentary._voice.playing, "paused with the picture")
	r.set_playing(true)
	d.pause_for_focus_loss()
	assert_false(r.playing, "a call or the home button stops the replay")
	r.set_playing(true)
	for speed: float in [2.0, 0.25, 1.0]:
		r.speed = speed
		await wait_physics_frames(20)
	r.seek(r.rec.end_time() - 0.2)
	assert_eq(r.commentary.subtitle(), "", "a skip stops the line")
	await wait_physics_frames(60)
	assert_string_contains(str(r.commentary.logic.cues.map(func(c: Dictionary) -> String: return c.key)), "finish_" if ReplayStory.place_at(r.rec, r.rec.end_time()) > 1 else "win")
	assert_ne(r.commentary.subtitle(), "", "the finish is called after the picture stands")

	for mode in ReplayPlayer.CHOPPER:
		r.set_camera(mode)
		await wait_physics_frames(5)
	Prefs.set_s("replay_commentary", false)
	await wait_physics_frames(2)
	assert_eq(r.commentary.subtitle(), "")
	d.close_replay()
	Prefs.set_s("replay_commentary", keep)
	d.queue_free()
	await wait_process_frames(3)
	_forgive()


func test_no_commentary_on_another_map() -> void:
	var d: RaceDirector = await _race("city:downtown_loop")
	assert_null(d._replay.commentary)
	await wait_physics_frames(30)
	d.close_replay()
	d.queue_free()
	await wait_process_frames(3)
	_forgive()


func _forgive() -> void:
	for e in get_errors():   # no renderer: materials cannot be read
		if e.is_engine_error():
			e.handled = true
