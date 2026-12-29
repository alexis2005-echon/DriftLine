---
id: PCU-03
title: Six Performance Parts
status: Built
depends_on: [PCU-01, CAR-01, GDM-06]
---
## Story
As a player, each part changes one thing I can feel.

## Rules
1. Engine → acceleration; Suspension → handling; Brakes → stopping power (stat points). Transmission → gears, shift time, top speed +0 to 6%; Turbo → extra thrust; Nitrous → shots (GDM-06).
2. Every part counts its tier bonus toward PR; Turbo and Nitrous count half each.
3. Tyres are sets, not a part: quality adds road grip (Street +2 to 9%, Sport and Off-road 0 to 7%) and life +20% per step. Drift tyres gain life only (12, 16, 21, 28 races) and no PR.
4. Save version 11: Drivetrain → Transmission; every Turbo also gives a Nitrous of its quality.
Tunables: data/parts.json, data/physics.json, data/tyres.json.

## Acceptance
- GIVEN a Pro Transmission
  THEN 6 gears, 0.10 s shifts, +3.9% top speed
- GIVEN an old save with a fitted Turbo
  THEN the car has that Turbo and a Nitrous of the same quality

## Open questions
(none)
