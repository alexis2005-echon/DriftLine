---
id: GDM-31
title: Police in Races
status: Built
depends_on: [GDM-07, GDM-08, GDM-15]
---
## Story
As a player, I race while the police try to stop everybody.

## Rules
1. Circuit and Sprint on City, Suburban, Coastal, Mountain Pass, Midnight Bayline and Maple Switchbacks. Not for Kings, Touge, trials or quests.
2. Rolled once per route (20% by day, 35% at night), kept until it is finished, shown in Choose event. Story races say it themselves ("police": highest heat in campaign.json: 3-7, 4-7, 5-7).
3. Heat 1 after 20 s: one patrol car. Heat 2 after 40 s more or on contact: two cars, spike strips, the chopper. Heat 3 after 60 s more or on the last lap: three cars and roadblocks.
4. A strip or roadblock always leaves 5 m free on one side. It is announced 150 m or 250 m ahead with the side to take. One at a time, 20 s between.
5. Spikes: 60% grip and 75% top speed for 4 s. The light barrier costs 20% speed, a parked police car is a wall.
6. Removed: standing near police no longer holds a car (Big Rework: nothing fills a bar by being close). Police can still wreck it (GDM-35).
7. At most two cars go for the player. Police contact does not spoil a clean race.

Tunables: data/police.json

## Implementation notes
- Files: scripts/logic/police_rules.gd, scripts/race/police_chase.gd, road_hazard.gd, race_director.gd, race_hud.gd, mini_map.gd, tests/test_police.gd.
- Dev: police=3, traffic=0.
- Costs the test driver 2 to 5% of the time.
