extends GutTest
## Race versus menu track choice, and the listed tracks exist.

var _audio: Dictionary = JsonData.load_file("res://data/feedback.json").audio


func test_race_and_menu_track_choice() -> void:
	var counts := {}
	var tracks: Dictionary = _audio.music_tracks
	assert_eq(AudioMap.next_track("menu", "", counts, _audio), tracks.menu[0])
	assert_eq(AudioMap.next_track("menu", "menu", counts, _audio), "", "screen to screen keeps the song")
	assert_eq(AudioMap.next_track("race", "menu", counts, _audio), tracks.race[0])
	assert_eq(AudioMap.next_track("menu", "race", counts, _audio), tracks.menu[1 % tracks.menu.size()], "back from a race: next menu song")
	assert_eq(AudioMap.next_track("race", "menu", counts, _audio), tracks.race[1])
	assert_eq(AudioMap.next_track("race", "race", counts, _audio), tracks.race[2 % tracks.race.size()], "a retry moves on too")
	assert_eq(AudioMap.next_track("pursuit", "menu", counts, _audio), tracks.pursuit[0])
	assert_eq(AudioMap.next_track("results", "pursuit", counts, _audio), tracks.results[0])
	assert_ne(AudioMap.next_track("menu", "results", counts, _audio), "", "leaving Results brings the menu song back")


func test_listed_tracks_load_and_loop() -> void:
	for mode: String in _audio.music_tracks:
		for track: String in _audio.music_tracks[mode]:
			var s := AudioManager.load_sound(track) as AudioStreamOggVorbis
			assert_not_null(s, track)
			assert_true(s.loop, track + " loops")
			assert_almost_eq(s.loop_offset, float(_audio.music_loop_from_s.get(track, 0.0)), 0.001, track + " loop point")
			assert_lt(s.loop_offset, s.get_length() - 30.0, track + " loops a real stretch")
