extends GutTest
## Big Rework page 11: Ines (5-K) and Dex's rematch (7-1) are touge duels; the other Kings stay races.


func test_only_these_two_are_touge_duels() -> void:
	var touge: Array = []
	for ch: Dictionary in Campaign.pages():
		for e: Dictionary in ch.events:
			if e.type == "touge":
				touge.append("%s %s %s" % [e.id, e.who, e.route])
	assert_eq(touge, ["5-K Ines maple_switchbacks:leaf_fall", "7-1 Dex maple_switchbacks:upper_stacks"])


func test_the_story_starts_them_as_touge() -> void:
	var p := Profile.new_game(1)
	var e := Campaign.event("5-K")
	var args := Campaign.race_args(p, e, Campaign.choices(p, e)[-1])
	assert_eq(args[0], "touge")
	assert_eq(args[3].track, "maple_switchbacks:leaf_fall")
	assert_eq(args[3].ctx.who, "Ines")
	assert_true(args[3].ctx.king)


func test_the_story_map_names_every_event() -> void:
	for ch: Dictionary in Campaign.pages():
		for e: Dictionary in ch.events:
			assert_ne(CampaignMap.kind_text(e), "", str(e.id))
	assert_string_contains(CampaignMap.kind_text(Campaign.event("7-1")), "two runs")
