---
id: ENV-07
title: VFX: Sparks, Bump, Boost, Combo
status: Built
depends_on: [ENV-01, SYS-05, GDM-05, GDM-06]
---
## Story
As a player, every slide, hit and boost has a visible and felt payoff.

## Rules
1. Drift: tyre smoke puffs, skid marks, squeal and a small haptic tick. The S-tier Wizard turbo keeps its cyan to violet smoke.
2. Boost (Turbo cars only): exhaust flame, speed lines, a 0.1 s zoom-out and a cyan glow. All of it requires an active boost, which requires a Turbo.
3. Wall hit: orange sparks, a 0.3 s shake, a 40 ms hit-stop and the "SLOWED" tag. A graze uses a smaller shake than a head-on hit.
4. Car bump: white sparks, a 0.25 s shake, a "BUMP" tick, a paint flash on both cars and a flash of the rival name tag. AI against AI contact also sparks.
5. Dirt: dust and gravel emitters stay, capped by quality.
6. Big combo (x4 or more): 0.3 s slow-motion, a camera punch and a crowd cheer on the Circuit.
7. Camera: a slight roll into corners (max 3 degrees), the 0.1 s boost zoom-out and the 40 ms hit-stop.
8. Cars get a rim light on the sun side, a glossy paint highlight, darker tyres, glowing headlights and tail lights at night, and tail lights that stay bright while the auto-brake is on. Contact never dents cars.
9. Reduced motion switches off shake, hit-stop, zoom, slow-motion, flash, roll, speed lines and the sense-of-speed effects of rule 10. Sparks and tags stay.
10. Sense of speed, by real speed (data/feedback.json speed_sense): the view widens by up to 14 degrees, the chase camera drops and pulls back a little, a light tremble starts above 160 km/h, faint speed lines show at the screen edges above 180 km/h (also without a boost), and wind grows from 60 km/h (the wind stays with reduced motion).
10. All effects are pooled and capped by the quality preset. Low turns skid marks and sparks off.
Tunables: data/feedback.json, data/physics.json (camera block), data/settings.json

## Acceptance
- GIVEN a car without a Turbo
  THEN no boost flame or speed lines appear
- GIVEN a wall graze and a head-on hit
  THEN the graze shake is smaller
- GIVEN a car bump
  THEN white sparks and a BUMP tick show for both cars
- GIVEN Reduced motion
  THEN shake, hit-stop, zoom, slow-motion, flash, roll and speed lines are off and sparks and tags still show
- GIVEN quality Low
  THEN skid marks and sparks are off

## Open questions
(none)

## Implementation notes
- Phase C. Extends the VFX rules of SYS-05. Files: scripts/logic/juice.gd, scripts/car_controller.gd, scripts/camera_rig.gd, scripts/race/race_director.gd.
- Built: orange sparks on a wall hit and white sparks on a bump, on every car (rivals use a pool of 8, so AI against AI shows); SLOWED and BUMP popups and tag; a graze shakes less than a hit (walls.json graze_amp 0.2 against 0.5); 40 ms hit-stop; paint flash on both cars and a rival name tag (Label3D) that flashes; 0.1 s boost zoom-out; 0.3 s slow-motion and camera punch at combo x4 with a crowd cheer sound on the Closed Circuit; camera roll up to 3 degrees; glossy paint, rim light and darker tyres; at night, headlight lamps and additive cones and brake lights that pass the glow threshold. Reduced motion turns off shake, hit-stop, zoom, slow-motion, flash, roll and speed lines; sparks and tags stay.
- Paint-scrape: a short dark streak is added to the skid ring where two cars touch (SkidMarks.scrape).
- Checked with real renders: the cars read well with the gloss and rim light (rim is switched on in the race only), the name tags are small and readable, the night beams are soft. The camera roll direction is still unchecked (a still frame cannot show it).
- Found by rendering: a metallic or rim material made the car vanish in the garage preview, so the shared car material is glossy (roughness 0.4) but not metallic.
