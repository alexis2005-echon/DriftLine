extends GutTest
## SYS-10 paced loading, UI-20 prompts, SYS-05 engine sound across a restart.


func after_each() -> void:
	LoadPacer.stop()
	if ConfirmPrompt.current != null:
		ConfirmPrompt.current.close(false)
	get_tree().paused = false


func _race(kept: Track = null) -> RaceDirector:
	var d := RaceDirector.new()
	d.bot_enabled = true
	d.kept_track = kept
	add_child(d)
	await d.setup("testdrive", 1)
	return d


func test_engine_keeps_running_when_the_old_race_is_freed_after_the_new_one_started() -> void:
	var old := await _race()
	var again := await _race()
	assert_true(AudioManager._engine.running)
	old.free()
	assert_true(AudioManager._engine.running, "the old race must not stop the new one's engine")
	again.free()
	assert_false(AudioManager._engine.running, "its own race does")


func test_a_restart_takes_over_the_built_track() -> void:
	var old := await _race()
	var t := old.track
	var again := await _race(old.release_track())
	old.free()
	assert_eq(again.track, t)
	assert_true(is_instance_valid(t))
	again.free()


func test_a_changed_quality_builds_the_track_again() -> void:
	var old := await _race()
	var t := old.release_track()
	t.set_meta("key", "another quality")
	var again := await _race(t)
	assert_ne(again.track, t)
	old.free()
	again.free()


func test_paced_build_gives_the_same_map_as_a_plain_one() -> void:
	var data := Config.track_data("suburban:pursuit")
	var plain := Track.new()
	add_child_autofree(plain)
	plain.load_from(data)
	assert_false(plain.build_stats.is_empty(), "without a pacer it is built when the call returns")
	var pacer := LoadPacer.start()
	var paced := Track.new()
	add_child_autofree(paced)
	await paced.load_from(data)
	LoadPacer.stop()
	assert_gt(pacer.longest_ms, 0, "it gave frames away")
	for k: String in ["terrain_tris", "tree_count", "prop_count", "building_count", "lamp_tris", "grass_count"]:
		assert_eq(paced.build_stats[k], plain.build_stats[k], k)
	assert_eq(paced.terrain.heights, plain.terrain.heights)
	assert_eq(paced.terrain.cliff, plain.terrain.cliff)


func test_prompt_pauses_and_only_yes_acts() -> void:
	var hits := [0]
	var act := func() -> void: hits[0] += 1
	ConfirmPrompt.ask(self, "Leave?", "Text", "Leave", "Stay", act)
	assert_true(get_tree().paused)
	assert_true(ConfirmPrompt.close_top(), "Android back closes it")
	assert_eq(hits[0], 0)
	assert_false(get_tree().paused)
	assert_false(ConfirmPrompt.close_top())
	ConfirmPrompt.ask(self, "Leave?", "Text", "Leave", "Stay", act).close(true)
	assert_eq(hits[0], 1)
