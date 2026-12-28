extends GutTest
## Controls and Parts page 4: speedometer and drive sounds.


func test_rev_blocks_go_green_yellow_red() -> void:
	assert_eq([SpeedGauge.block_color(12), SpeedGauge.block_color(13), SpeedGauge.block_color(16), SpeedGauge.block_color(17)],
		[UiTheme.GREEN_TEXT, UiTheme.GOLD, UiTheme.GOLD, UiTheme.WARN])


func test_gauge_shows_gear_revs_and_hides_the_turbo_bar_without_one() -> void:
	var g: SpeedGauge = add_child_autofree(SpeedGauge.new())
	g.set_drive(0.5, 0, 0, -1.0)
	assert_eq([g.lit, g.gear, g.turbo, g.shifting], [10, 1, -1.0, false])
	g.set_drive(0.45, 1, 1, 0.5)
	assert_eq([g.gear, g.shifting, g.turbo], [2, true, 0.5])


func test_every_drive_sound_is_there() -> void:
	var d: Dictionary = Config.feedback.audio.drive
	for s: String in d.shift + ["turbo_loop", "blowoff", "nitro_loop", "nitro_empty"]:
		assert_not_null(AudioManager.load_sound(s), s)
