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
6. Wall Kiss (ADDED): a close, shallow wall contact during a drift (impact angle under 20°) is a kiss, not a crash: no speed loss to speak of, +500 × combo drift points and a boost bonus, with sparks. Tunables: data/walls.json → kiss.
6b. Wall hit: any other wall contact costs 30% speed (data/walls.json → speed_loss), a small bounce, camera shake and a haptic tick, and breaks the drift combo. Walls are cliff slopes (above 35°), the shore, building footprints and, on maps that have them, guardrails along the road edge.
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
- Built: wall hit (30% speed loss, bounce, shake, haptic), wall kiss, throttle ramp after a hit. Walls are cliffs, water edges, building footprints, and guardrails on maps flagged in data/walls.json. Tests: tests/test_walls.gd.
