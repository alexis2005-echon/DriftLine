---
id: GDM-09
title: Police Pursuit (player = police)
status: Built
depends_on: [GDM-04, GDM-05, GDM-06, SYS-03, MAP-02]
---
## Story
As a player, I am the cop: I hunt one suspect across the whole map, or stop four street racers before their finish.

## Rules
1. The player's car gets a police livery and lightbar. The curve arrow is off in a hunt.
2. Suspect hunt (City and Suburban, 2:30): a random road each time, the police about 120 m behind the suspect on the same road, with at least 90 m of road behind them where there is room. The hunt starts once, however often the cars are placed. It picks a road at each junction, heading away from the police, avoiding dead ends and liking roads it has not used. The police may drive anywhere; the car is put back only in water, at the map edge or when stuck for 5 s. 150 m away for 20 s and it escapes; where it was last seen stays on the map and a red arrow points there.
3. Race pursuit (stories 4-4, 5-5, 6-5): four racers on a race route of 2.5 to 4.9 km, the police 60 m behind the last one. It ends when all four are down or home.
4. A chase with the police starts rolling (police 14 m/s, suspects 18 m/s) with no 3-2-1; a restart does the same without the start film (GDM-28).
4a. Health replaces the Takedown bar (hunt 100, racers 60); following does nothing. Slam from 20 km/h faster: 25, once every 1.5 s. Spikes 30, roadblock 35, wall or traffic 5. Tools and walls stop at 5: the last hit is a slam. Damage slows the suspect (GDM-35).
5. The player's own car has health too; at 0 the suspect escapes.
6. Stars: hunt, taken down, then 45 s and 75 s left; race pursuit, 1, 3 and all 4 cars.
Tunables: data/police.json -> pursuit, data/modes.json -> pursuit, data/campaign.json.

## Acceptance
- GIVEN a suspect at 0 health
  THEN it stops, and a hunt ends as BUSTED
- GIVEN the police far from the suspect for 20 s, or no time left
  THEN SUSPECT ESCAPED

## Implementation notes
- Chase films: GDM-28. Files: scripts/logic/suspect_route.gd, scripts/race/race_director.gd, pursuit_tools.gd, scripts/ui/suspect_mark.gd.
- Tests: tests/test_suspect_route.gd, tests/test_police.gd; 100 automatic hunts per map: tests/sim/hunt_sim.gd.

## Open questions
(none)

## Phase 2 implementation notes
- Built: lightbar livery, suspect(s) fleeing along the loop and taking shortcut alleys, one boost per cooldown, bust and escape meters, 2:30 timer, results.
- Not built: Slam, traffic, wall hits.
- Built (Phase 7 part E): civilian traffic, 5 slow cars on seeded walks over the street network (data/modes.json pursuit.traffic). Touching one is a wall hit for the player. Suspects do not yet use traffic on purpose.
- Built (Phase 7 part F): two traffic cars drive the suspect's own route just ahead of it (shield_count). The suspect drives through them, the player cannot.
