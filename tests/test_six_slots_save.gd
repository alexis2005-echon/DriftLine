extends GutTest
## Controls and Parts: save version 11.


func test_drivetrain_becomes_transmission_and_a_turbo_brings_a_nitrous() -> void:
	var d := SaveSystem.migrate({"installed": {"1": {"drivetrain": "pro", "turbo": "sport"}},
		"part_tokens": [{"part": "drivetrain", "tier": "budget"}, {"part": "turbo", "tier": "wizard"}]}, 10)
	assert_eq(d.installed["1"], {"transmission": "pro", "turbo": "sport", "nitrous": "sport"})
	assert_eq(d.part_tokens, [{"part": "transmission", "tier": "budget"}, {"part": "turbo", "tier": "wizard"}, {"part": "nitrous", "tier": "wizard"}])
