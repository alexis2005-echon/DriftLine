---
id: GDM-12
title: Vehicle Tiers
status: Built
depends_on: [CAR-01, CAR-02]
---
## Story
As a player, tiers tell me which events a car can enter.

## Rules
1. Tiers F, D, C, B, A, S; events specify one tier. Cars per tier: F 6, D 8, C 15, B 14, A 9, S 17 (69).
2. PR bands per tier: F 100–199, D 200–299, C 300–399, B 400–499, A 500–599, S 600–699. Upgrades can push PR to the next band's floor +45 max.
3. Tier colours fixed in UI: grey, green, blue, purple, orange, gold.
4. A tier opens by level, or by the licence of the King before it (GDM-22). Level gates: D at 5, C 12, B 20, A 30, S 40 (data/cars.json → tiers.unlock_level).
5. PR says how fast a car really is: inside a tier it follows the average pace of the car over 6 routes, driven by the same driver (tests/sim/car_pace.gd). The slowest car of a tier has the band floor +15, each m/s more is 19 PR, and cars with equal stats have equal PR. After a change of car stats, stat mapping or driving physics: run car_pace.gd, then tools/rate_cars.py.
6. (Phase 7) The event tier is picked in Event Select among the tiers the player's level unlocks (default: the active car's tier). Rivals and payouts use the event tier.

## Acceptance
- GIVEN a Tier C event
  THEN only Tier C cars are selectable
- GIVEN two stock cars of one tier, 8 or more PR apart
  THEN the one with more PR laps faster with the same driver (tests/test_car_rating.gd, Tiers F and D)
- GIVEN a fully upgraded car
  THEN PR ≤ next tier floor +45

## Open questions
(none)

## Phase 3 implementation notes
- Phase 5: the PR cap is checked in tests/test_parts.gd (all 69 cars fully upgraded stay within next tier floor +45). The first criterion is met by construction (event tier = active car tier).
