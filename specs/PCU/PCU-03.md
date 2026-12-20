---
id: PCU-03
title: Five Performance Parts
status: Built
depends_on: [PCU-01, CAR-01, GDM-06]
---
## Story
As a player, each part changes one thing I can feel.

## Rules
1. Engine → acceleration / torque curve; Drivetrain → top speed; Suspension → steering response (handling); Tires → drift grip and grip recovery; Turbo → boost capacity and thrust.
2. Stat changes map to physics through data/stat_mapping.json (CAR-01) and data/physics.json.
3. Turbo tier adds 0.25 s to the boost duration per tier (Budget 1 ... Drift Wizard 4).

## Acceptance
- GIVEN +20 Turbo
  THEN boost lasts 2.5 s + 4 × 0.25 s = 3.5 s at most
- GIVEN +13 Drivetrain
  THEN top speed rises by the mapped amount ±1%

## Open questions
(none)
