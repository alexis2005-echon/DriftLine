---
id: GDM-05
title: Drift Physics & Scoring
status: Built
depends_on: [GDM-02, GDM-03, MAP-03]
---
## Story
As a player, a big swipe breaks traction into a slide I can hold and score.

## Rules
1. Arcade model per 60 Hz tick: fwd = unit(heading θ); lat = perpendicular(fwd); v_f = dot(v, fwd); v_l = dot(v, lat); β = atan2(v_l, v_f) (slip angle); ω = s · steerRate(speed) · handling; grip = drifting ? gripDrift : gripHigh; v_l *= (1 − grip · dt); v_f += engineForce(speed) · dt − drag · v_f².
2. DRIFT when |β| > 12° (exit when |β| < 7°, hysteresis). Dirt entry per MAP-03 (|β| > 9°).
3. Drift Assist: if |β| > 55° → counter-steer toward 55°.
4. Powerhouse cars have low gripDrift (long, lazy slides); Imports have high handling; Electrics get instant torque but a low top-speed cap. Dirt multiplies grip by 0.75 (MAP-03).
5. Scoring: points per tick = |β| (deg) × speed (m/s) × dt × combo. Combo +1 every 1.5 s of continuous drift, max ×5. Linked drifts (gap < 0.8 s) keep the combo. Combo breaks on wall hit, or no drift for 2 s; points bank at break.
6. Wall slowdown (replaces the old Wall Kiss, which paid points and boost): every wall contact is a penalty. A graze (impact angle under 20°) slides along the wall and costs 15% speed once per 0.6 s (data/walls.json → graze); any steeper contact costs 30% speed (speed_loss) with a small bounce. Both cut the throttle for 0.4 s, shake the camera, tick the haptic, spark and break the drift combo.
6b. Car contact (ADDED): the player and every AI car collide (two circles per car, equal-mass bounce, 12% speed lost by both, 0.35 s cooldown per car; data/walls.json → collision; logic in scripts/logic/car_collision.gd). Contact also breaks the drift combo. Walls are cliff slopes (above 35°), the shore, building footprints and, on maps that have them, guardrails along the road edge.
7. Payout: drift bonus DD = banked points ÷ 20 (tier-scaled).
8. Smoke, skid marks and tire squeal start at drift entry. Smoke is a capped low-poly particle emitter (data/physics.json → perf.smoke_max); skid marks and squeal are not built yet.
9. Each category has its own grip/handling curve (CAR-01).
All constants in data/physics.json.

## Acceptance
- GIVEN a 40%+ swipe above 15 m/s
  THEN drift starts within 0.25 s
- GIVEN a 3 s drift
  THEN combo = ×3 and points > 0

## Open questions
(none)

## Phase 7 implementation notes
- Built: wall hit (30% speed loss, bounce, shake, haptic), graze slowdown (15%), car-to-car collision, throttle ramp after a hit. No wall kiss, no "WALL KISS" popup. Walls are cliffs, water edges, building footprints, and guardrails on maps flagged in data/walls.json. Tests: tests/test_walls.gd.
