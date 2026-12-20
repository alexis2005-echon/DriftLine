---
id: GDM-14
title: Player Level & XP
status: Built
depends_on: [GDM-11, GDM-12]
---
## Story
As a player, I level up and unlock tiers and shop items.

## Rules
1. XP to next level = 300 × L^1.35; cap Lv 50. (data/economy.json → xp)
2. Race XP = tier base (F 120 → S 620) × placement multiplier + drift points ÷ 50, then × Style multiplier (PCU-06, fixed at 1.0 until Phase 6). Style multiplier applies to race XP only (not quest XP).
3. Level rewards: every level DD + 1 Parts Package; every 5 levels +50 Gold + 1 Roulette ticket. (Packages and tickets are counted in the save; the shop and roulette are Phase 5.)
4. Tier gates: D at 5, C 12, B 20, A 30, S 40.
Tunables: data/economy.json

## Acceptance
- GIVEN XP crosses the threshold
  THEN the level-up screen shows rewards
- GIVEN Lv 12
  THEN Tier C cars become purchasable

## Open questions
(none)
