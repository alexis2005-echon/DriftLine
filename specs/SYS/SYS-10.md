---
id: SYS-10
title: Paced Race Loading
status: Built
depends_on: [MAP-04, MAP-05, UI-20]
---
## Story
As a player, I see that a race is loading and the game never looks frozen.

## Rules
1. Every race start and restart goes through `main.gd _load_race()`: loading screen up, old race gone, build, first two frames drawn, loading screen away, countdown.
2. Builders hand a frame back every LoadPacer.BUDGET_MS of work. New long loops in a map build must call `if LoadPacer.due(): await LoadPacer.frame()`.
3. With no active pacer (tests, tools, soak) every build is one synchronous call and gives the same map.
4. A restart of the same event at the same quality keeps the built track; only cars, HUD and rules are made again.
5. Android back does nothing while a race is being built.

## Acceptance
- GIVEN a paced and a plain build of one map THEN heights, cliffs and counts are equal
- GIVEN a restart THEN the track is the same object and the engine sound plays

## Implementation notes
- Files: scripts/logic/load_pacer.gd, scripts/main.gd, scripts/race/race_director.gd, scripts/track.gd, scripts/maps/*, scripts/props/prop_placer.gd, tests/test_race_loading.gd.
- A restart no longer re-reads map data files edited on disk; start the event again from the menu for that.
- Not done: phone check of load time.
