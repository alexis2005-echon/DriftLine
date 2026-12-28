---
id: GDM-37
title: Car Setup and Rims
status: Built
depends_on: [GDM-05, UI-21]
---
## Story
As a player, I set how my car handles and pick its wheels.

## Rules
1. Four free sliders, saved per car: grip balance, steering, drift angle (32 to 44 degrees, 38 as built), brake balance. Reset puts them back.
2. Setup is off in time trials and the daily challenge.
3. Rims (7 designs, 6 colours) change the look only. Each tyre type has its own tread look.
4. Setup and Rims are tabs of the Shop screen beside Parts, Tyres, Kits, Paint and Roulette.
Tunables: data/setup.json, data/wheels.json.

## Acceptance
- GIVEN a setup change
  THEN the next race drives with it, except in a time trial

## Open questions
(none)

Tests: tests/test_setup_and_wheels.gd.
