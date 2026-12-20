---
id: MAP-04
title: Terrain from Contour Maps
status: Draft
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
- Not built. The map pack (data/maps/driftline_map_pack/) was not found in the project when this phase ran, so the heightmap importer, water, drape, cliffs, buildings and trees were not started. No map data was invented.
