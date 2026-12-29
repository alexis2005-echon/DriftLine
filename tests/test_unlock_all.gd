extends GutTest
## The "DriftLine Unlocked" test build (export feature unlock_all): everything open from the start.


func after_each() -> void:
	UnlockAll.forced = false


func test_the_normal_game_is_not_unlocked() -> void:
	assert_false(UnlockAll.on())
	assert_ne(Campaign.locked(Profile.new_game(1), "6-K"), "")


func test_a_new_player_of_the_unlocked_build_has_everything() -> void:
	UnlockAll.forced = true
	var p := Profile.new_game(1)
	UnlockAll.apply(p)
	assert_eq(p.level, int(Config.economy.xp.level_cap))
	for c: CarStats in Config.roster:
		assert_true(p.is_owned(c.id), c.display_name)
	for t: String in Config.tiers.order:
		assert_true(Campaign.tier_open(p, t, Config.tiers), t)
	for page: Dictionary in Campaign.pages():
		for e: Dictionary in page.events:
			assert_eq(Campaign.locked(p, e.id), "", str(e.id))
	assert_eq(p.owned_kits.size(), Config.kits_by_id.size())
	assert_eq(Trophies.rank(p), 10, "every rank look is open")
	for d: Dictionary in CarDecals.data().decals:
		assert_true(int(d.price) == 0 or p.owned_decals.has(str(d.id)), str(d.id))
	assert_gt(p.wallet.dd, 10000000)
	assert_gt(p.wallet.gold, 10000)
	assert_true(p.tutorial_done)
	assert_false(Ftue.course_pending(p))
	assert_false(ShopTour.pending(p))
	assert_true(p.part_tokens.any(func(t: Dictionary) -> bool: return t.tier == "wizard" and t.part == "engine"))


func test_it_survives_a_save_and_does_not_pile_up() -> void:
	UnlockAll.forced = true
	var p := Profile.new_game(1)
	UnlockAll.apply(p)
	var again := Profile.from_dict(JSON.parse_string(JSON.stringify(p.to_dict())))
	assert_not_null(again, "the save can be read back")
	UnlockAll.apply(again)
	assert_eq([again.part_tokens.size(), again.owned.size(), again.wallet.dd], [p.part_tokens.size(), p.owned.size(), p.wallet.dd])


## The way the game itself does it: at start and after a reset.
func test_the_game_fills_the_save_at_start() -> void:
	var path := GameState.save_path
	var was := GameState.profile
	GameState.save_path = "user://test_unlock_all.json"
	UnlockAll.forced = true
	GameState.load_or_new()
	assert_eq(GameState.profile.owned.size(), Config.roster.size())
	GameState.reset_progress()
	assert_eq(GameState.profile.owned.size(), Config.roster.size())
	var read: Dictionary = SaveSystem.load_profile(GameState.save_path, 1)
	assert_eq([read.source, (read.profile as Profile).level], ["main", 50])
	for end: String in ["", ".bak"]:
		DirAccess.remove_absolute(GameState.save_path + end)
	GameState.save_path = path
	GameState.profile = was
