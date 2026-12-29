extends GutTest
## SYS-03 rivals: the racing line, seeded personality, overtaking, following and catch-up.

const ROUTES := ["closed_circuit:closed_circuit_lap", "city:bridge_run"]


func _track(id: String) -> Track:
	var t: Track = add_child_autofree(Track.new())
	t.load_from(TrackGen.track_data(id), false, false)
	return t


func test_the_racing_line_stays_on_the_road_and_is_wider_than_the_centreline() -> void:
	var margin := float(Config.ai.line.edge_margin_m)
	for id: String in ROUTES:
		var t := _track(id)
		var max_off := t.road_width * 0.5 - margin
		t.main.build_line(max_off, int(Config.ai.line.sweeps))
		var worst_line := 0.0
		var worst_centre := 0.0
		for i in t.main.count:
			assert_between(t.main.line_offsets[i], -max_off - 0.001, max_off + 0.001, "%s sample %d" % [id, i])
			worst_line = maxf(worst_line, absf(t.main.line_kappas[i]))
			worst_centre = maxf(worst_centre, absf(t.main.kappas[i]))
		assert_lt(worst_line, worst_centre, "%s: the tightest corner is opened up" % id)


func _driver(slot: int, seed_value: int = 7) -> AIDriver:
	var ai := AIDriver.new()
	ai.configure(Config.ai, "C", seed_value + slot * 7919, 40.0)
	ai.race_on(14.0)
	ai.set_personality(seed_value, slot)
	return ai


func _traits(ai: AIDriver) -> Array:
	return [ai.archetype, ai.lane_bias, ai.brake_look_s, ai.corner_speed, ai.aggression, ai.consistency, ai.drift_need, ai.drift_lead]


func test_the_same_seed_gives_the_same_grid_and_the_grid_is_mixed() -> void:
	var types := {}
	for slot in 5:
		var a := _driver(slot)
		assert_eq(_traits(a), _traits(_driver(slot)), "slot %d" % slot)
		assert_lte(absf(a.lane_bias), 2.5)
		types[a.archetype] = true
	assert_eq(types.size(), 5, "five rivals, five archetypes")


func test_a_pass_takes_the_inside_of_the_next_corner_else_the_side_with_room() -> void:
	assert_eq(AiRacecraft.choose_side(0.0, 5.5, 3.2, 1), 1, "right-hander: go right")
	assert_eq(AiRacecraft.choose_side(0.0, 5.5, 3.2, -1), -1)
	assert_eq(AiRacecraft.choose_side(3.5, 5.5, 3.2, 1), -1, "no room inside: go round the other side")
	assert_eq(AiRacecraft.choose_side(2.0, 5.5, 3.2, 0), -1, "straight: the side with more space")
	assert_eq(AiRacecraft.choose_side(0.0, 2.0, 3.2, 0), 0, "a narrow road: no pass")


func test_following_never_closes_to_contact() -> void:
	var walls: Dictionary = Config.physics.walls.collision
	var contact := 2.0 * (float(walls.offset_m) + float(walls.radius_m))   # nose to tail
	var craft := AiRacecraft.new()
	craft.configure(Config.ai.racecraft)
	craft.aggression = 1.0   # the shortest following gap
	var k_b := float(Config.physics.ai_brake.k_b)
	var max_brake := float(Config.physics.brake.decel_mps2)
	var field := AiField.new()
	field.setup(2, 1000.0, false)
	var me := 0.0
	var v := 40.0
	var other := 40.0
	var other_v := 22.0
	var least := INF
	for tick in 600:
		field.s[0] = me
		field.s[1] = other
		field.speed[0] = v
		field.speed[1] = other_v
		craft.plan(field, 0, 0.0, 0.0, 0.0, 1.0 / 60.0)   # limit 0: no room to pass
		var target := minf(40.0, craft.speed_cap)
		var brake := CornerSpeed.brake_decel(v, target, k_b, max_brake, false)
		v = maxf(v + (-brake if brake > 0.0 else (4.0 if v < target else 0.0)) / 60.0, 0.0)
		me += v / 60.0
		other += other_v / 60.0
		least = minf(least, other - me)
	assert_gt(least, contact, "closest %.2f m" % least)
	assert_almost_eq(v, other_v, 1.0, "matches its speed")


func test_catch_up_targets_are_spread_out_with_a_dead_zone() -> void:
	var gaps := AIDriver.gap_targets(Config.ai, 5, 7)
	assert_eq(gaps, AIDriver.gap_targets(Config.ai, 5, 7), "same seed")
	gaps.sort()
	assert_lt(gaps[0], -20.0, "someone behind")
	assert_gt(gaps[4], 20.0, "someone ahead")
	for i in 4:
		assert_gt(gaps[i + 1] - gaps[i], 10.0)
	assert_eq(AIDriver.catch_up_mult(30.0, 25.0, 12.0, 60.0, 0.05), 1.0, "close enough to its place")
	assert_lt(AIDriver.catch_up_mult(100.0, 25.0, 12.0, 60.0, 0.05), 1.0, "too far ahead: slower")
	assert_almost_eq(AIDriver.catch_up_mult(-200.0, 25.0, 12.0, 60.0, 0.05), 1.05, 0.0001, "capped")


## GameReview A2: a rival plans a corner by what a slide can hold, not by grip alone.
func test_a_rival_that_counts_on_its_slide_plans_no_slower_than_one_that_does_not() -> void:
	assert_almost_eq(float(Config.physics.walls.ai_lookahead.seconds), 0.2, 0.001)
	var t := _track("closed_circuit:closed_circuit_lap")
	var grip := _driver(0)
	var slide := _driver(0)
	grip._plan_share = 0.0
	slide._plan_share = 1.0
	var sum := [0.0, 0.0]
	for ai: AIDriver in [grip, slide]:
		ai.rubber_enabled = false
		ai.mistake_per_s = 0.0
		ai.set_route(t.routes[0], t.main.points[0])
	for i in range(0, t.main.count, 10):
		var k := 0
		for ai: AIDriver in [grip, slide]:
			var m := CarModel.new()
			m.pos = t.main.points[i]
			ai.drive(m, 1.0, 9.81, 0.0, 0.05)
			sum[k] += ai.target_speed
			k += 1
	assert_gt(sum[1], sum[0], "corner speeds come from the slide")
