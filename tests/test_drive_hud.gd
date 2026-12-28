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


## Gauge only: the number climbs at a quarter of the real rate, the car is not touched.
func test_the_gauge_climbs_at_a_quarter_of_the_real_rate() -> void:
	var g: SpeedGauge = add_child_autofree(SpeedGauge.new())
	var real := 0.0
	for i in 40:   # 2 s, 0 to 100 km/h
		real += 2.5
		g.follow(real, 0.05)
	assert_between(g.speed_kmh, 24, 26)


func test_the_gauge_still_reaches_the_top_speed_and_never_passes_it() -> void:
	var g: SpeedGauge = add_child_autofree(SpeedGauge.new())
	for i in 2000:   # 100 s flat out
		g.follow(200.0, 0.05)
		assert_lte(g.speed_kmh, 200)
	assert_eq(g.speed_kmh, 200)


func test_braking_shows_at_once() -> void:
	var g: SpeedGauge = add_child_autofree(SpeedGauge.new())
	for i in 2000:
		g.follow(200.0, 0.05)
	g.follow(100.0, 0.05)
	assert_eq(g.speed_kmh, 100)
	g.follow(0.0, 0.05)
	assert_eq(g.speed_kmh, 0)


## The dash in the cockpit view is a speedometer too: same rule as the HUD number.
func test_the_cockpit_dash_lags_like_the_hud_number() -> void:
	var track := Track.new()
	add_child_autofree(track)
	track.load_from(Config.track_data("city:downtown_loop"), false, false)
	var car := CarController.new()
	add_child_autofree(car)
	car.setup(track, 1, true)
	var rig := CameraRig.new()
	add_child_autofree(rig)
	rig.set_physics_process(false)   # driven by hand
	rig.view = "cockpit"
	rig.apply_config(Config.physics.camera)
	rig.target = car
	car.model.vel = Vector2.ZERO
	rig._physics_process(0.05)
	for i in 40:   # 2 s, 0 to 100 km/h
		car.model.vel = Vector2(0.0, -(i + 1) * 2.5 / 3.6)
		rig._physics_process(0.05)
	assert_between(int(rig.cockpit._speed.text), 24, 26)
	for e in get_errors():
		e.handled = true
