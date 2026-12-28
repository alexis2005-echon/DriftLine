---
id: GDM-05
title: Drift Physics & Scoring
status: Built
depends_on: [GDM-02, GDM-03, MAP-03]
---
## Story
As a player, I hold the handbrake to slide, keep the slide as long as I like, swing it with the arrows, and score it.

## Rules
1. The car travels in one direction and its nose points past it by the slip angle. Steering alone only turns the direction of travel, as fast as the tyres grip: rate = steer x steer_strength x min(grip_yaw_max, grip_lateral x mu / speed) x handling. It never starts a drift, at any speed.
2. Handbrake above 6 m/s: the slip opens toward 38 degrees with an arrow held (11 with none) and turns the car at up to `drift_turn_rate` (1.55 rad/s x handling x mu). It has no time limit. The slide opens at 3.6/s and closes at 3.4/s; each starts gently (25% when pulled, 30% when released) and is at full rate after 0.3 s. Changing arrow swings the car to the other side. `drifting` is on from the moment the slip passes the surface's enter angle (asphalt 5.5, dirt 4.5) until it falls under the exit angle (3.5, dirt 3) after the handbrake is released; a handbrake pulled in a straight line slows the car but is not a drift.
3. A drift costs speed (`drift_drag`). The drag fades out between 14 and 6 m/s, so a held drift settles at a speed and never stops the car. Released, the car is straight again within 1 s.
3b. Brake lights, tyre sound, smoke, skid marks, scoring and the replay brake flag follow the handbrake and the slip. Rivals, suspects and traffic use the same model.
4. Powerhouse cars have low drift grip (wider, slower slides); Imports have high handling; Electrics get instant torque but a low top-speed cap. Dirt multiplies grip by 0.75 (MAP-03).
5. Scoring: points per tick = |β| (deg) × speed (m/s) × dt × combo × angle factor. The factor ramps smoothly from 0.15 at 5.5° to 1 at 20°, and also paces the combo timer. Combo +1 every 1.5 s of continuous drift at full angle, max ×5. Linked drifts (gap < 0.8 s) keep the combo. Combo breaks on wall hit, or no drift for 2 s; points bank at break.
6. Wall slowdown (replaces the old Wall Kiss, which paid points and boost): every wall contact is a penalty. A graze (impact angle under 20°) slides along the wall and costs 15% speed once per 0.6 s (data/walls.json → graze); any steeper contact costs 30% speed (speed_loss) with a small bounce. Both cut the throttle for 0.4 s, shake the camera, tick the haptic, spark and break the drift combo.
6b. Car contact (ADDED): the player and every AI car collide (two circles per car, equal-mass bounce, 12% speed lost by both, 0.35 s cooldown per car; data/walls.json → collision; logic in scripts/logic/car_collision.gd). Contact also breaks the drift combo. A hard hit (closing 5 m/s or more, scaling from 2 m/s): the car driving in loses 75% of its speed; the other loses control for 2.0 s (steering 25%, throttle 50%, no handbrake or nitrous, yaw kick up to 45°, easing back over the last 0.5 s), then cannot lose it again for 2 s; about equal (within 10%), each gets half of both. Police Pursuit and tandem keep the light bump; traffic is unchanged. Walls are cliff slopes (above 35°), the shore, building footprints and, on maps that have them, guardrails along the road edge. Walls stop the car's body (four corners, nose, tail, from its drawn size), at the face of what is drawn; long moves are tested every 0.5 m; a nose or tail hit turns the car a little away.
7. Payout: drift bonus DD = banked points ÷ 20 (tier-scaled).
8. Smoke, skid marks and the drift haptic start once the drift is visible (9°) and grow to 30° (data/feedback.json → vfx.drift_fx). Tyre squeal volume follows the slip angle from 10°. Smoke is a capped low-poly particle emitter (data/physics.json → perf.smoke_max).
9. Each category has its own grip/handling curve (CAR-01).
All constants in data/physics.json.

## Acceptance
- GIVEN full steering at top speed for 5 s without the handbrake
  THEN no drift
- GIVEN the handbrake and an arrow held for 5 s on asphalt
  THEN one unbroken drift between 30 and 42 degrees
- GIVEN the handbrake released
  THEN the car is straight again within 1 s
- GIVEN the same time at a small and a large angle
  THEN the small angle earns far fewer points per degree and builds no combo
- GIVEN a 3 s drift
  THEN combo = ×3 and points > 0

## Open questions
(none)

## Handbrake drift notes
- Quests: a quick tap (0.15 s) stays under every truck limit (25 and 22 degrees). The cargo run has no slide limit: its boxes are loose (GDM-10). The taxi's pick-up speed is 22 m/s (was 12: a car without a brake cannot get that slow) and the gymkhana goal 4,500 points (was 5,000: the special vehicles pull 40% less hard). The delivery runs need the brake at today's speeds. A scripted player finishes all of them (tests/test_quest_balance.gd).
- Nitro: a tidy lap gives 1,000 to 4,500 points against 4,000 for a full ring, so it fills about once every one or two laps, sooner for a player who drifts for points. Unchanged.
- Tests: tests/test_drift_feel.gd.

## Phase 7 implementation notes
- Built: wall hit (30% speed loss, bounce, shake, haptic), graze slowdown (15%), car-to-car collision, throttle ramp after a hit. No wall kiss, no "WALL KISS" popup. Walls are cliffs, water edges, building footprints, and guardrails on maps flagged in data/walls.json. Tests: tests/test_walls.gd.
