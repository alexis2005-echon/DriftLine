---
id: MAP-03
title: Surface Physics
status: Built
depends_on: []
---
## Story
As a player, dirt feels loose and asphalt feels grippy.

## Rules
1. Asphalt μ 1.0; Dirt μ 0.75 with drift entry at |β| > 9°; puddles μ 0.5 for 0.4 s.
2. Dirt adds dust particles and gravel spray; asphalt adds smoke and skids. Dust and gravel are pooled particles capped by the quality preset (dust_max, gravel_max).
3. Tires part reduces the dirt grip penalty by up to 40%.
Tunables: data/surfaces.json

## Acceptance
- GIVEN same car and swipe
  THEN dirt drift starts earlier than asphalt
- GIVEN Drift Wizard tires
  THEN dirt μ ≥ 0.85

## Open questions
(none)

- Built (Phase 7): dirt dust and gravel spray emitters, capped by dust_max / gravel_max in data/settings.json.

## Off-road slowdown
- Off the road (past a 1 m shoulder) the ground also caps speed: pavement 85% of the car's top speed, loose dirt 80%, grass 70%, rock 65%, sand 60%, set per map in data/surfaces.json "offroad". A faster car is dragged down to the cap. Off-road tyres lose 40% of that slowdown. AI cars follow the same rule.
