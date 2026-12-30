---
id: ENV-18
title: Gutters
status: Built
depends_on: [ENV-03, MAP-06]
---
## Story
As a player, I see a gutter on the inside of a bend and take it for more speed.

## Rules
1. All nine maps have gutters on the inside of bends with a radius up to 60 m and at least 12 m of free edge. None on bridges, except the Bayline deck.
2. The channel is 0.6 m wide, tapers over 3 m at both ends and replaces the inside kerb there. It is part of the road mesh and adds no draw call.
3. Four amber chevrons over the last 15 m mark the entry, tips in the driving direction, 1.5 to 0.75 m wide, their outer ends 0.3 m from the road edge. Plain paint by day, a dim pulsing glow at dusk and night (still on Low). They are part of the road mesh; the white edge line stays on top.
4. Each map has its own look, from stone drain (City) to wheel rut (Dirt Rally).
5. Nothing that can be hit stands within 2 m of a gutter or its marks.

The driving rules are in GDM-40.

Tunables: data/gutters.json

## Acceptance
- GIVEN each route
  THEN the number of gutters matches expected_per_route in docs/DRIFTLINE_Smackables_Data.json, give or take one
- GIVEN any gutter
  THEN no smackable stands in it

## Open questions
(none)

## Implementation notes
- Files: scripts/logic/gutter_finder.gd, gutter_set.gd, scripts/maps/gutter_mesh.gd, road_surface.gd, scripts/track.gd, tests/test_gutters.gd.
- The channel is drawn 0.16 m deep, not 0.24 m: the ground under the road allows no more.
- Since SYS-03 3a, a rival skips a gutter whose safe speed is under 85% of its speed. Rivals plan corners faster than that, so they now take very few gutters (a probe run: none on downtown_loop and leaf_fall at any tier).
