extends GutTest
## GDM-09 bust meter, SYS-03 AI target speed, results payout. Pure logic only.


func test_bust_fills_close_and_in_line_drains_when_far_escape_fills_beyond_ring() -> void:
	var b := BustMeter.new()
	for i in 60:   # 1 s at 6 m behind the suspect
		b.update(6.0, true, 1.0 / 60.0)
	assert_gt(b.bust, 0.2)
	var filled := b.bust
	for i in 60:   # 1 s at 20 m: outside the 12 m radius, drains
		b.update(20.0, true, 1.0 / 60.0)
	assert_lt(b.bust, filled)
	for i in 60 * 3:   # close but NOT in line: no fill
		b.update(6.0, false, 1.0 / 60.0)
	assert_eq(b.bust, 0.0)
	for i in 60 * 11:   # beyond 40 m for 11 s
		b.update(60.0, false, 1.0 / 60.0)
	assert_true(b.is_escaped())
	var c := BustMeter.new()
	for i in 60 * 6:
		c.update(5.0, true, 1.0 / 60.0)
	assert_true(c.is_busted())
	# suspect heading north (-z): behind = +z side
	assert_true(BustMeter.in_line_behind(Vector2(0, 10), Vector2.ZERO, 0.0, 40.0))
	assert_false(BustMeter.in_line_behind(Vector2(10, 0), Vector2.ZERO, 0.0, 40.0))


func test_ai_target_speed_from_curvature_skill_and_rubber_band() -> void:
	# R = 25 m, mu 1, allowance 0.25: sqrt(9.81 * 25) * 1.25, x skill 0.8
	var v := AIDriver.target_speed_for(1.0 / 25.0, 1.0, 0.25, 40.0, 0.8)
	assert_almost_eq(v, sqrt(9.81 * 25.0) * 1.25 * 0.8, 0.01)
	# Straight: capped by top speed, then skill
	assert_almost_eq(AIDriver.target_speed_for(0.0, 1.0, 0.25, 27.0, 0.8), 27.0 * 0.8, 0.001)
	# Rubber band: ahead of the player -> slower, behind -> faster, capped by the effect
	assert_lt(AIDriver.rubber_mult(80.0, 80.0, 0.08), 1.0)
	assert_gt(AIDriver.rubber_mult(-80.0, 80.0, 0.08), 1.0)
	assert_almost_eq(AIDriver.rubber_mult(500.0, 80.0, 0.08), 0.92, 0.0001)
	assert_eq(AIDriver.rubber_mult(0.0, 80.0, 0.08), 1.0)


func test_results_payout_place_fraction_drift_bonus_and_xp() -> void:
	var fr := [1.0, 0.7, 0.5, 0.3]
	var first := Payout.race_dd(400.0, 1, fr, 1000.0, 20.0)
	assert_eq(first.place_dd, 400)           # 1st = 100% purse
	assert_eq(first.drift_dd, 50)            # 1000 points / 20
	assert_eq(first.dd, 450)
	assert_eq(Payout.race_dd(400.0, 2, fr, 0.0, 20.0).dd, 280)
	assert_eq(Payout.race_dd(400.0, 3, fr, 0.0, 20.0).dd, 200)
	assert_eq(Payout.race_dd(400.0, 6, fr, 0.0, 20.0).dd, 120)   # others 30%
	# XP = 120 x 1.0 + 2500 / 50
	assert_eq(Payout.race_xp(120.0, 1, [1.0, 0.8, 0.6, 0.5], 2500.0, 50.0), 170)
	assert_eq(Payout.race_xp(120.0, 5, [1.0, 0.8, 0.6, 0.5], 0.0, 50.0), 60)
