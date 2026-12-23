---
id: MAP-06
title: Events on the Maps
status: Draft
depends_on: [MAP-02, MAP-05, SYS-03]
---
## Story
As a player, every circuit, sprint and duel is a path through the roads of its map, with the side roads closed off.

## Rules
1. During a circuit, sprint or duel, every side road of the event road is closed by a red and white barrier about 13 m from the centre of the event road. The barrier is a normal wall: contact counts as a wall hit. The road up to the barrier is asphalt (the map's road surface), not dirt.
2. The car simulation checks only the event road and those short side stubs, not the whole network, and allocates nothing new per tick.
3. Turns at junctions get chevron boards on the outside. Barriers and boards never stand on the event road or block the inside line.
4. Police Pursuit has no barriers.
5. The HUD mini-map shows the whole map dimmed and the event road bright.
6. Rival AI, racing lines, checkpoints, the wrong-way warning, respawn and replay follow the event road. Respawn never puts a car behind a barrier.
7. Rival lap times on existing routes stay within 5% of the baseline (MAP-05). A route that differs because its shape changed is reported; a fix, if needed, changes only data/ai.json.
8. A side road that never leaves the event road's width (a short nub, or a second lane between two junctions) is part of the event road and has no barrier. A dead end shorter than 13 m is closed where it stops, or left as part of the event road when no barrier fits there.
9. A sprint keeps 30 m of open road past the finish and 18 m behind the start before a barrier.

## Acceptance
- GIVEN a circuit, sprint or duel
  THEN each side road next to the route has one barrier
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
- `scripts/maps/road_closures.gd` (`Track.closures`) walks every side road from each junction of the route until a barrier fits: 13 m from the event road and every corner clear of it. A barrier is a 14 m wide, 3 m deep wall; `Track.wall_at` checks it, and `VehicleSim` treats the stub in front of it as road. It costs 1-8 ms per load and allocates nothing per tick.
- Barriers and the extra junction chevron boards are part of the Event layer (`RoadDressing`). Police Pursuit and the test track have no closures.
- The HUD mini-map shows the whole map image dimmed (`UiTheme.MAP_DIM`) with the event road bright; Pursuit keeps the zoomed window.
- Left open (inside the event road's width or a short dead end): Summit Run 2, Riverside Loop 2, Coastal Run 2.
- AI soak, 2 laps: lap times unchanged from stage 1, no wall hits, stuck or DNF.
