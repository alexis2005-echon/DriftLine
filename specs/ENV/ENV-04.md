---
id: ENV-04
title: City and Suburban Dressing
status: Built
depends_on: [ENV-02, ENV-03]
---
## Story
As a player, the City and Suburban maps each feel like a place, with a landmark I can name.

## Rules
1. City (river crossing). Mood: dusk teal, steel, lamp amber. Ground: dark asphalt, pale pavement, canal water. Props: towers with lit windows, sponsor-free billboards, street lamps, crosswalks, parked cars, bridge rails. Landmark: the river bridge with a lit arch. Life: moving water, steam vents, flickering lit windows. Density: buildings on every block, with an open sight line along the road.
2. Suburban. Mood: lawn green, cream, roof red, pool blue. Ground: striped lawns and light driveways. Props: houses with yards, fences, mailboxes, round trees, pools and a pond with ducks. Landmark: the hilltop water tower. Life: sprinklers, a dog on a lawn, garden lights at dusk. Density: low, with houses set back so corners stay visible.
3. Each map uses its accent colour on curbs, signs and the minimap pin.
4. Both maps meet the ENV-03 prop budgets and the 150 draw call, 400k triangle limit.
5. After dressing, the AI soak runs again. Lap length and the AI line do not change.
Tunables: data/maps/city.json, data/maps/suburban.json, data/environments.json

## Acceptance
- GIVEN a screenshot of each map
  THEN a tester can name the map from the screenshot
- GIVEN build_stats for each map
  THEN prop counts and triangles are inside the ENV-03 budgets
- GIVEN the AI soak on these maps
  THEN zero stuck, DNF or NaN and lap times stay inside the tier windows

## Open questions
(none)

## Implementation notes
- Phase D. Files: data/landmarks.json, data/life.json, scripts/props/landmarks.gd, landmark_meshes.gd, scripts/maps/map_life.gd, assets/shaders/building.gdshader, props.gdshader.
- Built (City): the river arch (stone pylons and an amber arch that lights up at dusk and night) on the bridge crossing; lit windows on every wall by a window-grid shader (none by day, 70% lit at dusk, all at night, a few flicker); street lamps, neon and garden lights as emissive parts; steam vents with capped steam emitters; moving water; towers, billboards (sponsor-free blocks), parked cars, bus stops and the rest of the 13 city props. Built (Suburban): lawn stripes on the ground, the hilltop water tower, pools, mailboxes, fences, hedges, sprinklers with water-spray emitters, a dog pacing a lawn and ducks on the pond.
- The arch stands only on routes that cross the river (bridge_run). The Downtown loop passes 64 m from the bridge, so it has no arch. Ducks need a pond within 80 m of the road.
- Crosswalks: zebra bars across the road on straights, City only (data/dressing.json crosswalks). They are flat road paint in the road mesh, so the 6 m prop rule does not apply.
- Not built: a lit-window texture (the shader draws the grid, no art).
