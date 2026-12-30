extends GutTest
## Crash feel Step 5: RUB / HIT / CRASH tier mapping, hit-stop rules, popup styles, and Low preset caps.


func after_each() -> void:
	UiTheme.reduced_motion = false


func test_tier_for_closing_speed() -> void:
	var cfg: Dictionary = JsonData.load_file("res://data/feedback.json").crash_tiers
	assert_eq(RaceFeedback.tier_for(0.0, cfg), "rub")
	assert_eq(RaceFeedback.tier_for(2.99, cfg), "rub")
	assert_eq(RaceFeedback.tier_for(3.0, cfg), "hit")
	assert_eq(RaceFeedback.tier_for(8.99, cfg), "hit")
	assert_eq(RaceFeedback.tier_for(9.0, cfg), "crash")
	assert_eq(RaceFeedback.tier_for(25.0, cfg), "crash")


func test_juice_tier_hitstop_respects_reduced_motion_and_ranked() -> void:
	var fb: Dictionary = JsonData.load_file("res://data/feedback.json")
	var j := Juice.new()
	j.configure(fb.juice)
	j.on_impact(0.0)
	assert_false(j.hitstop_active(), "RUB has no hit-stop")
	j.on_impact(0.05)
	assert_almost_eq(j.hitstop_left, 0.05, 0.0001)
	assert_true(j.hitstop_active())
	j.on_impact(0.09)
	assert_almost_eq(j.hitstop_left, 0.09, 0.0001)
	j.time_effects = false
	assert_false(j.hitstop_active(), "ranked keeps hit-stop off")
	j.time_effects = true
	j.reduced_motion = true
	j.hitstop_left = 0.0
	j.on_impact(0.09)
	assert_false(j.hitstop_active(), "reduced motion keeps hit-stop off")


func test_rub_hit_crash_popups_and_caps() -> void:
	assert_lt(int(PopupPool.style("RUB").size), int(PopupPool.style("HIT").size))
	assert_lt(int(PopupPool.style("HIT").size), int(PopupPool.style("CRASH").size))
	for k in ["RUB", "HIT", "CRASH"]:
		assert_true(bool(PopupPool.style(k).penalty), k)
		assert_eq(PopupPool.shape(k), "tri", k)
		assert_true(UiTheme.SCALE.has(int(PopupPool.style(k).size)), k)
	var fb: Dictionary = JsonData.load_file("res://data/feedback.json")
	assert_almost_eq(float(fb.camera_shake_max_m), 1.0, 0.001)
	var lo := Settings.quality("low", JsonData.load_file("res://data/settings.json"))
	assert_eq(int(lo.crash_spark_max), 6)
	assert_eq(int(lo.parts_max), 6)
