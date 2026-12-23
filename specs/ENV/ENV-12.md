---
id: ENV-12
title: Car Body Motion
status: Built
depends_on: [ENV-07, CAR-03, GDM-05, GDM-21]
---
## Story
As a player, I see my car lean, squat and shudder, and its wheels turn, so it feels like a car and not a sliding block.

## Rules
1. Visual only. It reads the car's motion and never changes CarModel, collisions, AI or results.
2. Body roll: leans to the outside of the turn in proportion to lateral acceleration, at most 6°.
3. Pitch: the nose lifts on acceleration and boost and dips on braking, at most 3°.
4. Front wheels turn with steering (at most 28°, smoothed). All wheels spin with speed; the spin per physics tick is capped so wheels never seem to turn backwards. In a drift the front wheels counter-steer: from a 6° slip angle they leave the steering and point along the direction of travel, fully by 11°, still at most 28°.
5. Wall hits and car bumps give a short damped wobble towards what was hit, larger for a harder hit than for a graze.
6. Only the body pivots, about axle height. Paint, stripe, badge, body kits, police light bar, headlamps and tail lamps move with it. Wheels, beams, blob shadow, name tag, player ring and particles do not.
7. Applies to every roster car, the specials, rivals, police and traffic. Each car has three wheel meshes: two front, one rear pair.
8. Replay shows the same motion from the recorded poses, freezes when paused and resets on seek. Respawn and place() reset it.
9. Reduced motion: no roll, pitch or wobble; the wheels still turn and spin.
10. Stays under 150 draw calls and 400k triangles.
Tunables: data/feedback.json -> body_motion

## Acceptance
- GIVEN a right turn
  THEN the body leans left
- GIVEN braking
  THEN the nose dips
- GIVEN a hit
  THEN the body wobbles and settles level
- GIVEN Reduced motion
  THEN roll, pitch and wobble are zero

## Open questions
- Draw calls on the phone (each car adds 3); the headless renderer reports 0.

## Implementation notes
- Files: scripts/logic/body_motion.gd, scripts/car_controller.gd, scripts/cars/car_glb.gd, car_kit.gd, car_models.gd, data/feedback.json, tests/test_body_motion.gd, tests/test_car_glb.gd.
- Body kits are children of the body mesh; hand-made car scenes (assets/cars/<id>.tscn) have no rig and stay rigid.
- Traffic hits and car bumps reach the wobble through contact_flash, wall hits also through the sim's counter.
