---
id: ENV-17
title: Smackables
status: Built
depends_on: [ENV-10, ENV-11]
---
## Story
As a player, I can hit what stands beside the road, so leaving the road looks and feels like something.

## Rules
1. Every drawn prop has a kind: soft (bushes), light (cones, bins, fences and so on), heavy (lampposts, hydrants and so on), solid (trees, rocks and so on) or none. Kits that were already walls stay walls. What is not drawn cannot be hit.
2. Trees, rocks and other solid things stop the car like a wall.
3. Guardrails, road closed barriers, police roadblocks and parked cars in lots work as before and never break.
4. Knocked down things stay down until restart or the next event. In a time trial they are back at each lap start.
5. Everything that can be hit within 8 m of a road is placed the same on Low, Medium and High. The graphics setting only thins out scenery further away.
6. The six guardrail maps have soft and light things on the shoulder, clear of starts, tunnels, bridges, junctions, sharp insides and gutters.
7. A struck thing flies, topples, splits or is flattened. A fallen lamp loses its glow and its pool. A struck tree drops leaves and stays.
8. Restart puts everything back. Replay and photo mode play the recorded knocks and never re-simulate them.

The hit rules are in GDM-40.

Tunables: data/smackables.json, data/prop_kits.json, data/props.json

## Acceptance
- GIVEN Low and High on an open map and on a guardrail map
  THEN the same things near the road can be hit
- GIVEN any kit in prop_kits.json
  THEN it has a kind
- GIVEN a restart
  THEN every knocked thing stands again

## Open questions
(none)

## Implementation notes
- Files: scripts/logic/smack_index.gd, scripts/vfx/smack_fx.gd, scripts/logic/vehicle_sim.gd, scripts/maps/map_builder.gd, road_dressing.gd, lamp_builder.gd, scripts/props/prop_placer.gd, tests/test_smackables.gd.
- A replay does not show the leaves of a struck tree.
