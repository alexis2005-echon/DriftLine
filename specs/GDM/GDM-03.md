---
id: GDM-03
title: Touch Buttons
status: Built
depends_on: [GDM-06]
---
## Story
As a player, I drive with two thumbs: I turn with one and drift with the other, whichever way the road goes.

## Rules
1. Sizes are fractions of the screen height (data/feedback.json -> controls):
   - An arrow in each bottom corner.
   - A round Slide button (the handbrake) beside each arrow, the brake above the right side, nitro over the speed, headlights above the left Slide button (only while the lamps are lit, GDM-15). Nitro is hidden without a Nitrous part (GDM-06).
   - Pursuit tools in a row above the left arrow.
   - Two "Slow" buttons (slow motion, single-player story races only), one over each arrow with `slow_up` of space: both turn the same meter on and off, and taps within `slow_together_s` count as one. With the wheel, over it and at the mirrored place; with tilt, over the outermost button of each side. Whatever is in the way (the pursuit tools) moves them up, or inward with no room above. They are placed after a custom layout and are not HUD-editor items.
   - The speed plate stands at the bottom centre and keeps its size in pixels; on a narrow screen the nitro moves up to clear it.
   - With the wheel, a Slide button stands beside it and one in the right corner. With tilt, a Slide button stands in each corner and the brake moves to the left.
   - Players read "Slide"; the code keeps the name handbrake.
2. All buttons work at the same time. A finger belongs to the button it first touched until it lifts. With both arrows held
   the last one steers. The drift holds while either handbrake is down.
3. Pause, resume and losing the window focus release everything. A finger held through it must touch again.
4. An arrow is full left or full right. The wheel follows at `steer_rise_per_s` x strength and returns at
   `steer_return_per_s` (GDM-05).
5. Setting `steer_strength` 0.5 to 1.3 (default 0.85) scales the turn rate and the wheel speed of the player's car only.
   It is a new key: an old save starts at the default.
6. `left_handed` mirrors the whole layout; the left arrow stays on the left.
7. Gas is automatic. The brake takes 15 m/s2 (data/physics.json -> brake); held at a standstill it reverses at up to
   18 km/h, and it blocks the boost.
8. Keyboard for testing: A/D or the arrow keys, Space = handbrake, S or Down = brake, Shift = nitro, L = headlights.
Tunables: data/feedback.json -> controls.*; data/physics.json -> drift.steer_*; data/settings.json

9. Three control types (setting `control_type`), all ending in one steer value from -1 to 1 in 127 steps (ghosts store it). The car's steering speed is the same for all.
   - Tap: the two arrows.
   - Wheel: the left thumb turns it by angle around its centre, full at 70 degrees (`wheel_angle` 45 to 150), dead zone 1.5 degrees, springs back in 0.15 s. `wheel_follow`: it appears where the thumb lands, with the thumb on its top.
   - Tilt (only with a motion sensor): the phone's roll, lightly smoothed, full at 16 degrees (`tilt_angle` 10 to 35), dead zone 1 degree (`tilt_dead` 0 to 6), `tilt_reverse`. The centre is taken at the countdown and by "Set centre" in the pause menu. The brake moves to the left thumb.
   - Wheel and tilt share a response curve (about 60 % of the travel gives 75 % of the steering) and follow at 10 per s both ways (`analog_steer_rate`); the arrows keep the car's own rate. A saved value still on an old default (110, 22, 2) moves to the new one once.
   - The keyboard works in every type.
10. HUD editor (Settings > Driving > Edit layout): move each arrow or the wheel, each Slide button, brake, nitro, headlights, police tools, speedometer and map; size 70 to 140 %, visibility 30 to 100 %, Reset, Mirror, Save, Test drive. Overlaps and places outside the safe area show a red frame and disable Save. One layout per control type, kept in the settings (`layouts`, so in the save). Places are offsets from the nearest corner or top/bottom edge middle in layout units; a layout that does not fit a screen is not used there. Layouts saved before the Expressway places (`layouts_v` below 2) are dropped once, with a short notice.

## Acceptance
- GIVEN steering, handbrake and nitro pressed together
  THEN all three register
- GIVEN the brake held at a standstill
  THEN the car backs up, at most 18 km/h
- GIVEN a pause while buttons are held
  THEN nothing is pressed afterwards
- GIVEN a save from before the buttons
  THEN steer_strength is 0.85

## Open questions
(none)
- Built: `scripts/logic/control_layout.gd` (one layout for the picture and the touch areas), `scripts/race_input.gd`
  (fingers and keys), `scripts/ui/touch_controls.gd` (drawing). Tests: tests/test_race_controls.gd, test_race_hud.gd.
- Removed: swipe steering, the floating and fixed ring, the touch guide, two-finger boost, and the settings
  `steer_control`, `steer_sensitivity`, `touch_guide` and `controls_swapped`.
