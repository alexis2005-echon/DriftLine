---
id: GDM-02
title: Automatic Acceleration
status: Built
depends_on: []
---
## Story
As a player, I never press gas; the car always drives.

## Rules
1. Throttle = 100% unless wall recovery is active. Rivals, suspects and traffic also lift while they brake.
2. After a wall hit, throttle ramps 0 → 100% over 0.4 s (data/walls.json → throttle_ramp_s).
3. Acceleration curve from Engine stat; top speed from Drivetrain stat.
Tunables: data/physics.json → accel.*, data/cars.json → stats.

## Acceptance
- GIVEN GO with no input
  THEN the car accelerates
- GIVEN 10 s on a straight
  THEN speed reaches the car's top speed ±2%

## Open questions
(none)
