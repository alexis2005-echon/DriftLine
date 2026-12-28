---
id: ENV-13
title: Headlights That Light the Road
status: Built
depends_on: [ENV-10, ENV-11, GDM-15]
---
## Story
As a player, I can read the road at night.

## Rules
1. The player's headlights are real lights: two on Medium and High (80 m), one on Low (60 m), without shadows. On High the two nearest rivals have them too; other rivals keep a glow on the road.
2. A soft edge light keeps the player's own car readable at night, fainter with the lights on.
3. Every change of the lights fades over 0.45 s.

Tunables: data/feedback.json -> lights

## Acceptance
- GIVEN lights switched off THEN the light on the road fades and ends at none

## Implementation notes
- Files: scripts/car_controller.gd, assets/shaders/headlight, headlamp, edge_light, tests/test_headlights.gd.
- Not done: phone check.
