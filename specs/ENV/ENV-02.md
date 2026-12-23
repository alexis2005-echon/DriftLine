---
id: ENV-02
title: Road Dressing, Curbs, Chevrons
status: Built
depends_on: [ENV-01, MAP-03, MAP-04]
---
## Story
As a player, I see a tight corner coming and the road looks like a real road.

## Rules
1. Road surface: asphalt shader with low-frequency noise, edge lines, a dashed centre line and faint tyre-wear lanes. Dirt Rally has a gravel road with a darker driven line.
2. Run-off strips beside the road are grass, sand or gravel by map.
3. Red and white curbs run along every corner under 25 m radius, outside edge first. Corners are found from the route curvature (kappas in PathSamples).
4. A chevron board stands 30 m before each such corner. It replaces the old drift zone idea. On Dirt Rally the boards are larger because the surface is slippery (mu 0.75).
5. Guardrail meshes sit exactly where the wall collision already is (road_edge_walls in data/walls.json). Tyre walls line the Closed Circuit.
6. Flare gates at checkpoints and start/finish, and cones, are placed from the route. The flares replace the overhead gates and gantry (ENV-09).
7. Walls slow the car, so guardrails and cliffs look hard and dark. Soft grass is used only for harmless run-off.
8. Corner furniture is generated from curvature at track load, not hand placed, so new routes get it.
9. Skid-mark decals persist for the whole lap on High (cap skid_max stays on Medium).
10. Furniture never changes collision. Soak wall hits for the AI stay at zero.
Tunables: data/dressing.json (per map), data/walls.json, data/settings.json (skid_persist_max)

## Acceptance
- GIVEN a route with a corner under 25 m radius
  THEN curbs cover that corner and a chevron board stands 30 m before it
- GIVEN a corner of 25 m radius or more
  THEN no curbs or chevrons are placed
- GIVEN any wall segment in road_edge_walls
  THEN a guardrail mesh covers it
- GIVEN the AI soak
  THEN wall hit counts stay at zero on every route

## Open questions
(none)

## Implementation notes
- Phase B. Files: scripts/track.gd, scripts/maps/road_dressing.gd, scripts/logic/corner_finder.gd, assets/shaders/road.gdshader, scripts/vfx/skid_marks.gd.
- Built: asphalt shader (world-space noise on the vertex colours), faint tyre-wear lanes on asphalt and darker ruts on dirt, run-off strips by map type (grass, sand, gravel, pavement), red / white curbs on both edges of every corner under 25 m (outside edge first), a chevron board 30 m before each corner on the outside of the bend (1.4x larger on Dirt Rally), checkpoint gates, a chequered start / finish gantry, cones, striped tyre walls on the Closed Circuit, darker taller guardrails on every walled road. Corner furniture comes from CornerFinder at track load.
- Roads are now darker (asphalt #1F2024, dirt #4D3D2E) and Dirt Rally ground is lighter straw, so road against ground is at least 3:1 on all six maps (tests/test_road_dressing.gd). The map accent colour is used on the chevron border; the curbs stay red and white as the plan says.
- Skid marks are now one MultiMesh ring buffer (one draw call). High keeps up to 1500 marks (the whole lap); Medium keeps 48.
- The routes have only 0 to 4 corners under 25 m each, so the dressing is sparse by design of the roads, not by the code.
- Found by rendering: pale patches and broken edge lines on the road. The road is now one mesh lifted 0.14 m and built in six lateral bands, so it follows the terrain across its width. Ground-level effects (skid marks, blob shadows) were raised to match.
- Run-off on the Closed Circuit is tarmac with gravel on the outside of every sharp corner (data/dressing.json corner_runoff).
