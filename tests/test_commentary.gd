extends GutTest
## Closed Circuit commentary: what is said follows what happened, when it happened, one line at a time.


## Two cars for 40 s: the player passes rival 1 at 10 s, starts the final lap at 20 s, hits a wall at 28 s and wins.
func _race() -> RaceRecording:
	var r := RaceRecording.new()
	r.setup(2, 20.0, 2.0)
	r.info = {"laps": 2, "field": 2, "car": 1, "rivals": ["rafi"]}
	var x := 0.0
	for k in 801:
		var t := k / 20.0
		var v := 30.0 if t < 28.0 else 5.0 if t < 30.0 else 25.0
		x += v / 20.0
		r.note_counts(t, 0, 1 if t >= 28.0 else 0, 0)
		r.begin(t)
		r.set_car(0, Vector2(x, 0), PI * 0.5, 0.0, 0)
		r.set_car(1, Vector2(x + (40.0 if t < 10.0 else -40.0), 0), PI * 0.5, 0.0, 0)
		r.note(t, RaceRecording.N_PLACE, 0, 2 if t < 10.0 else 1)
		r.note(t, RaceRecording.N_AHEAD, 1, -1 if t < 10.0 else 1)
		if t >= 20.0:
			r.note(t, RaceRecording.N_LAP, 0, 1)
	r.note(40.0, RaceRecording.N_FINISH, 0, 1)
	return r


func _find(events: Array[Dictionary], kind: String) -> Array:
	return events.filter(func(e: Dictionary) -> bool: return e.kind == kind)


func test_story_reads_the_race() -> void:
	var r := _race()
	var events := ReplayStory.build(r, 2)
	var lead := _find(events, ReplayStory.LEAD)
	assert_eq(lead.size(), 1)
	assert_between(float(lead[0].t), 10.0, 11.5, "not before it is seen")
	assert_eq(_find(events, ReplayStory.FINAL).size(), 1)
	assert_between(float(_find(events, ReplayStory.CRASH)[0].t), 27.9, 29.0)
	assert_eq(int(_find(events, ReplayStory.FINISH)[0].value), 1)


func test_cues_match_the_events() -> void:
	var r := _race()
	var cues := Commentary.build(ReplayStory.build(r, 2), r, r.info, r.end_time())
	var keys: Array = cues.map(func(c: Dictionary) -> String: return c.key)
	for want: String in ["start", "car_1", "lead_take", "final_lap", "place_1", "crash_big", "win", "outro_win"]:
		assert_has(keys, want)
	for not_said: String in ["pass_rafi", "finish_2", "lap_2", "place_2", "wrecked"]:
		assert_does_not_have(keys, not_said, "nothing that did not happen")
	for c in cues:
		assert_true(float(c.t) <= r.end_time())


func test_one_line_at_a_time_on_time_and_the_finish_is_said() -> void:
	var r := _race()
	var talk := Commentary.new()
	talk.setup(Commentary.build(ReplayStory.build(r, 2), r, r.info, r.end_time()), 3)
	for speed: float in [0.25, 1.0, 2.0]:
		talk.seek(-1.0)
		var t := 0.0
		var left := 0.0
		var prio := -1
		var said: Array[String] = []
		var real := 0.0
		while real < 40.0 / speed + 15.0:
			left -= 0.05
			if left <= 0.0:
				prio = -1
			var cue := talk.tick(t, speed, prio)
			if not cue.is_empty():
				assert_true(prio < 0 or int(cue.prio) >= prio + Commentary.INTERRUPT, "only something bigger cuts in")
				assert_true(t >= float(cue.t) - 0.001, "not ahead of the picture")
				if int(cue.prio) < Commentary.NEWS + 10:
					assert_true(t - float(cue.t) <= float(cue.late) * maxf(speed, 1.0) + 0.1, "%s late" % cue.key)
				said.append(str(cue.key))
				prio = int(cue.prio)
				left = float(talk.pick(str(cue.key)).duration)
			t = minf(t + 0.05 * speed, 40.0)
			real += 0.05
		for want: String in ["start", "lead_take", "final_lap", "win"]:
			assert_has(said, want, "%sx" % speed)


func test_every_line_has_a_voice_and_they_do_not_repeat() -> void:
	var events: Dictionary = Commentary.config().events
	var missing: Array[String] = []
	for key: String in events:
		for clip: Dictionary in events[key]:
			if not ResourceLoader.exists(CommentaryPlayer.DIR + str(clip.file)) or float(clip.duration) <= 0.0:
				missing.append(str(clip.file))
	assert_eq(missing, [] as Array[String])
	for id: int in Config.cars.keys() if Config.get("cars") is Dictionary else []:
		assert_has(events, "car_%d" % id)
	var talk := Commentary.new()
	talk.setup([] as Array[Dictionary], 1)
	var seen := {}
	for i in (events.win as Array).size():
		seen[talk.pick("win").file] = true
	assert_eq(seen.size(), (events.win as Array).size(), "every version before a repeat")


func test_seek_skips_what_is_behind() -> void:
	var r := _race()
	var talk := Commentary.new()
	talk.setup(Commentary.build(ReplayStory.build(r, 2), r, r.info, r.end_time()), 3)
	talk.seek(25.0)
	assert_eq(talk.tick(25.0, 1.0, -1), {}, "the pass and the start are gone")
