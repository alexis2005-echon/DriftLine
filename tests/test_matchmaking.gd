extends GutTest
## PR-based rival matching (GDM-07) and event tier limits (GDM-12 level gates).


func _pool(tier: String) -> Array:
	var out: Array = []
	for c: CarStats in CarDb.load_file("res://data/cars.json").roster:
		if c.tier == tier:
			out.append(c)
	return out


func test_rivals_are_the_closest_in_pr_inside_the_event_tier_and_wrap_when_short() -> void:
	var pool := _pool("C")
	var player_pr := 330
	var ids := Matchmaking.pick(pool, player_pr, 5)
	assert_eq(ids.size(), 5)
	var worst_picked := 0
	for c: CarStats in pool:
		if ids.has(c.id):
			assert_eq(c.tier, "C", "rivals come from the event tier")
			worst_picked = maxi(worst_picked, absi(c.performance_rating - player_pr))
	for c: CarStats in pool:
		if not ids.has(c.id):
			assert_gte(absi(c.performance_rating - player_pr), worst_picked, "%s is farther from the player's PR than every picked rival" % c.display_name)
	assert_gte(Matchmaking.in_band(ids, pool, player_pr, 15), 1, "at least some rivals are within +-15 PR")
	assert_eq(Matchmaking.pick(pool, player_pr, 5), ids, "deterministic")
	var small := _pool("F").slice(0, 2)
	assert_eq(Matchmaking.pick(small, 115, 5).size(), 5, "a short pool wraps so the grid is always full")
	assert_eq(Matchmaking.pick([], 100, 3).size(), 0)


func test_event_tier_picker_is_limited_by_player_level() -> void:
	var tiers: Dictionary = CarDb.load_file("res://data/cars.json").tiers
	var at := func(level: int) -> Array:
		var out: Array = []
		for t: String in tiers.order:
			if Economy.tier_unlocked(level, t, tiers):
				out.append(t)
		return out
	assert_eq(at.call(1), ["F"])
	assert_eq(at.call(5), ["F", "D"])
	assert_eq(at.call(12), ["F", "D", "C"])
	assert_eq(at.call(40).size(), 6)
