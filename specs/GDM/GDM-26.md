---
id: GDM-26
title: Leaf Piles
status: Built
depends_on: [GDM-02, MAP-04]
---
## Story
As a player, I watch the edge of the road, because loose leaves cost me grip.

## Rules
1. 2 to 8 piles per event route, on the outer part of the road on the side away from the racing line, at fixed spots worked out from the route. None within 60 m of the start or the end, or on a bridge.
2. Dry leaves on most maps, palm leaves on Coastal, cut straw on Dirt Rally.
3. A car that touches one has half its grip for 0.6 s, a short wobble and a burst of leaves; the player also sees "LOW GRIP". The same car is then safe for 2 s.
4. It does not slow the car, break the combo or spoil a clean race. Rivals slip too.

Tunables: data/hazards.json

## Acceptance
- GIVEN any route THEN no pile lies on the racing line or near the start
- GIVEN a slip THEN the grip is back to normal afterwards

## Implementation notes
- Files: scripts/logic/leaf_spots.gd, scripts/vfx/leaf_piles.gd, race_director.gd, vehicle_sim.gd, tests/test_leaf_piles.gd.
- Not done: phone check.
