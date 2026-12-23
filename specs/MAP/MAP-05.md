---
id: MAP-05
title: Complete Maps
status: Draft
depends_on: [MAP-02, MAP-04]
---
## Story
As a player, each location is one complete map: the same roads, buildings, trees and landmarks whichever event I run.

## Rules
1. Each map has one road graph: junction nodes, and edges that carry their final road shape. Corners are eased and sharpened once, on the edges. Roads and routes both come from the graph.
2. A route is an ordered list of edges with directions. Its points are made from those edges, with a rounded turn of at least 13 m radius at each junction.
3. Every route point lies within 1 m of a road, except inside a junction. The length of each existing route stays within 5% of the baseline.
4. Each junction has one paved area covering every turn used by any event on that map. The road looks the same whichever event runs.
5. Police Pursuit on City and Suburban uses the same graph.
6. Heights, buildings, trees, water and minimaps are generated so that nothing stands on a road. The generator stays deterministic.
7. A track is built in two layers. World: terrain, water, all roads, kerbs, buildings, trees, props, landmarks, map life; it depends only on the map, the night setting and the quality preset. Event: start and finish, checkpoints, grid, brake markers, corner boards, barriers.
8. Landmarks and props are placed from the whole road network. Each landmark stands at the nearest legal spot to its position in the plan. Structures across a road (river arch, tunnel, footbridge) always stand on their road.
9. Roads are split into chunks with a visibility range. Every map stays inside the ENV-08 limits; if one does not, detail is reduced on roads far from the camera, never by removing roads. Load time grows by at most 40%.
10. Coastal gains 4 roads and Closed Circuit 3, each joined to the nearest road as a proper junction, with slopes of 12% or less, off water and cliffs (a road may move up to 25 m). Coastal's new roads may have a few houses, at least 8 m from any road.
11. Car physics, prices, rewards, map ids, route ids and the circuit_loop test track do not change.

## Acceptance
- GIVEN any map
  THEN every edge joins two nodes and every route is a connected edge path
- GIVEN any route
  THEN its points lie on roads
- GIVEN any map
  THEN no building, tree or prop stands within the road
- GIVEN two events on the same map
  THEN the world is identical
- GIVEN any existing route
  THEN the AI finishes 2 laps with zero stuck or DNF and no more wall hits than the baseline

## Open questions
(none)

## Baseline
Measured before any change (commit fe2bd3f), headless, `ai_soak.gd -- laps=2` (seed 20261220, car 1) and one load of each route with meshes. Length and radius are the game's PathSamples values. Triangles are the whole map from the MAP print: terrain + water + buildings + trees + props + landmarks + grass (not on-screen counts; road meshes are not in the print). Load times were taken while another Godot session was open, so treat them as +-15%.

| Route | Length m | Tightest R m | AI lap s | Wall hits | Stuck | DNF | Load ms | Triangles |
|---|---|---|---|---|---|---|---|---|
| mountain_pass:summit_run | 1407.4 | 13.5 | 74.4 | 0 | 0 | 0 | 4068 | 440773 |
| mountain_pass:ridge_loop | 1475.6 | 14.1 | 74.5 | 0 | 0 | 0 | 3760 | 441211 |
| city:downtown_loop | 1277.7 | 13.0 | 60.6 | 0 | 0 | 0 | 3224 | 444798 |
| city:riverside_loop | 1228.3 | 14.5 | 60.6 | 0 | 0 | 0 | 3298 | 444938 |
| city:bridge_run | 1659.3 | 15.1 | 80.9 | 0 | 0 | 0 | 3352 | 445828 |
| suburban:hilltop_loop | 1385.3 | 13.7 | 68.1 | 0 | 0 | 0 | 3274 | 697082 |
| suburban:cul_de_sac_sprint | 1346.8 | 13.0 | 66.7 | 0 | 0 | 0 | 3228 | 698584 |
| suburban:pond_run | 1272.4 | 15.7 | 63.0 | 0 | 0 | 0 | 3005 | 695681 |
| closed_circuit:closed_circuit_lap | 1552.5 | 13.4 | 74.4 | 0 | 0 | 0 | 3106 | 369954 |
| closed_circuit:grand_circuit | 2057.8 | 24.5 | 97.4 | 0 | 0 | 0 | 3518 | 373363 |
| coastal:coastal_run | 1886.4 | 13.0 | 91.5 | 0 | 0 | 0 | 4548 | 516813 |
| dirt_rally:dirt_rally_loop | 1317.6 | 14.1 | 71.3 | 0 | 0 | 0 | 3026 | 390788 |

