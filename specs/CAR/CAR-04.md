---
id: CAR-04
title: Fictionalization & IP Safety
status: Built
depends_on: [CAR-03]
---
## Story
As the studio, we avoid trademark and trade-dress problems.

## Rules
1. No real logos, badges, brand names or model names anywhere (UI, meshes, audio).
2. Silhouettes are recognizable in spirit but altered: grille, lights, proportions ≥10% different.
3. Six invented makers: Hagane, Asahina, Ironfield, Halvorsen, Valtieri, Ashcombe (data/makers.json). Every car and special vehicle has one in its "maker" field. The full name ("Halvorsen Rennwolf") is shown in story talk and results; the car's own name (display_name, which also builds the GLB path) stays as it is.
4. The data field design_reference_dev_only is for modelers only. The game loader strips it at load time; it is never put in any UI, scene, string table, store listing or marketing.

## Acceptance
- GIVEN an art review
  THEN no asset contains a real emblem or wordmark
- GIVEN each car
  THEN a reference-vs-ingame diff sheet is approved
- GIVEN the loaded game data and the shipped scripts and scenes
  THEN design_reference_dev_only appears nowhere except the loader that strips it

## Open questions
(none)

## Phase 3 implementation notes
- Built: loader strips the field; a GUT test checks scripts, scenes and loaded data; the validator checks car names against a denylist of real brands.
- Not built: art review and diff sheets (need real models).
