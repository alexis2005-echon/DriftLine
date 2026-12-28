---
id: SYS-08
title: Competitive Ruleset
status: Built
depends_on: [SYS-07, PCU-01, ENV-10]
---
## Story
As a player, my time means the same thing on every phone.

## Rules
1. Ranked runs are time trials and the weekly challenge. Everything else keeps its behaviour.
2. A ranked run ignores user://tuning.json, and has no slow motion and no hit-stop for anybody. Shake, zoom, sparks and popups stay.
3. Spec parts: all five slots at Sport (data/ruleset.json), on any car.
4. `Ruleset.hash_of(route)` is a SHA-256 over physics, surfaces, walls, parts, cars, stat_mapping and the map file, without comments, plus the version in ruleset.json. Another hash is another season: old bests stay on show, any new time beats them, old ghosts are not offered.
5. Time is counted in physics ticks. A run whose real time is more than 2% longer was on a phone too slow to keep up and does not count.
6. Each map has a fixed start hour (data/time_trial.json -> hours). The saved clock does not move. Weather is always clear.
7. The steering strength setting is allowed; it is stored with the run, because a replay needs it.

## Acceptance
- GIVEN the same recorded inputs played twice THEN both runs finish on the same tick
- GIVEN an edited tuning.json THEN a ranked race uses the shipped physics

## Open questions
(none)
- Built: scripts/logic/ruleset.gd, config.gd (ranked), juice.gd (time_effects). Tests: tests/test_time_trial.gd.
