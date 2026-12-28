extends GutTest
## SYS-07 stats, save version 7 and the step up from older saves.

const PATH := "user://test_stats.json"


func after_each() -> void:
	for suffix in ["", ".tmp", ".bak"]:
		if FileAccess.file_exists(PATH + suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH + suffix))


func _win(more: Dictionary = {}) -> Dictionary:
	var r := {"kind": "race", "place": 1, "route": "city:bridge_run", "tier": "C", "drift_points": 1200, "best_chain": 700, "max_combo": 3, "clean": true, "has_turbo": false, "win_gap_s": 0.2}
	r.merge(more, true)
	return r


func test_a_win_and_a_loss_count_what_they_should() -> void:
	var p := Profile.new_game(1)
	Stats.apply(p.stats, _win())
	Stats.apply(p.stats, _win({"night": true, "clean": false, "has_turbo": true, "win_gap_s": 4.0, "best_chain": 500, "last_at_final_lap": true}))
	Stats.apply(p.stats, _win({"place": 4, "tier": "B", "route": "city:downtown_loop", "dirt_points": 300}))
	var want := {"race.races": 3, "race.wins": 2, "race.clean_wins": 1, "race.night_wins": 1, "race.photo_wins": 1, "race.no_turbo_wins": 1, "race.last_to_first": 1,
		"race.routes_won": 1, "race.tiers_won": 1, "drift.total": 3600, "drift.dirt_total": 300, "drift.best_chain": 700, "drift.max_combo": 3}
	for k: String in want:
		assert_eq(StatReader.value(p, k), float(want[k]), k)
	Stats.apply(p.stats, _win({"tier": "F"}))
	assert_eq(StatReader.value(p, "race.no_turbo_wins"), 1.0, "Tier F cars have no Turbo to leave out")


func test_pursuit_and_quests() -> void:
	var p := Profile.new_game(1)
	Stats.apply(p.stats, {"kind": "pursuit", "place": 1, "busted": 2, "time_left_s": 41.5})
	Stats.apply(p.stats, {"kind": "pursuit", "place": 2, "busted": 1, "time_left_s": 90.0})
	Stats.apply(p.stats, {"kind": "quest", "place": 1, "spill_pct": 8.0})
	Stats.apply(p.stats, {"kind": "quest", "place": 2, "spill_pct": 0.0, "fares": 3})
	assert_eq([StatReader.value(p, "pursuit.busts"), StatReader.value(p, "pursuit.best_time_left")], [3.0, 41.5], "time left counts only when all are caught")
	assert_eq([StatReader.value(p, "quest.best_spill"), StatReader.value(p, "quest.taxi_perfect"), StatReader.value(p, "race.races")], [8.0, 1.0, 0.0])


func test_garage_numbers_come_from_the_profile() -> void:
	var p := Profile.new_game(1)
	p.owned.append(4)
	p.installed = {"1": {"engine": "pro", "brakes": "wizard", "turbo": "sport"}}
	p.quests = {"a": {"clears": 2}, "b": {"clears": 0}}
	assert_eq(["garage.owned", "garage.categories", "garage.best_fit", "garage.wizard_installed", "garage.best_style", "quest.cleared"].map(func(k: String) -> float: return StatReader.value(p, k)),
		[2.0, 2.0, 2.0, 1.0, 1.0, 1.0])
	assert_eq([StatReader.value(p, "race.typo"), StatReader.value(p, "typo.wins"), StatReader.value(p, "garage.typo")], [-1.0, -1.0, -1.0])


func test_a_full_profile_survives_a_round_trip() -> void:
	var p := Profile.new_game(1)
	Stats.apply(p.stats, _win({"best_x5_hold_s": 2.5}))
	p.licences.append("D")
	p.campaign = {"stars": {"1-1": 7}, "seen": ["ch1_open"], "fails": {"1-2": 2}}
	p.trophies = {"win_1": 1798000000}
	p.player_name = "Jo"
	assert_true(SaveSystem.save(p, PATH))
	var back: Profile = SaveSystem.load_profile(PATH, 1).profile
	assert_eq(JSON.stringify(back.to_dict()), JSON.stringify(p.to_dict()))


func test_an_old_save_keeps_everything_and_gets_its_licences() -> void:
	for version in [5, 6]:
		var p := Profile.new_game(1)
		p.wallet.grant(5000, 12, "t")
		p.level = 13
		p.owned.append(8)
		p.installed = {"8": {"turbo": "sport"}}
		p.first_wins = {"suburban:hilltop_loop": true, "suburban:pursuit": true, "circuit_loop": true}
		var d := p.to_dict()
		for k in ["stats", "licences", "campaign", "trophies", "tt", "player_name", "player_uid"]:
			d.erase(k)
		var f := FileAccess.open(PATH, FileAccess.WRITE)
		f.store_string(JSON.stringify({"version": version, "data": d}))
		f.close()
		var r := SaveSystem.load_profile(PATH, 1)
		var q: Profile = r.profile
		assert_eq(r.source, "main", "v%d loads" % version)
		assert_eq([q.wallet.dd, q.wallet.gold, q.level, q.owned, q.installed], [5000, 12, 13, p.owned, {"8": {"turbo": "sport", "nitrous": "sport"}}], "the Turbo brings a Nitrous")
		assert_eq(q.licences, ["F", "D", "C"] as Array[String])
		assert_eq([StatReader.value(q, "race.wins"), StatReader.value(q, "race.routes_won")], [1.0, 1.0], "a pursuit and a removed track are no race wins")


func test_a_result_counts_once_and_is_on_disk() -> void:
	var path := GameState.save_path
	var was := GameState.profile
	GameState.save_path = PATH
	GameState.profile = Profile.new_game(1)
	var r := _win()
	GameState.record_result(r)
	GameState.record_result(r)
	assert_eq(StatReader.value(GameState.profile, "race.wins"), 1.0)
	assert_eq(StatReader.value(SaveSystem.load_profile(PATH, 1).profile, "race.wins"), 1.0, "on disk")
	GameState.save_path = path
	GameState.profile = was
