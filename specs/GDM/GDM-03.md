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
5. Setting `steer_control`: "floating" (default, rules 1-4) or "fixed". Old saves get "floating".
6. The ring is drawn at 0.4 of the full-lock travel in both modes (about 121 px at 1080 wide). Visual only: dead zone,
   full lock, curve and sensitivity do not change, and the dot reaches the ring edge at full lock.
7. Fixed: the ring is always visible during a race (even with `touch_guide` off), centred, 460 px above the bottom safe
   edge at 1080 wide, above the speed gauge. Steering is measured from the ring centre. A touch grabs the control only
   within 1.75 x the ring radius; a grabbed finger may slide anywhere until it lifts. While steering, a second finger
   anywhere boosts. A touch outside the grab area does nothing, and does not stop a later finger on the ring.
8. Fixed: the hint reads "slide to steer" and sits above the ring.
9. A mode changed in the pause menu applies on resume, with any held finger cleared.
Tunables: data/physics.json → steering.*; data/feedback.json → steering_ring.*

## Acceptance
- GIVEN a 28% swipe right
  THEN s = +1.0 within 1 frame
- GIVEN finger lifted
  THEN s = 0 within 0.12 s

- GIVEN fixed control WHEN a finger lands 2 ring radii from the centre
  THEN the car does not steer.
- GIVEN a save without `steer_control`
  THEN it loads as "floating".

## Open questions
(none)
- Built (Phase 7 part E): faint touch circle and a steer dot while a finger is down (TouchGuide).
- Built (steering control): `SwipeSteer.ring_radius/ring_centre/grabs` (pure), `SwipeInput.fixed`, `TouchGuide`.
  In fixed mode the SLOWED tag draws to the right of the ring, and the ring bottom meets the outer edge of the boost arc.
  The settings screen has a "Steering control" row. Tutorial text still says "swipe".
