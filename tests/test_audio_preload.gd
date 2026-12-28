extends GutTest
## AUD-01: no sound effect is read from storage in the middle of a race.


func test_every_sound_effect_is_loaded_at_startup() -> void:
	var missing: Array[String] = []
	var seen := 0
	for file: String in ResourceLoader.list_directory(AudioManager.DIR):
		if file.get_extension() in ["wav", "ogg", "mp3"] and not file.begins_with("music_"):
			seen += 1
			if not AudioManager._cache.has(file.get_basename()):
				missing.append(file)
	assert_gt(seen, 20, "the effects are found")
	assert_eq(missing, [] as Array[String])
