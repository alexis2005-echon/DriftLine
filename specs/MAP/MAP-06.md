---
id: MAP-06
title: Events on the Maps
status: Draft
depends_on: [MAP-02, MAP-05, SYS-03]
---
## Story
As a player, every circuit, sprint and duel is a path through the roads of its map, with the side roads closed off.

## Rules
1. During a circuit, sprint or duel, a line of 2 m red and white blocks stands 8.6 m from the centre of the event road wherever the ground there is paved, so no paved opening wider than 1 m is left beside the route. Parking lots and their entrances stay open. The wall is exactly the line of drawn blocks, 3 m deep on the side away from the race road, and contact counts as a wall hit. Paved ground up to a barrier is road, not dirt.
2. No block stands within 7.7 m of any part of the event road. The car simulation looks blocks up in a grid and allocates nothing per tick.
3. Turns at junctions get chevron boards on the outside. Barriers and boards never stand on the event road or block the inside line. Boards, cones and flares never stand in or behind a barrier.
4. Police Pursuit has no barriers.
5. The HUD mini-map shows the whole map dimmed and the event road bright.
6. Rival AI, racing lines, checkpoints, the wrong-way warning, respawn and replay follow the event road. Respawn never puts a car behind a barrier.
7. Rival lap times on existing routes stay within 5% of the baseline (MAP-05). A route that differs because its shape changed is reported; a fix, if needed, changes only data/ai.json.
8. (Replaced by rule 1: the paved surface decides, not the road graph.)
9. A sprint's road is closed across its full paved width at least 34 m behind the start and about 30 m past the finish. A ROAD CLOSED exit that is already there does the job alone. Where the road meets another one sooner, the barrier stands before that junction, at least 17 m from the line.
10. The 16 new events of the map plan are routes like the others: matched to the graph's edges and stored as an edge list.
11. A new event uses no road twice and turns no tighter than 13 m radius. A sprint starts and finishes at least 30 m from a junction; a circuit's start line stands on a straight of at least 60 m. An event that fails and cannot be fixed by moving its start or changing one or two edges is left out.
12. Aim: circuit lap 45-75 s, sprint 60-100 s; new routes under 1.3 km may be a little shorter. Circuits run 3 laps, 2 when a lap is over 1.6 km. Tiers F to S; F to C on Dirt Rally.

## Acceptance
- GIVEN a circuit, sprint or duel
  THEN no car can leave the route over paved ground, except into a parking lot
- GIVEN any barrier
  THEN no part of it stands on the event road
- GIVEN a car driven into a barrier
  THEN it counts a wall hit and does not pass
- GIVEN a respawn from a side road
  THEN the car is on the event road
- GIVEN Police Pursuit
  THEN there are no barriers

## Open questions
(none)

## Implementation notes

### Side road barriers (built)
- `scripts/maps/road_closures.gd` (`Track.closures`) walks both sides of the event road over the MAP-09 surface image and lays blocks end to end over every paved stretch (block width 1.5-2.5 m, so a line is exactly as long as its opening). 16-340 blocks and 15-50 ms per event. `tests/test_road_closures.gd` floods the paved ground of all 28 events to prove there is no way out.
- Nearer than 34 m behind the start because of a junction: Quay Dash and Crosstown Run (about 18-22 m).
- A car that touches the end of a block is pushed out sideways, not through it, and a car that keeps scraping a wall walks out of it: before this fix it could stay in one spot at speed. `test_no_block_pins_a_moving_car` covers both.
- Barriers and the extra junction chevron boards are part of the Event layer (`RoadDressing`). Police Pursuit and the test track have no closures.
- The HUD mini-map shows the whole map image dimmed (`UiTheme.MAP_DIM`) with the event road bright; Pursuit keeps the zoomed window.
- AI soak, 2 laps: lap times unchanged from stage 1, no wall hits, stuck or DNF.

### The planned events (built)
- All 16 are in; none left out. `tools/gen_map_pack.py` (`plan_events`) checks rules 11 and 12.
- Changed to make them fit: a side road the matched line only brushed is dropped from the edge list (Southside Loop, Quay Dash, Crosstown Run); Crosstown Run has rounder turns where two junctions are close; sprints start and finish where rule 11 allows, so some stop part-way along a road, and that road is closed behind the start or past the finish.
- AI times, 2 laps, Tier F: circuits 56.0-76.9 s except Bay Circuit 96.1 s (1.9 km, 2 laps); sprints 55.9-84.4 s. Over the circuit window: Switchback Loop 76.9, Neck Circuit 75.3, Bay Circuit 96.1. Under the sprint window: Upland Run 55.9 (1.18 km).
