---
id: MAP-02
title: Track Catalogue
status: Built
depends_on: [MAP-01, GDM-04, SYS-03]
---
## Story
As a player, I learn tracks with distinct personalities.

## Rules
1. Each track has: racing-line spline, checkpoints, AI brake markers, spawn grid, minimap image.
2. Tracks are tagged by mode (Circuit / Sprint / Pursuit) and environment.
3. Target lap 45–75 s; sprint 60–100 s.
4. The six recreated contour maps (Mountain Pass, City, Suburban, Closed Circuit, Coastal, Dirt Rally) replace the 9 prototype tracks. City and Suburban keep the whole street network for Police Pursuit; Mountain, City, Suburban and Dirt hold several routes (Sprints A→B and Circuit laps). Coastal and Closed Circuit have one route each.
5. Branches of a route network become shortcuts or Pursuit alleys; one main racing-line spline per route.
Tunables: data/maps/*, data/tracks/*.json

## Acceptance
- GIVEN any track
  THEN the AI completes 100 laps with zero stuck events
- GIVEN any track
  THEN the minimap matches the racing line

## Open questions
(none)

## Rules added in Phase 7
6. A route is addressed as `<map id>:<route id>` (for example `city:bridge_run`). Checkpoints are generated from the route: one every 220-320 m, snapped to the nearest curvature peak, never more than 350 m apart and never within 40 m of the start or finish. AI brake markers are generated before every corner tighter than R 40 m.
7. Police Pursuit on City and Suburban uses the whole road network (`network` in the map JSON); the suspect follows a random walk over the network graph with rounded junction corners.
8. Route length in the JSON (`length_m`) must match the generated spline within 1%.

## Implementation notes
- Built: map pack (tools/gen_map_pack.py), importer (scripts/maps/), route to track conversion, checkpoint and brake-marker generation, AI soak on every route.
- The six maps replace the earlier prototype tracks; only the test track circuit_loop (used by Test Drive and the tutorial) is kept, the other two placeholders are archived in data/tracks/archive/.
- Built (Phase 7 part F): Grand Circuit, a Tier B to S circuit on the Closed Circuit map. Now the full traced loop (about 2.0 km); the Closed Circuit lap is the short layout that cuts across the neck between the two lobes (about 1.5 km).
- Rebuilt from the reference: all six maps follow the roads of map-reference/proposed-map.png (see MAP-04). Route ids are unchanged.
