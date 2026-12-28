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
2. In the tow when all are true: centre distance behind the lead, along the lead's travel direction, is 4 to 12 m;
   sideways offset is at most 1.2 m; travel directions differ by at most 25 degrees; player speed at least 18 m/s; lead
   speed at least 12 m/s.
3. The tow charges in 1.5 s. A drift in the tow keeps the charge but adds none. While following, a full charge gives top
   speed +3% and thrust +1 m/s2, scaled by the charge.
4. Leaving the tow with a full charge fires one slingshot: top speed +5% and thrust +4 m/s2 for 1.2 s, eased in over
   0.2 s and out over 0.45 s. Then nothing charges for 4 s. Leaving early fades the charge and gives nothing.
5. With Turbo active the higher of the two top speeds is used, never their product. The thrusts add.
6. A wall hit, car bump, respawn or missed checkpoint empties the charge and ends a slingshot.
7. HUD: the "SLIPSTREAM" chip fills with the charge and reads "SLINGSHOT" while it lasts. The slingshot widens the view
   by 7 degrees with a cyan glow at the screen edges, both following the same ease. Reduced motion: chip only.

Tunables: data/physics.json -> slipstream, data/feedback.json -> juice

## Acceptance
- GIVEN a full charge and the player pulls out THEN exactly one slingshot fires, and none for the next 4 s
- GIVEN the player leaves early or takes a hit THEN there is no slingshot
- GIVEN Turbo and a slingshot THEN top speed is the Turbo top speed
- GIVEN no charge THEN the car behaves exactly as without this feature
- GIVEN braking THEN it adds no thrust and does not weaken the brakes
