---
id: GDM-05
title: Drift Physics & Scoring
status: Built
depends_on: [GDM-02, GDM-03, MAP-03]
---
## Story
As a player, a medium swipe breaks traction into a slide that holds for as long as I keep steering, and I can score it.

## Rules
1. Arcade model per 60 Hz tick: fwd = unit(heading θ); lat = perpendicular(fwd); v_f = dot(v, fwd); v_l = dot(v, lat); β = atan2(v_l, v_f) (slip angle); ω = s · steerRate(speed) · handling; grip = drifting ? gripDrift : gripHigh; v_l *= (1 − grip · dt); v_f += engineForce(speed) · dt − drag · v_f².
2. DRIFT when |β| > 5.5° and |steer| ≥ 0.3 (exit when |β| < 3.5°, hysteresis). Dirt: enter 4.5°, exit 3°. Steering under 0.3 never starts a drift. Grip: gripHigh 8, gripDrift 4.5; 0.7 of the killed sideways speed comes back as forward speed. Under 0.1 steer a drift uses gripDrift × 1.3, so the car straightens within about 0.55 s. A medium drift (0.4-0.5 steer) sits near 11-15° and costs about 8-12% speed; full lock sits at 30° or more. Rivals, suspects and traffic use the same model.
3. Drift Assist: if |β| > 55° → counter-steer toward 55°.
4. Powerhouse cars have low gripDrift (long, lazy slides); Imports have high handling; Electrics get instant torque but a low top-speed cap. Dirt multiplies grip by 0.75 (MAP-03).
5. Scoring: points per tick = |β| (deg) × speed (m/s) × dt × combo × angle factor. The factor ramps smoothly from 0.15 at 5.5° to 1 at 20°, and also paces the combo timer. Combo +1 every 1.5 s of continuous drift at full angle, max ×5. Linked drifts (gap < 0.8 s) keep the combo. Combo breaks on wall hit, or no drift for 2 s; points bank at break.
6. Wall slowdown (replaces the old Wall Kiss, which paid points and boost): every wall contact is a penalty. A graze (impact angle under 20°) slides along the wall and costs 15% speed once per 0.6 s (data/walls.json → graze); any steeper contact costs 30% speed (speed_loss) with a small bounce. Both cut the throttle for 0.4 s, shake the camera, tick the haptic, spark and break the drift combo.
6b. Car contact (ADDED): the player and every AI car collide (two circles per car, equal-mass bounce, 12% speed lost by both, 0.35 s cooldown per car; data/walls.json → collision; logic in scripts/logic/car_collision.gd). Contact also breaks the drift combo. Walls are cliff slopes (above 35°), the shore, building footprints and, on maps that have them, guardrails along the road edge.
7. Payout: drift bonus DD = banked points ÷ 20 (tier-scaled).
8. Smoke, skid marks and the drift haptic start once the drift is visible (9°) and grow to 30° (data/feedback.json → vfx.drift_fx). Tyre squeal volume follows the slip angle from 10°. Smoke is a capped low-poly particle emitter (data/physics.json → perf.smoke_max).
9. Each category has its own grip/handling curve (CAR-01).
All constants in data/physics.json.

## Acceptance
- GIVEN 0.45 steer above 15 m/s
  THEN drift starts within 0.4 s and holds while the steering holds
- GIVEN 0.25 steer
  THEN no drift starts
- GIVEN a drift and the steering released
  THEN the car grips again within about 0.55 s and does not flicker back
- GIVEN the same time at a small and a large angle
  THEN the small angle earns far fewer points per degree and builds no combo
- GIVEN a 3 s drift
  THEN combo = ×3 and points > 0

## Open questions
(none)

## Continuous drift notes
- Quests: truck yaw limits are now 25° and 22° (full lock peaks near 31°, so 35° could never tip). Delivery spill limits (28°, 22°) and point targets are unchanged.
- Tests: tests/test_drift_feel.gd.

## Phase 7 implementation notes
- Built: wall hit (30% speed loss, bounce, shake, haptic), graze slowdown (15%), car-to-car collision, throttle ramp after a hit. No wall kiss, no "WALL KISS" popup. Walls are cliffs, water edges, building footprints, and guardrails on maps flagged in data/walls.json. Tests: tests/test_walls.gd.
