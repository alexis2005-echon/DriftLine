---
id: ENV-05
title: Coastal and Mountain Dressing
status: Built
depends_on: [ENV-02, ENV-03]
---
## Story
As a player, the Coastal and Mountain Pass maps each have their own mood and a clear landmark, and the walls look dangerous.

## Rules
1. Coastal. Mood: sand, sea, foam, palm. Ground: sand, a wet-sand band, cliff rock inland. Props: palms, piers, beach huts, a lighthouse, surf boards, rock stacks. Landmark: the lighthouse on the headland. Life: animated water with a foam line, gulls, sun glints. Walls: guardrails on the sea side (collision already exists).
2. Mountain Pass. Mood: rock, pine, snow, ochre. Ground: grey rock, thin grass, snow above the ridge. Props: pines, boulders, hairpin barriers, a tunnel mouth, a stone chapel. Landmark: the summit lookout. Life: valley fog, drifting cloud shadows, falling-rock warning signs. Walls: cliff faces and guardrails, drawn hard and dark.
3. Each map uses its accent colour on curbs, signs and the minimap pin.
4. Both maps meet the ENV-03 prop budgets and the 150 draw call, 400k triangle limit.
5. After dressing, the AI soak runs again. Lap length and the AI line do not change.
Tunables: data/maps/coastal.json, data/maps/mountain_pass.json, data/environments.json

## Acceptance
- GIVEN a screenshot of each map
  THEN a tester can name the map from the screenshot
- GIVEN a cliff or sea-side wall
  THEN it is drawn as a hard rail or rock face
- GIVEN build_stats for each map
  THEN prop counts and triangles are inside the ENV-03 budgets
- GIVEN the AI soak on these maps
  THEN zero stuck, DNF or NaN and lap times stay inside the tier windows

## Open questions
(none)

## Implementation notes
- Phase D. Same files as ENV-04.
- Built (Coastal): the lighthouse on the headland (most water around), wet-sand band at the shore, beach huts, surf racks, umbrellas, buoys, lifeguard tower, dune grass, rock stacks, animated water, gulls circling the lighthouse (8 birds, one MultiMesh). Built (Mountain Pass): snow above 120 m, the summit lookout on the highest ground near the road, the stone chapel, the tunnel mouth (rock portal across the road, visual only and short, so the camera keeps the road in view), boulders, cairns, snow posts, hairpin barriers on the outside of every sharp corner, falling-rock warning signs, three drifting cloud shadows (decals), valley fog from the height fog on High.
- Walls stay hard and dark: guardrails come from ENV-02; the cliffs are rock-grey terrain. Cars drive through the tunnel mouth; it has no collision and does not change the AI line (soak: 0 wall hits).
