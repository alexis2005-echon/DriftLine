extends GutTest
## UI-18: splash time line, first and last layout, Reduced motion, launch arguments and the brand files.

const BRAND := {
	"icon_store_512": 512, "launcher_main_192": 192, "launcher_adaptive_foreground_432": 432,
	"launcher_adaptive_background_432": 432, "launcher_adaptive_monochrome_432": 432, "android_splash_icon_1152": 1152,
}

var _done := 0


func _open(size := Vector2i(1080, 1920), reduced := false) -> SplashScreen:
	var vp := SubViewport.new()
	vp.size = size
	add_child_autofree(vp)
	var s := SplashScreen.new()
	s.reduced = reduced
	vp.add_child(s)
	_done = 0
	s.finished.connect(func() -> void: _done += 1)
	s.begin()
	s.set_process(false)   # the test owns the clock
	return s


func _tap() -> InputEventScreenTouch:
	var e := InputEventScreenTouch.new()
	e.pressed = true
	return e


func test_the_time_line_ends_at_2_6_seconds() -> void:
	var s := _open()
	s.advance(2.55)
	assert_eq(_done, 0, "still running just before the end")
	s.advance(0.1)
	s.advance(0.1)
	assert_eq(_done, 1, "finished once")


func test_a_tap_ends_it_early() -> void:
	var s := _open()
	s.advance(0.5)
	s._input(_tap())
	s.advance(0.1)
	assert_eq(_done, 0, "the fade takes 0.15 s")
	s.advance(0.06)
	assert_eq(_done, 1)


func test_the_first_frame_matches_the_icon_layout() -> void:
	var s := _open()
	assert_almost_eq(s.stage.scale.x, 0.57, 0.001, "desktop fallback")
	var centre: Vector2 = s.stage.get_global_transform() * Vector2(560, 520)   # the middle of the Android icon
	assert_almost_eq(centre.x, 540.0, 0.5)
	assert_almost_eq(centre.y, 960.0, 0.5)
	assert_false(s.word.visible)
	assert_eq(s.puffs.filter(func(p: Sprite2D) -> bool: return p.visible).size(), 3)
	assert_almost_eq(s.car.rotation, 0.0, 0.001)
	assert_almost_eq(s.car.scale.x * 1024.0, 640.0, 0.5)
	assert_eq(s.car.position, Vector2(690, 440), "where the icon art has it")
	# 288 dp on a 420 dpi phone 1080 wide is 756 px for 1330 units
	assert_almost_eq(SplashScreen.icon_scale(420.0, 1080.0, 1080.0), 756.0 / 1330.0, 0.0001)


func test_the_final_layout_keeps_the_wordmark_inside_the_screen() -> void:
	for size in [Vector2i(1080, 1920), Vector2i(2340, 1080), Vector2i(2520, 1080), Vector2i(2340, 1316)]:
		var s := _open(size)
		s.advance(1.7)
		var r: Rect2 = s.word.get_global_transform() * s.word.get_rect()
		assert_true(s.word.visible)
		assert_true(Rect2(Vector2.ZERO, Vector2(size)).encloses(r), "%s at %s" % [r, size])


func test_reduced_motion_uses_no_zoom_or_shake() -> void:
	var s := _open(Vector2i(1080, 1920), true)
	var scales := {}
	var turns := {}
	var word_x := {}
	for i in 30:
		s.advance(0.05)
		assert_eq(s.canvas.position, Vector2.ZERO, "no shake")
		scales[snappedf(s.stage.scale.x, 0.001)] = true
		turns[snappedf(s.car.rotation, 0.001)] = true
		if s.word.visible:
			word_x[s.word.position.x] = true
	assert_eq(scales.size(), 2, "the icon and the final layout, nothing between")
	assert_eq(turns.size(), 1, "no wobble")
	assert_eq(word_x.size(), 1, "no sliding")
	assert_eq(_done, 1, "0.5 s icon + 0.8 s still + 0.2 s fade")


func test_launch_arguments_skip_it_and_splash_1_forces_it() -> void:
	assert_true(SplashScreen.wanted(PackedStringArray()))
	assert_false(SplashScreen.wanted(PackedStringArray(["mode=circuit"])))
	assert_false(SplashScreen.wanted(PackedStringArray(["bot=1"])))
	assert_true(SplashScreen.wanted(PackedStringArray(["splash=1"])))
	assert_true(SplashScreen.wanted(PackedStringArray(["mode=circuit", "splash=1"])))


func test_every_brand_file_named_in_the_settings_exists_at_the_right_size() -> void:
	var named: Array[String] = []
	for file in ["res://project.godot", "res://export_presets.cfg"]:
		var cfg := ConfigFile.new()
		assert_eq(cfg.load(file), OK, file)
		for section in cfg.get_sections():
			for key in cfg.get_section_keys(section):
				var v: Variant = cfg.get_value(section, key)
				if v is String and v.begins_with("res://assets/ui/brand/") and not named.has(v):   # both Android presets name the same files
					named.append(v)
	assert_eq(named.size(), 6, "icon, boot splash, launcher icons, Android splash icon, each file once: " + str(named))
	for path in named:
		var key: String = path.get_file().get_basename()
		assert_true(BRAND.has(key), "expected brand file " + key)
		assert_true(ResourceLoader.exists(path), path)
		if ResourceLoader.exists(path) and BRAND.has(key):
			assert_eq((load(path) as Texture2D).get_size(), Vector2(BRAND[key], BRAND[key]), path)
