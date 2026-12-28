---
id: GDM-35
title: Car Health and Repairs
status: Built
depends_on: [GDM-05, GDM-12, SYS-01]
---
## Story
As a player, hits cost my car something, the damage stays, and I pay to mend it.

## Rules
1. Every car has 100 health. Points off: scrape 2; wall 6 to 18 and car bump 3 to 8 by speed (the car that was hit loses 60% of that); traffic 8 to 20; spikes 10; roadblock 25.
2. At or under 50 / 30 / 10 health, top speed and acceleration are 5 / 10 / 15% down. The car shows a loose bumper, then smoke, then heavy smoke with sparks; its paint stays clean.
3. At 0 the car is out: it rolls to a stop, finishes last and is marked "wrecked". The player's results open after 3 s.
4. In a normal race the player's bumps take a rival no lower than 15.
5. Damage stays on the car. The garage patches up to 40 for free; a full repair costs F 100, D 225, C 500, B 1,125, A 2,250, S 4,500 DD, less for less damage.
6. Before a race: a repair prompt if the car is damaged. The car card, event card and garage show the state.
7. Health and tyre wear are off in time trials, Highway Run, the tutorial, tandem and the daily challenge.
Tunables: data/health.json. Logic: scripts/logic/car_health.gd.

## Acceptance
- GIVEN a car at 0 health
  THEN it is out of the race and listed last
- GIVEN a damaged car after a race
  THEN the next race starts with that damage (never under 40 if patched)

## Open questions
(none)

Tests: tests/test_car_health.gd.
