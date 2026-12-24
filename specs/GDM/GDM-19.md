---
id: GDM-19
title: Slipstream
status: Built
depends_on: [GDM-02, GDM-04, SYS-03]
---
## Story
As a player, I tuck in behind a rival to gain speed, then pull out and pass.

## Rules
1. Player only. Lead cars are rivals in Circuit, Sprint and Tier King Duel, and suspects in Pursuit. Civilian traffic,
   Test Drive, tutorial and scripted quests give none.
2. In the tow when all are true: centre distance behind the lead, along the lead's travel direction, is 5 to 20 m;
   sideways offset is at most 1.8 m; travel directions differ by at most 25 degrees; player speed at least 15 m/s; lead
   speed at least 12 m/s. Travel direction, not nose direction, so drifting behind a car still counts.
3. Strength s runs 0 to 1: fills in 0.6 s in the tow, holds 0.5 s after leaving, then fades in 0.8 s.
4. At s = 1: top speed x1.08 and +3 m/s2 thrust, scaled by s. The thrust is multiplied by throttle, and the higher top
   speed applies only with throttle on, so braking rivals behave exactly as without a tow.
5. With Turbo active the higher of the two top-speed multipliers is used, never their product. The thrusts add.
   Slipstream needs no Turbo part and does not fill the boost meter.
6. A wall hit, car bump, respawn or missed-checkpoint reset sets s to 0.
7. HUD: a cyan "SLIPSTREAM" chip with a fill bar just above the speed gauge (above the steering ring when steering is
   fixed), display only, hidden at 0. Above s = 0.8 the speed lines show at half opacity; Turbo keeps full opacity.
   Reduced motion: chip only.

Tunables: data/physics.json → slipstream

## Acceptance
- GIVEN a car 5-20 m ahead in line, both fast enough THEN the player is in the tow; outside any limit THEN not
- GIVEN the tow THEN s fills in 0.6 s, holds 0.5 s and fades in 0.8 s
- GIVEN a hit THEN s is 0
- GIVEN Turbo and a full tow THEN top speed is the Turbo top speed
- GIVEN s = 0 THEN the car behaves exactly as without this feature
- GIVEN braking THEN a tow adds no thrust and does not weaken the brakes
