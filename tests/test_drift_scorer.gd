extends GutTest
## GDM-05 scoring + GDM-06 boost meter. Pure logic only.

const DT := 1.0 / 60.0


func test_points_per_tick_is_beta_times_speed_times_dt_times_combo() -> void:
	var s := DriftScorer.new()
	var pts := s.tick(20.0, 20.0, true, 0.1)
	assert_almost_eq(pts, 20.0 * 20.0 * 0.1 * 1.0, 0.001)


func test_three_second_drift_gives_combo_3_and_caps_at_5() -> void:
	var s := DriftScorer.new()
	for i in 180:
		s.tick(25.0, 20.0, true, DT)
	assert_eq(s.combo, 3)
	assert_gt(s.pending, 0.0)
	for i in 60 * 9:
		s.tick(25.0, 20.0, true, DT)
	assert_eq(s.combo, 5, "caps at x5")


func test_link_keeps_combo_then_two_seconds_idle_banks_points() -> void:
	var s := DriftScorer.new()
	for i in 180:
		s.tick(25.0, 20.0, true, DT)
	for i in 30:   # 0.5 s gap < 0.8 s keeps the combo
		s.tick(0.0, 20.0, false, DT)
	s.tick(25.0, 20.0, true, DT)
	assert_eq(s.combo, 3)
	var pending := s.pending
	for i in 125:   # a hair over 2 s without drift
		s.tick(0.0, 20.0, false, DT)
	assert_eq(s.combo, 0)
	assert_eq(s.pending, 0.0)
	assert_almost_eq(s.banked, pending, 0.001)
	assert_almost_eq(s.dd_bonus(), pending / 20.0, 0.001)


func test_boost_needs_a_turbo_part() -> void:
	var b := BoostMeter.new()
	assert_false(b.equipped())
	b.add_points(b.points_for_full * 2.0)
	assert_eq(b.meter, 0.0, "no turbo: drifting never fills a boost meter")
	b.meter = 1.0
	assert_false(b.try_fire(), "no turbo: cannot fire even with a full meter")
	assert_false(b.is_active())


func test_boost_full_meter_fires_for_2_75s_with_turbo_tier_1_empty_does_nothing() -> void:
	var b := BoostMeter.new()
	b.turbo_tier = 1
	assert_false(b.try_fire(), "empty meter: tap does nothing")
	assert_false(b.is_active())
	assert_gt(b.flash_left, 0.0, "bar flashes")
	b.add_points(b.points_for_full)
	assert_true(b.try_fire())
	for i in 156:   # 2.6 s
		b.tick(DT)
	assert_true(b.is_active())
	for i in 12:    # 2.8 s total (2.5 s + 0.25 s for turbo tier 1)
		b.tick(DT)
	assert_false(b.is_active())
