---
id: ENV-06
title: Dirt Rally and Closed Circuit Dressing
status: Built
depends_on: [ENV-02, ENV-03]
---
## Story
As a player, the Dirt Rally and Closed Circuit maps each have a clear identity, and the Circuit's sharp corners are easy to read.

## Rules
1. Dirt Rally. Mood: clay, straw, scrub, barn red. Ground: clay road with a darker driven line, scrub, hay fields. Props: hay bales, barns, wooden fences, tyre stacks, a windmill. Landmark: the red barn at the start line. Life: a dust trail behind every car (the dust and gravel emitters exist), crows, heat haze. Surface mu is 0.75, so chevrons stay large.
2. Closed Circuit. Mood: tarmac, curb red, white, striped grass. Ground: mown grass stripes, tarmac run-off, gravel traps. Props: grandstands, pit lane, gantries, sponsor-free banners, tyre walls, marshal posts. Landmark: the start/finish gantry and the neck link between the two lobes. Life: crowd blobs that cheer on drift combos, a flag waving at the finish. Corners: the sharpest in the pack (about 13 m), with the full curb and chevron set.
3. Each map uses its accent colour on curbs, signs and the minimap pin.
4. Both maps meet the ENV-03 prop budgets and the 150 draw call, 400k triangle limit.
5. After dressing, the AI soak runs again. Lap length and the AI line do not change.
Tunables: data/maps/dirt_rally.json, data/maps/closed_circuit.json, data/environments.json

## Acceptance
- GIVEN a screenshot of each map
  THEN a tester can name the map from the screenshot
- GIVEN a combo of x4 or more on the Circuit
  THEN the crowd cheers
- GIVEN build_stats for each map
  THEN prop counts and triangles are inside the ENV-03 budgets
- GIVEN the AI soak on these maps
  THEN zero stuck, DNF or NaN and lap times stay inside the tier windows

## Open questions
(none)

## Implementation notes
- Phase D. Same files as ENV-04.
- Built (Dirt Rally): the red barn beside the start line, the windmill with turning blades, hay bales, wooden fences, tyre stacks, scrub, barrels, pace-note arrows, straw ground with hay-field stripes, seven crows circling the barn; the dust and gravel emitters already existed. Built (Closed Circuit): striped mown grass, grandstands with a crowd that bobs and jumps when a combo of x4 or more lands (144 blobs, one MultiMesh), waving chequered flags on every flag pole, light towers, banners (sponsor-free), pit boxes, marshal posts, tyre stacks, the footbridge across the narrowest part of the circuit.
- Heat haze on Dirt Rally by day and dusk: a screen-space wobble layer under the HUD (scripts/race/heat_haze.gd), off on Low and with Reduced motion. Gravel traps: gravel run-off on the outside of every sharp corner of the Circuit, in front of the tyre wall.
- Not exact: the "neck link" landmark is the narrowest point found from the lap's shape, not a separately marked road.
