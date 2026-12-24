---
id: GDM-03
title: Touch Buttons
status: Built
depends_on: [GDM-06]
---
## Story
As a player, I drive with two thumbs: arrows on one side, handbrake and nitro on the other.

## Rules
1. Positions and sizes are fractions of the safe area:
   - Steering pad, bottom left, 47% wide and 13.5% high, split into a left and a right arrow.
   - Handbrake, bottom right, round, 27% of the width, drift orange, labelled HANDBRAKE.
   - Nitro, above the handbrake, round, 19.5% of the width (GDM-06). Hidden without a Turbo part.
   - Headlights, above the arrows, round, 14.8% of the width, only while the lamps are lit (GDM-15).
2. All buttons work at the same time. A finger belongs to the button it first touched until it lifts. On the pad it may
   slide between the arrows; it never moves to another button. With two thumbs on the pad the last one steers.
3. Pause, resume and losing the window focus release everything. A finger held through it must touch again.
4. An arrow is full left or full right. The wheel follows at `steer_rise_per_s` x strength and returns at
   `steer_return_per_s` (GDM-05).
5. Setting `steer_strength` 0.5 to 1.3 (default 0.85) scales the turn rate and the wheel speed of the player's car only.
   It is a new key: an old save starts at the default.
6. Setting `controls_swapped` mirrors the buttons for left-handed players. `left_handed` still moves the pause button and
   the map only.
7. Keyboard for testing: A/D or the arrow keys, Space = handbrake, Shift = nitro, L = headlights.
Tunables: data/feedback.json -> controls.*; data/physics.json -> drift.steer_*; data/settings.json

## Acceptance
- GIVEN steering, handbrake and nitro pressed together
  THEN all three register
- GIVEN a thumb sliding from the left to the right arrow
  THEN the car steers right without the thumb lifting
- GIVEN a pause while buttons are held
  THEN nothing is pressed afterwards
- GIVEN a save from before the buttons
  THEN steer_strength is 0.85 and the buttons are not swapped

## Open questions
(none)
- Built: `scripts/logic/control_layout.gd` (one layout for the picture and the touch areas), `scripts/race_input.gd`
  (fingers and keys), `scripts/ui/touch_controls.gd` (drawing). Tests: tests/test_race_controls.gd, test_race_hud.gd.
- Removed: swipe steering, the floating and fixed ring, the touch guide, two-finger boost, and the settings
  `steer_control`, `steer_sensitivity` and `touch_guide`.
