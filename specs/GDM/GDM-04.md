---
id: GDM-04
title: Auto Braking
status: Built
depends_on: [GDM-02, GDM-05, MAP-02]
---
## Story
As a player, the car slows itself for corners so I can focus on drifting.

## Rules
1. Looks 1.5 s ahead on the racing line; v_safe = √(μ·g/κ) × (1 + drift allowance 0.15).
2. If v > v_safe, apply brake force ∝ (v − v_safe); brake lights + HUD pill.
3. Never brakes on straights or while Boost is firing.
4. The look-ahead follows the direction of travel on the nearest road (driving against the road direction looks backwards along it).
Tunables: data/physics.json → autobrake.*

## Acceptance
- GIVEN a hairpin approached at top speed
  THEN apex speed ≤ v_safe +5%
- GIVEN a straight
  THEN brake force = 0

## Open questions
(none; MAP-02 racing-line spline is Phase 7, Phase 1 uses the test-track spline as a stand-in)
- Built (Phase 7 part F): assist calibrator in Settings, a slider from less to more assist on top of the Full / Light preset (data/settings.json assist). More assist brakes up to 50% harder and takes corners 10% slower; less assist brakes up to 50% softer and allows 20% more corner speed.
