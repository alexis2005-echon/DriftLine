---
id: ENV-15
title: Roadside Bushes, Trees and Buildings
status: Built
depends_on: [ENV-03, MAP-04]
---
## Story
As a player, I race through places, not empty fields.

## Rules
1. Bushes for each map stand 3 m or more from the road edge, behind the guardrail line. They never stop a car.
2. More trees on every map (tree_mult).
3. The buildings and big props in the map data now have models, and tools/place_roadside.gd adds shops, kiosks, cabins, houses, barns and stands. Those with a solid size are walls.
4. Low draws fewer bushes, as with other props.

Tunables: data/props.json, data/prop_kits.json, data/roadside.json

## Acceptance
- GIVEN any map THEN no prop, tree or building stands in the road

## Implementation notes
- Files: scripts/props/prop_placer.gd, scripts/maps/map_builder.gd, scripts/track.gd, tools/place_roadside.gd, tests/test_props.gd. City at night draws about 158 calls against the limit of 150; it was 154 before this.
- Not done: phone check.
