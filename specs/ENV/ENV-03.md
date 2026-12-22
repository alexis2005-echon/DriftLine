---
id: ENV-03
title: Prop Kit Generator
status: Built
depends_on: [ENV-01, MAP-04]
---
## Story
As a player, every map is filled with props that fit it, without slowing the game.

## Rules
1. A new tools/gen_props.gd generates small low-poly prop meshes with baked vertex colour and ambient occlusion, in the same pattern as gen_kits.gd and gen_car_models.gd.
2. Each prop kit has under 300 triangles and one material. The pivot is on the ground and the prop faces +Z.
3. Collision exists only for props that are walls. Buildings already stamp a footprint. All other props are not walls.
4. Placement is computed at map load from data/props.json (scripts/props/prop_placer.gd), seeded per map, so the generated map pack files are untouched. Props stay at least 6 m off the road edge and never sit on the inside line of a corner (the field inside the bend plus a 10 m skirt).
5. Rendering uses chunked MultiMesh through scripts/maps/map_builder.gd, with distance culling and two LODs (full and a simple box). Props beyond 250 m are hidden.
6. On Medium a prop casts a blob shadow, not a real shadow.
7. Optional CC0 packs (Kenney, Quaternius) may supply filler props. Each licence is noted in assets/LICENSES.md. Nothing is copied from another game.
8. Prop budget per map (unique props / MultiMesh instances / triangles): City 16 / ~900 / under 90k, Suburban 14 / ~700 / under 70k, Coastal 10 / ~600 / under 60k, Mountain Pass 9 / ~1200 / under 80k, Dirt Rally 9 / ~500 / under 50k, Closed Circuit 12 / ~400 / under 60k. The triangle numbers are budgets. build_stats reports the real counts.
Tunables: data/prop_kits.json, data/props.json, data/settings.json (prop_density: Low 0.4, Medium 0.7, High 1)

## Acceptance
- GIVEN every prop kit
  THEN it builds and stays under 300 triangles with one material
- GIVEN any placed prop
  THEN it is at least 6 m from every road sample
- GIVEN the AI soak
  THEN wall hit counts stay at zero (props are not walls)
- GIVEN any map
  THEN no per-prop node exists; props live in MultiMesh chunks

## Open questions
(none)

## Implementation notes
- Phase B. Tests: tests/test_props.gd (kit caps, one material, ground pivot, baked meshes, 6 m rule checked by brute force, inside line, budgets, determinism).
- Built: 44 kits as data (data/prop_kits.json, 16 to 80 triangles each), scripts/props/prop_kits.gd and mesh_builder.gd (baked vertex colour and AO), tools/gen_props.gd bakes them to assets/props/<id>.res. Placement layers: roadside, field, corner, at_s. MapBuilder draws them as chunked MultiMeshes per kit, full kit up to 110 m, one box per prop up to 250 m, nothing beyond.
- Deviation from the plan: no props_px layer in the map JSON (see rule 4). No CC0 packs are used, so assets/LICENSES.md has nothing to add.
- Counts at High (budget): City 812 (900), Suburban 576 (700), Coastal 509 (600), Mountain Pass 1112 (1200), Dirt Rally 469 (500), Closed Circuit 157 (400). Triangles are all far under budget (6k to 40k). Landmarks and the "life" props of ENV-04 to 06 add more layers and kits.
- Draw calls were not measured: the headless renderer reports none. Check the PERF: line on a real device (ENV-08).
