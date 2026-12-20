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
2. Dirt adds dust particles and gravel spray; asphalt adds smoke and skids.
3. Tires part reduces the dirt grip penalty by up to 40%.
Tunables: data/surfaces.json

## Acceptance
- GIVEN same car and swipe
  THEN dirt drift starts earlier than asphalt
- GIVEN Drift Wizard tires
  THEN dirt μ ≥ 0.85

## Open questions
(none)
