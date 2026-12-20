---
id: GDM-03
title: Swipe Steering
status: Built
depends_on: [GDM-06]
---
## Story
As a player, I steer only by swiping left and right.

## Rules
1. Steer s = f(horizontal offset from touch-down point); s = ((|Δx| − dz) / (sat − dz))^1.35; dead zone dz 4%, full lock sat 28% of screen width.
2. Sensitivity setting 0.6–1.6×.
3. Release → s eases to 0 in 0.12 s.
4. First finger steers; a second-finger tap is Boost (GDM-06).
Tunables: data/physics.json → steering.*

## Acceptance
- GIVEN a 28% swipe right
  THEN s = +1.0 within 1 frame
- GIVEN finger lifted
  THEN s = 0 within 0.12 s

## Open questions
(none)
- Built (Phase 7 part E): faint touch circle and a steer dot while a finger is down (TouchGuide).
