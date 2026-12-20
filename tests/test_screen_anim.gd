extends GutTest
## Screen entrance animation styles and screen music mapping.


func test_offsets_per_style() -> void:
	var s := Vector2(1000, 2000)
	assert_eq(ScreenAnim.offset_for("slide_right", s), Vector2(120, 0))
	assert_eq(ScreenAnim.offset_for("slide_left", s), Vector2(-120, 0))
	assert_eq(ScreenAnim.offset_for("rise", s), Vector2(0, 240))
	assert_eq(ScreenAnim.offset_for("drop", s), Vector2(0, -240))
	assert_eq(ScreenAnim.offset_for("", s), Vector2.ZERO)


func test_every_screen_has_an_entrance_and_a_music_track_in_data() -> void:
	var fb: Dictionary = JsonData.load_file("res://data/feedback.json")
	for screen in ["menu", "events", "garage", "shop", "quests", "settings"]:
		assert_true(fb.screen_anim.has(screen), "anim for " + screen)
		assert_true(fb.audio.screen_music.has(screen), "music for " + screen)
		assert_true(ResourceLoader.exists("res://assets/audio/%s.wav" % fb.audio.screen_music[screen]), "file for " + screen)