Police Pursuit (150 s runs): city 4.4 km, suburban 5.2 km driven, both 0 stuck, 0 wall hits.

## Implementation notes

### Stage 1: one road network per map (built)
- `tools/gen_map_pack.py` holds one graph per map (`graph`, `roads_px` one polyline per edge, `junctions`, `turns_px`). Routes carry `edges [[edge, 1|-1]]` and their points are made from those edges.
- The old route pass had run to its iteration limit on junction kinks and cut corners far from the drawn road (Summit Run was 19% shorter than its road). So edges that an existing route uses take that route's old line, and their junctions move onto it (sprints decide shared edges before circuits). The road moved to the route; lengths stayed within 1.3% and AI lap times within 2% of the baseline.
- A junction turn is left as built when it is already 13 m radius or wider, otherwise it is a tangent Bezier that grows until it is.
- The Closed Circuit lap's link across the neck is now a road edge of its own.
- Police Pursuit drives the same graph: `TrackGen.network_roads` and `suspect_walk` (corners eased to 20 m).
- Labels, landmark anchors, new roads and new events come from `tools/map_plan.json`, extracted from `docs/unified_maps_plan.json`.
- Junction paving also covers the turns of the plan's new events that already match the roads; the Coastal and Neck Circuit ones follow once their roads exist (stage 4).

### Stage 2: World and Event layers (built)
- `scripts/track.gd` builds two nodes: `World` (terrain, water, every road, kerbs, guardrails, junction paving, buildings, trees, props, landmarks, map life) and `Event` (start and finish marks, checkpoints, brake markers, corner boards, gantry). Two events on one map build the same World.
- Road meshes are cut into 256 m chunks (`ChunkedSurface`) that hide beyond 420 m. `RoadIndex` answers "how far is the nearest road" for props, trees, grass and guardrails.
- Each landmark stands at the legal spot nearest its position in the map plan; structures across a road use the straight stretch nearest that position.
- Prop budgets in `data/props.json` are now whole-network totals: mountain_pass 1500 instances, city 1400, suburban 1300 (110000 triangles), dirt_rally 1000.
- Dev argument for bot runs: `track=<map:route>`.

Rendered on an AMD 610M (limits: under 150 draw calls and 400k triangles on Medium):

| Run | Draw calls | Primitives |
|---|---|---|
| city:downtown_loop, Medium | 84 | 58587 |
| city:bridge_run, Medium | 67 | 59279 |
| city, High | 101 | 180925 |
| suburban, Medium | 90 | 61479 |

Whole-map triangles and load time after stage 2 (road meshes are not in the triangle count, as in the baseline):

| Map | Triangles | Load s, before | Load s, after |
|---|---|---|---|
| mountain_pass | 461172 | 3.8-4.1 | 3.5 |
| city | 458704 | 3.2-3.4 | 4.2 |
| suburban | 758856 | 3.0-3.3 | 3.6 |
| coastal | 515129 | 4.5 | 3.9 |
| dirt_rally | 425105 | 3.0 | 3.4 |
| closed_circuit | 374816 | 3.1-3.5 | 2.9 |

### Stage 4: new roads (built)
- All planned roads are in: Coastal 4, Closed Circuit 3. Each end joins the nearest road; an edge is split there unless a junction is within 20 m. Existing routes drive both halves, so their points do not change.
- The planned Coastal roads climb about 63 m, which was 40-46% on the generated hills. Moving a road 25 m could not fix that, so the generator cuts and fills the heights along the new roads. No road moved and none was left out. Tested in game: slopes 12% or less, no water, no cliffs.
- `TerrainMap.flatten_under` now keeps its averaging window centred and lets the nearest road sample set a cell's height. Before, each edge averaged one side only at its ends, so heights stepped at junctions (from stage 2).
- Coastal has 6 houses beside the new roads, at least 8 m from any road.
