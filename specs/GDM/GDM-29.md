---
id: GDM-29
title: Highway Run
status: Built
depends_on: [GDM-07, GDM-10]
---
## Story
As a player, I weave through traffic against the clock and beat my own score.

## Rules
1. Choose event > Coastal > Highway run, on Bay Circuit until the Tokyo map is in. No rivals, clear weather.
2. The clock starts at 30 s. A gate every 300 m gives time, 3% less each time. The run ends when the clock is 0.
3. 1 point per metre. Passing a car with the centres at most 3.4 m apart sideways and 6 m/s or more faster is a near miss: 100 points x the combo, up to x5. The combo ends after 4 s.
4. Touching a car: 3 s off the clock, 30% of the speed, combo lost.
5. Traffic drives 13 m/s in three lanes, at most 12 cars. Every row leaves a lane free, and from every free lane the next row has one at most a lane away. Cars come back out of sight, at least 150 m ahead.
6. Three medals by score pay 50, 70 and 100% of the purse. The best score per road and tier is saved.

Tunables: data/modes.json -> highway

## Implementation notes
- Files: scripts/logic/highway_score.gd, lane_rows.gd, scripts/race/highway_rules.gd (a QuestRule), lane_traffic.gd, race_director.gd (_finish_highway), race_hud.gd (update_highway), profile.gd (highway), tests/test_touge_highway.gd, tests/sim/highway_sim.gd.
- Traffic runs on rails: no physics. Rows are further apart at higher tiers (row_s), or the gaps would come too fast.
- Medal scores come from 20 bot runs per tier and bot type. The bots touch 8 to 11 cars a run.
- Not done: phone check, medal scores against real players, a replay.
