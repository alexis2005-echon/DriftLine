---
id: SYS-04
title: Onboarding (FTUE)
status: Built
depends_on: [GDM-03, GDM-05, GDM-06, SYS-01]
---
## Story
As a new player, a short guided race teaches me to steer, drift and fire the nitro, then points me to my first upgrade and first car.

## Rules
1. A scripted tutorial race on the starter car (Tsubame, Tier F Import) teaches, one hint at a time: steer with the arrows; hold the handbrake to drift; keep it going for combo; use the handbrake for a tight corner; tap nitro. Hints are short contextual text, never walls of text.
2. Target: a new player finishes the tutorial in under 3 minutes (the plan says about 90 seconds of scripted race). The steps and their time budgets are in data/tutorial.json.
3. The tutorial is skippable at any time and never repeats once finished or skipped (flag stored in the save).
4. Finishing it pays one reward: a Parts Package and Drift Dollars. (Skipping pays nothing.)
5. First 10 minutes: after the tutorial a single highlighted button guides the player to (a) install the first upgrade, then (b) race to earn Drift Dollars and buy the first extra car. One highlight at a time; it stops once done.
6. (Plan, not built here) The scripted cold-open drift in a loaned S car, the Police Pursuit teaser and the Delivery Run quest unlock are later content steps.
Tunables: data/tutorial.json

7. Before the first guided race the game asks once how the player steers (arrows, wheel, tilt); the hints match the answer (data/tutorial.json text, text_wheel, text_tilt).

## Acceptance
- GIVEN a new player
  THEN the tutorial finishes in under 3 minutes of scripted steps
- GIVEN a finished or skipped tutorial
  THEN it does not start again after a restart
- GIVEN the tutorial reward
  THEN it is granted exactly once

## Open questions
(none)
