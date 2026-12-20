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
2. PR bands per tier: F 100–199, D 200–299, C 300–399, B 400–499, A 500–599, S 600–699. Upgrades can push PR to the next band's floor +20 max.
3. Tier colours fixed in UI: grey, green, blue, purple, orange, gold.
4. Level gates: D at 5, C 12, B 20, A 30, S 40 (data/cars.json → tiers.unlock_level).
5. (Phase 7) The event tier is picked in Event Select among the tiers the player's level unlocks (default: the active car's tier). Rivals and payouts use the event tier.

## Acceptance
- GIVEN a Tier C event
  THEN only Tier C cars are selectable
- GIVEN a fully upgraded car
  THEN PR ≤ next tier floor +20

## Open questions
(none)

## Phase 3 implementation notes
- Phase 5: the PR cap is checked in tests/test_parts.gd (all 69 cars fully upgraded stay within next tier floor +20). The first criterion is met by construction (event tier = active car tier).
