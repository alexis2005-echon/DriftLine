---
id: MAP-02
title: Track Catalogue
status: Draft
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

## Implementation notes
- Built (Phases 2–4): track JSON with spline, checkpoints (fractions), spawn grid, mode tags, shortcut branches; AI soak test on the three placeholder tracks (20 laps, 0 stuck).
- Not built: the six map routes, AI brake markers, minimap images (map pack missing).
