---
id: GDM-27
title: Rivals with a Name and a Style
status: Built
depends_on: [SYS-03, GDM-07, GDM-08]
---
## Story
As a player, I know who I race, how they drive and how to beat them.

## Rules
1. Ten drivers, two of each type, always the same type. Up to five rivals in one race are all different types.
2. Blocker: covers its side at every tier, from 18 m. Late braker: brakes last and runs wide after a hard stop. Show-off: slides most and leaves corners 6% slower for 0.9 s. Cool head: never defends, fewest mistakes. Nervous: with the player within 12 m behind for 3 s it makes one mistake (runs wide and lifts), then is calm for 8 s.
3. A Quick race deals new rivals after every finished race. A restart meets the same ones.
4. The loading screen shows the line-up: face, name, car, type, one line. On a fresh start it stays 3 s; a tap starts at once. A restart does not wait.
5. In the race every rival carries its name. The nearest rival ahead shows a card with face and type for 3 s, a Nervous one also while it feels the pressure.
6. The leaderboard shows the driver and the car.
7. Story events keep their own cast; rivals without a cast name get one of the ten, without a line-up. Tier Kings, Pursuit, quests: no names from here.

8. Grudges: finishing ahead of a driver counts one, their finish ahead of you takes one off (0 to 9). At 3 their car is 10 PR faster and the line-up shows what they say about your last race; at 6, 20 PR and their own paint; at 9, 25 PR, and beating them pays half a first prize. Only they change; not in pursuits, ranked, daily or bot runs. Save version 10. tests/test_grudges.gd.

Tunables: data/rivals.json (grudge), data/ai.json -> personality

## Acceptance
- GIVEN five rivals THEN five types
- GIVEN 10 s behind a Nervous rival THEN exactly one mistake
- GIVEN each type alone on a road THEN their times are within about 4%

## Implementation notes
- Files: scripts/logic/rivals.gd, ai_driver.gd (tick_pressure, wide_exit_s, exit_mult), race_director.gd (_deal_rivals, _tick_rival_card), loading_screen.gd, race_hud.gd (set_rival), tools/gen_rival_portraits.gd, assets/rivals/, tests/test_rivals.gd.
- Measured alone, 3 laps, 3 routes, tiers F and B: slowest type 2 to 4.2% behind the fastest. A crack costs 0.3 to 0.5 s.
- Not done: phone check. The numbers are starting values.
