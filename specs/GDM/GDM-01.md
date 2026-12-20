---
id: GDM-01
title: Portrait Display & 3D Camera
status: Built
depends_on: []
---
## Story
As a player, I hold the phone upright and see a 3D world from high behind my car.

## Rules
1. Locked portrait; supports 16:9 to 21:9.
2. Perspective camera: FOV 42°, pitch ~52°, ~36 m behind and ~48 m above the car, 0.15 s follow lag, +10% height at top speed.
3. HUD inside OS safe areas (insets from DisplayServer safe area, scripts/ui/safe_area.gd); swipe zone has no buttons (debug buttons sit at the top).
4. Screen zones (plan section 6): top 15% position/lap/drift score/minimap; middle 50% play area (car at ~62% height); bottom 35% swipe zone (no buttons) + boost bar.
5. Camera leads the car along its velocity (look-ahead 4-10 m); slight yaw into drift.
Tunables: data/physics.json → camera.*

## Acceptance
- GIVEN the phone rotates
  THEN the game stays portrait
- GIVEN a 20:9 phone with a notch
  THEN no HUD element is clipped

## Open questions
(none)
