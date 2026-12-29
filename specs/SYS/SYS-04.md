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
4. The course pays one reward, after the last driving lesson: a Parts Package and Drift Dollars. Skipping the racing steps or the lessons pays the package and no Drift Dollars.
5. First 10 minutes: after the tutorial a single highlighted button guides the player to (a) install the first upgrade, then (b) race to earn Drift Dollars and buy the first extra car. One highlight at a time; it stops once done.
6. (Plan, not built here) The scripted cold-open drift in a loaned S car, the Police Pursuit teaser and the Delivery Run quest unlock are later content steps.
Tunables: data/tutorial.json, data/lessons.json, data/shop_tour.json

7. Before the first guided race the game asks once how the player steers (arrows, wheel, tilt); the hints match the answer (data/tutorial.json text, text_wheel, text_tilt).

8. After the racing steps come three driving lessons on Prairie Junction, Main Street Loop: gutters (day), blind attack (night, one rival), chased by cops (day). Gutters and car health are on; damage and tyre wear are not saved. A lesson starts with a card and GOT IT.
9. A lesson has no time limit. A step ends only when the player does it; after three failed tries it gets easier (slower rival or patrol, a wider gap, a gentler gutter) but never passes by itself. At 0 health the takedown and arrest play when the police did it, then the lesson goes on from the same step with a whole car.
10. Each finished lesson is remembered (seen scenes of the profile, save format unchanged). A player who closes the game goes on with the first lesson not done. Players from before the lessons are offered them once and are never made to take them. A replay pays nothing.
11. After the last lesson comes a tour of the real Workshop and Garage: every Workshop tab, the parts package, a part fitted from the inventory and the setup sliders. Everything is dimmed but one item, and only that item can be touched. It spends no currency, has no SKIP, Android Back does nothing, and a closed game goes on at the same step. Players from before the lessons are not given it. A replay of the tutorial runs it again.

## Acceptance
- GIVEN a new player
  THEN the tutorial finishes in under 3 minutes of scripted steps
- GIVEN a finished or skipped tutorial
  THEN it does not start again after a restart
- GIVEN the tutorial reward
  THEN it is granted exactly once
- GIVEN a lesson step and a player who does nothing
  THEN the step does not pass
- GIVEN a player who presses only the lit item on every tour step
  THEN the tour ends on the menu with no currency spent

## Implementation notes
- Files: scripts/onboarding/lesson_rule.gd (pure), lesson_run.gd, lesson_card.gd; scripts/logic/ftue.gd; main.gd _start_course.
- Tour: scripts/onboarding/shop_tour.gd finds each item by node name; main.gd _start_tour. A renamed or removed button is passed over after 4 s with a warning, and test_shop_tour fails.
- Tests: tests/test_lessons.gd, tests/test_onboarding.gd, tests/test_shop_tour.gd. Pictures: tools/lesson_shots.tscn, tools/tour_shots.tscn.

## Open questions
- The lessons are not played through on a phone yet: how hard each step is can only be judged there.
