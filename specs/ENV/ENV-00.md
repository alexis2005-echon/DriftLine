---
id: ENV-00
title: Corner Tuning Pass
status: Draft
depends_on: [GDM-05, GDM-04, MAP-03, MAP-04]
---
## Story
As a player, the sharp corners make me drift, because plain steering can no longer hold the speed the auto-brake allows.

## Rules
1. Roads now have corners down to a 13 m radius (was 20 m). Sharper roads alone do not force a drift, because the auto-brake slows the car to a speed it can hold with plain steering.
2. To make the drift needed, raise drift_allowance and lower grip_high a little, both in data/physics.json. These are tuning numbers, not code.
3. Before any change, tag the old values in git (for example tune-before-env00) so they can be restored.
4. A tester pass of 5 players decides the final values. Each tests Dirt Rally (mu 0.75) and one tarmac map.
5. Lap and sprint lengths stay inside their MAP-02 time windows after the change.
6. The AI soak shows zero stuck, DNF or NaN on every route after the change.
Tunables: data/physics.json (drift_allowance, grip_high)

## Acceptance
- GIVEN the new values
  THEN a car that only steers (no drift input) loses time or speed on a corner under 25 m radius
- GIVEN the AI soak with cars=all
  THEN there is zero stuck, DNF or NaN and lap times stay inside the tier windows
- GIVEN 5 testers
  THEN at least 4 say the sharp corners ask for a drift

## Open questions
- Final numbers for drift_allowance and grip_high are set by the tester pass.

## Implementation notes
- Runs alongside Phase A. Needs the car-collision and wall changes of 21 Dec 2026 already in code.
- Built: tests/soak/corner_probe.gd. It drives a steer-only player (the AI steering line, speed from the player auto-brake) on every route and reports how much of the time in corners under 25 m is spent drifting, plus lap time, stuck and wall hits. Run: godot --headless --path . --script res://tests/soak/corner_probe.gd -- allow=0.5 grip=7.0 laps=1
- Measured on all 12 routes (Tsubame, 1 lap each), steer-only, no drift input:
  - drift_allowance 0.15, grip_high 8.0 (current): 11% of sharp-corner time drifting, total 567 s, 0 stuck, 0 wall hits.
  - 0.50 / 7.0: 16%, 526 s, 0 stuck, 0 wall hits.
  - 0.80 / 6.5: 33%, 514 s, 0 stuck, 0 wall hits.
  So the plan's open point is confirmed: with the current numbers the car mostly holds the corner without drifting. Raising the allowance makes it enter faster and slide on its own.
- Not done, and left on purpose: data/physics.json is unchanged (the old values are the committed ones in git history). Which numbers make a drift feel needed is a feel question for the 5-tester pass; 0.5 to 0.8 with grip 6.5 to 7.0 is the range to try first. Try them live with the on-screen tuning panel (Grip normal) or by editing data/physics.json autobrake.drift_allowance and drift.grip_high.
