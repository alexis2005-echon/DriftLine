---
id: GDM-38
title: Tandem Drift
status: Built
depends_on: [GDM-05, GDM-27]
---
## Story
As a player, I follow a lead car through the bends, close and at its angle.

## Rules
1. Four roads: Upper Stacks and Closed Circuit (Lena leads), Leaf Fall and Summit Climb (Ollie leads). Each is an entry in its map's event list. The lead drives the player's equal car.
2. Points only while the lead drifts: distance (best 2 to 6 m), the same angle, the same line. Holding all three raises the multiplier to x3.
3. A corner's points count once the lead grips again. Touching the lead loses that corner only. Ahead of the lead the distance counts nothing.
4. Medals at 5,000, 9,000 and 14,000. Pays 10, 40, 70 or 100% of the tier's purse. Best score per road and tier is saved. Car health is off.

Tunables: data/modes.json -> tandem (rate: per road, so the same medals fit a road with few bends).

## Implementation notes
- Files: scripts/logic/tandem.gd, scripts/race/tandem_rules.gd, race_director.gd (tandem_over), race_hud.gd (update_tandem), event_select.gd. tests/test_tandem.gd.
- Not done: phone check; the medals were tuned with a bot.
