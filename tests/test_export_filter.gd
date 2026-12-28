extends GutTest
## PERF-03: folders that only serve development stay out of the APK.


func test_dev_folders_are_not_exported() -> void:
	var cfg := ConfigFile.new()
	assert_eq(cfg.load("res://export_presets.cfg"), OK)
	var filters := str(cfg.get_value("preset.0", "exclude_filter", "")).split(", ")
	for folder: String in ["docs", "Claude outputs", "Proposed-Cutscenes-NIS", "_to_delete", "tools", "tests", "specs"]:
		assert_has(filters, folder + "/*", folder)
