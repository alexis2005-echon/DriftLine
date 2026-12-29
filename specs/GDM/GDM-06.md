---
id: GDM-06
title: Nitrous, Turbo and Gearbox
status: Built
depends_on: [GDM-05, GDM-03, PCU-03]
---
## Story
As a player, I change gear automatically, a turbo pushes by itself and I spend a few nitrous shots per race.

## Rules
1. Gearbox: 5, 5, 6, 6, 7 gears (none to Drift Wizard Transmission), shift time 0.28 to 0.06 s. Gears end at uneven shares of top speed (5 gears: 0.22, 0.39, 0.58, 0.79, 1.0; 6 and 7 in data/physics.json); down 3% under its start. Thrust = acceleration x (end of gear 1 / end of this gear)^0.6 x torque curve by revs (0.70, 0.90, 1.0, 0.95, 0.80 at revs 0, 0.35, 0.65, 0.85, 1). Drag grows with speed squared and equals the thrust exactly at top speed. An upshift keeps 35% of the thrust; every geared car pulls 16% harder. No upshift while drifting or braking. Electric cars have one gear, strong at low speed and falling with speed. Stock on a flat road: a 175 km/h car does 0-100 in 5-7 s and 90% of top in 14-18 s; a 320 km/h car in 2.5-3.5 s and 16-20 s.
2. Turbo: automatic. +4, 6, 9, 12% thrust times spool; spool fills in 1.0 to 0.5 s above 40% revs, keeps 35% at a shift, empties on the brake.
3. Nitrous: 2, 2, 3, 4 shots of 2.0 to 3.0 s, +7 to 11.5% top speed, +1.15 to 2.1 m/s2 (half under 40 km/h). One tap, one shot; never refilled in a race. No part, no button. The car's own boost stat ("Nitrous") scales the thrust.
4. Rivals carry the same part as the player and spread their shots; suspects carry a Pro one; the tutorial lends one.
Tunables: data/physics.json → gearbox, turbo, nitrous; data/ai.json → nitrous.

## Acceptance
- GIVEN a car with no Nitrous part
  THEN there is no nitro button
- GIVEN all shots used
  THEN a tap does nothing but flash the ring

## Open questions
(none)
