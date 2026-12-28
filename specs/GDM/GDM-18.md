---
id: GDM-18
title: Time Trial, Ghosts, Medals and Weekly Challenge
status: Built
depends_on: [SYS-08, GDM-07]
---
## Story
As a player, I race the clock and my own ghost, on equal terms with everyone.

## Rules
1. Solo, ranked rules (SYS-08). Any owned car of the tier that may enter, or the loaner: the middle car of the tier.
2. A circuit starts its clock at the line and gives 3 laps, each booked at once. A sprint starts at GO.
3. A lap counts when every checkpoint was passed in order. A respawn or a missed checkpoint spoils it, wall hits do not.
4. A board is a route and a tier: 153 boards on 28 routes. The best ten times are kept.
5. RESTART starts again at once on the same track.
6. At a checkpoint the gap to the ghost shows with + or -.
7. Ghost: my best, the medal ghost, or none. It is a see-through car that touches nothing.
8. Medals: bronze 1.15, silver 1.07, gold 1.00, line 0.95 x the board's reference; line is hidden until gold. The reference is the scripted player (arrows and handbrake only) in the middle car, best of 3 laps (tools/gen_medal_times.gd). Run it again after a change of physics, cars, parts or roads.
9. Pay: tier XP for a new best, 25% of it otherwise; a first medal pays 0.5, 1 or 2 tier purses.
10. Weekly: one route and one lent car for everybody, from data/time_trial.json by ISO week; odd weeks best time, even weeks drift points in one lap. It turns over Monday 00:00 UTC, 08:00 in the Philippines. Finishing pays 15 Gold, gold medal 10 more.
11. Files: user://ghosts/<board>.dlg, path and inputs, best run only. Medal ghosts: data/ghosts.
Tunables: data/time_trial.json

## Acceptance
- GIVEN a new best on a sprint THEN its ghost appears on the next run and after a restart of the app
- GIVEN a saved run driven again from its inputs THEN it finishes on the same tick
- GIVEN a ghost from another ruleset THEN it is not offered

## Open questions
- The medal factors are first guesses. Drive five boards and adjust the factors, not single times.
- Built: scripts/race/time_trial_rule.gd, scripts/logic/boards.gd, ghost_codec.gd. Tests: tests/test_time_trial.gd. Dev: trial=city:bridge_run bot=1.
