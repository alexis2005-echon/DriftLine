---
id: MAP-07
title: Real Bridges
status: Built
depends_on: [MAP-04, ENV-02]
---
## Story
As a player in City, I drive over real bridges with the river running under them.

## Rules
1. City has three crossings (data/bridges.json): creek (stone, 19 m), north (steel arch, 87 m), south (cable-stayed, 96 m).
2. tools/carve_bridges.py restores the water and river bed under each span, joining the water on both sides. It only changes city_height.png and city_water.png and is safe to run twice. gen_map_pack.py is not rerun.
3. The ground is not flattened under a span. It meets the deck smoothly at both ends.
4. Cars, road, paint, skid marks, ghost and flares follow the deck height: a gentle rise of 1.3 m, 0.45 m on the creek.
5. The deck follows each track's own road, because the road is not exactly straight across a span.
6. Beside a deck is a wall at the railing, and the wall normal points to the road centre. Driving on a deck never triggers the in-water respawn.
7. No props, run-off, chevrons, cones or brake markers on a deck.
8. One mesh per bridge, under 2,500 triangles, with deck thickness, piers and railings. Nothing crosses above the road.
9. A bridge that a route does not drive over is still drawn, as scenery.
10. The city river_arch landmark is removed; the arch bridge replaces it.
Tunables: data/bridges.json

## Acceptance
- GIVEN any City crossing
  THEN there is water under the deck centre and the deck is well above it
- GIVEN either end of a deck
  THEN the deck height meets the ground with no step
- GIVEN a car on the deck centreline
  THEN there is no wall and no respawn
- GIVEN a point past the railing
  THEN it is a wall and wall_normal points to the road

## Open questions
(none)

## Implementation notes
- Files: data/bridges.json, tools/carve_bridges.py, scripts/maps/bridge_span.gd, scripts/maps/bridge_builder.gd, scripts/maps/terrain_map.gd, scripts/track.gd, tests/test_bridges.gd.
- The terrain mesh already pokes up to 0.3 m through the road about 23 m before the north crossing on the pursuit network. This predates MAP-07.
- Not done: phone check of the bridges from the race camera.
- Merged with MAP-05/06: decks are traced from every road of the map, the river is re-carved over the new generator
  output, event marks sit in the Event node, and side roads over a deck get their street lamps first.
