extends GutTest
## Tier-specific event variants.


func test_laps_and_night_follow_the_tier() -> void:
	var cfg := {"F": {}, "A": {"laps_bonus": 1}, "S": {"laps_bonus": 2, "night": true}}
	assert_eq(EventVariants.laps(3, "F", cfg), 3)
	assert_eq(EventVariants.laps(3, "S", cfg), 5)
	assert_eq(EventVariants.laps(1, "S", cfg), 1, "one long lap stays one lap")
	assert_eq(EventVariants.laps(3, "X", cfg), 3, "unknown tier = no change")
	assert_true(EventVariants.night("S", cfg))
	assert_false(EventVariants.night("A", cfg))
