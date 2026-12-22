---
id: MAP-04
title: Terrain from Contour Maps
status: Built
depends_on: [MAP-02, MAP-03]
---
## Story
As a player, the world has hills, water and a skyline shaped like the reference maps.

## Rules
1. Contour spacing sets slope: close lines become the steep rock colour and cliff drop-offs beside the road (slope above 35° is a wall/cliff collider); wide spacing is flat ground where roads and run-off sit; concentric rings are a hill or plateau; V shapes are a valley.
2. The road is flattened and draped on the terrain; water sits below the shore.
3. Buildings come from the black footprints on the 2D maps (taller towards the city centre; Suburban uses houses with pitched roofs).
4. Heights are exaggerated slightly so the hills read from the high game camera (vertical exaggeration value in data).
5. Maps have no scale in the source art; a metres-per-pixel value is set per map, plus start/finish and direction markers.
6. Performance budget: ≤ 120 draw calls, ≤ 150k triangles on screen (props batched with MultiMesh).
Tunables: data/maps/<map>.json

## Acceptance
- GIVEN any map
  THEN a route's road follows the terrain without gaps or floating segments
- GIVEN the City map
  THEN it runs at 60 fps on the reference phone

## Open questions
(none)

## Implementation notes
- Built: heightmap terrain (296 x 599 cells, 3 px per cell) in chunked meshes with a draw distance from the quality preset, flat water from the water mask, roads draped on terrain with the terrain flattened under them, slope above 35 degrees marked as cliff (used as walls in Phase 7 part C), low-poly buildings (City taller towards the centre, Suburban houses with pitched roofs) and trees in chunked MultiMeshes kept away from roads and water.
- The map pack comes from map-reference/proposed-map.png: tools/trace_reference.py cuts the red routes and blue water out of each of the six panels (skeleton -> road graph, saved in tools/traced_routes.json), and tools/gen_map_pack.py builds the maps from that trace. Road layout, junctions and water follow the reference; the art has no scale or elevation, so metres-per-pixel is set per map (MPP_BY_MAP) and heights, buildings and trees are generated to fit.
- Routes are picked from the traced graph (sprints between far junctions, circuits as closed cycles) and every road chain is eased to a 20 m corner radius and then sharpened (unsharp mask, tools/gen_map_pack.py SHARPEN) down to a 13 m floor, so corners are tight enough to ask for a drift while cars and the AI can still drive them. Lengths stay inside the MAP-02 lap windows (checked by the per-car soak).
- Fixed: before this, the generator never read the reference image; the six layouts were invented.
