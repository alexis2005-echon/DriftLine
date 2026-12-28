extends GutTest
## The harbour circuit and the steps loop have a corner the cars take wider than the usual checkpoint width.


func test_wide_routes_have_wider_checkpoints() -> void:
	var usual := float(Config.modes.gate_half_m)
	assert_eq(RaceProgress.gate_for(Config.modes, "city:downtown_loop"), usual, "other routes keep the usual width")
	for id in ["ironhook_port:harbour_circuit", "ironhook_port:steps_loop"]:
		assert_gt(RaceProgress.gate_for(Config.modes, id), 20.0, "%s counts a car 20 m wide" % id)
