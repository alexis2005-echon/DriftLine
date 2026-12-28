---
id: GDM-04
title: Auto Braking
status: Replaced
depends_on: [GDM-02, GDM-05, MAP-02]
---
**Replaced by GDM-05 (handbrake) and SYS-03 (rivals).** The player's car never brakes by itself: nothing but the
handbrake, walls and other cars slows it. The settings `autobrake` and `autobrake_assist`, the AUTO-BRAKE pill and the
calibrator are gone. Rivals, suspects and traffic keep the braking law below: `scripts/logic/corner_speed.gd`
(`CornerSpeed`), data/physics.json -> ai_brake.*

## Rules that still apply to rivals, suspects and traffic
1. v_safe = sqrt(mu * g / curvature) * (1 + allowance), from the sharpest curvature in the look-ahead.
2. Above it, brake force is proportional to (v - v_safe), capped at the car's own brake: 12 m/s2, or 13 / 14 / 16 / 18 with a Budget / Sport / Pro / Drift Wizard Brakes part. The player's brake button uses the same number. No braking on straights.

## Acceptance
- GIVEN the player on a straight or in a corner with no input
  THEN there is no brake force at all
- GIVEN a rival and a hairpin
  THEN the rival brakes for it

## Open questions
(none)
