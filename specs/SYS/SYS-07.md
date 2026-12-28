---
id: SYS-07
title: Stats, Licences and RaceResult
status: Built
depends_on: [SYS-01, GDM-07, GDM-10, GDM-12]
---
## Story
As a player, everything I do counts once, in every mode, and my old save still works.

## Rules
1. Save versions 7 and 8 add: stats, licences (tiers), campaign (event id to star bits, scenes seen), trophies (id to unix time), tt (board to best run), player_name, player_uid.
2. Stats hold only counters and bests, in the groups race, drift, pursuit, quest, tt, net, online (scripts/logic/stats.gd). Garage numbers and the count of cleared quests are worked out from the profile, not stored.
3. `StatReader.value(profile, "race.wins")` reads any of them by name. A list (routes won, tiers won) gives its length.
4. Migration 6 to 7 fills in only what an old save proves: one win per route with a first win, and a licence for every tier the level has opened. Money, cars, parts, kits and level do not change.
5. `GameState.record_result(r)` adds one finished event to the stats and saves. The same result never counts twice. Bot runs never call it.
6. Every finish path (race, duel, pursuit, quest, story job, time trial) builds one RaceResult (scripts/logic/race_result.gd) and calls record_result once, in this order: rewards, stats, story, trophies, one save. A bot race prints it as RECORD.
7. Result keys used by stats: kind (race, duel, pursuit, quest, trial, tandem, net), place (1 = won or goal reached), route, tier, clean, night, has_turbo, last_at_final_lap, win_gap_s, drift_points, dirt_points, best_chain, max_combo, best_x5_hold_s, busted (suspects caught), time_left_s, spill_pct, boxes, fares, points. A missing key counts nothing.

## Acceptance
- GIVEN a version 5 or 6 save
  THEN it loads with the same wallet, cars and level, and licences match the level
- GIVEN a finished event given to record_result twice
  THEN stats change exactly once and the file on disk holds them
- GIVEN a bot run
  THEN no stat changes

## Open questions
(none)
- Built: scripts/logic/stats.gd, stat_reader.gd, race_result.gd, objectives.gd, race_director.gd (_record_result). Tests: tests/test_stats.gd.
- stats.gd and profile.gd may not use an autoload: the scripts in tests/sim and tests/soak load them without the game (tests/test_save_seal.gd checks it).
