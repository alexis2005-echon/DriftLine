extends GutTest
## Race versus menu track choice, and the listed tracks exist.

var _audio: Dictionary = JsonData.load_file("res://data/feedback.json").audio


func test_race_and_menu_track_choice() -> void:
	var counts := {}
	var tracks: Dictionary = _audio.music_tracks
	assert_eq(AudioMap.next_track("menu", "", counts, _audio), tracks.menu[0])
	assert_eq(AudioMap.next_track("menu", "menu", counts, _audio), "", "screen to screen keeps the song")
	assert_eq(AudioMap.next_track("race", "menu", counts, _audio), tracks.race[0])
	assert_eq(AudioMap.next_track("menu", "race", counts, _audio), tracks.menu[1], "back from a race: other menu song")
	assert_eq(AudioMap.next_track("race", "menu", counts, _audio), tracks.race[1])
	assert_eq(AudioMap.next_track("race", "race", counts, _audio), tracks.race[0], "a retry alternates too")


func test_listed_tracks_load_and_loop() -> void:
	for mode: String in _audio.music_tracks:
		for track: String in _audio.music_tracks[mode]:
			var s := AudioManager.load_sound(track) as AudioStreamOggVorbis
			assert_not_null(s, track)
			assert_true(s.loop, track + " loops")
