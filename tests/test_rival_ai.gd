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
	return [ai.archetype, ai.lane_bias, ai.brake_look_s, ai.corner_speed, ai.aggression, ai.consistency, ai.drift_kappa, ai.kick_lead, ai.kick_s]


func test_the_same_seed_gives_the_same_grid_and_the_grid_is_mixed() -> void:
	var types := {}
	for slot in 5:
		var a := _driver(slot)
		assert_eq(_traits(a), _traits(_driver(slot)), "slot %d" % slot)
		assert_lte(absf(a.lane_bias), 2.5)
		types[a.archetype] = true
	assert_eq(types.size(), 5, "five rivals, five archetypes")
