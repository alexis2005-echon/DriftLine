---
id: ENV-11
title: Street Lamps
status: Built
depends_on: [ENV-03, ENV-10, MAP-07]
---
## Story
As a player, I see warm lamp light on the road at night, so the road ahead reads at a glance.

## Rules
1. Layout per map:
   - City: alternate sides every 32 m, also across the bridges. This replaces the old street_lamp prop layer.
   - Suburban: one side every 45 m. Garden lamps stay.
   - Coastal: the sea side every 40 m.
   - Mountain Pass: sharp corners and the tunnel mouth only.
   - Dirt Rally: the start area only.
   - Closed Circuit: no new poles; each light tower gets a pool.
2. Poles stand off every road, never in a building, water or cliff. On maps with guardrails they stand behind the rail.
3. Pools are additive, unshaded meshes on the road mesh's own samples, so slopes and bridge humps do not cut them off. No real lights and no particle nodes.
4. A spot takes the strongest lamp, never the sum, so overlapping pools cannot blow out.
5. Lamps switch on one after another at dusk and off at dawn. By day the pools are not drawn.
6. Low quality keeps the pools and every pole near a road (ENV-17 rule 5), and draws every second pole further away.
Tunables: data/street_lamps.json

## Acceptance
- GIVEN each map
  THEN the lamps follow its spacing and side rule and no pole stands on a road
- GIVEN noon
  THEN no pool is drawn
- GIVEN night
  THEN every lamp is on
- GIVEN Low quality
  THEN all pools remain, the poles near a road are all drawn and half of the others

## Open questions
(none)

## Implementation notes
- Files: scripts/maps/lamp_placer.gd, scripts/maps/lamp_builder.gd, assets/shaders/lamp_pool.gdshader, data/street_lamps.json, data/props.json, scripts/maps/map_builder.gd, scripts/track.gd, tests/test_street_lamps.gd.
- Removing the City street_lamp layer also moves the other City props, because each layer's random seed follows its position in the list.
- Desktop screenshots at midnight stayed under 100 draw calls. The police pursuit map (288 lamps, 66k triangles) takes about half a second longer to load.
- Not done: phone check of lamp brightness, fill rate on Low and Medium, and load time on pursuit.
