---
id: GDM-11
title: Currencies (Drift Dollars & Gold)
status: Built
depends_on: [GDM-07, GDM-08, GDM-09]
---
## Story
As a player, I earn Drift Dollars to buy things and save rare Gold for special things.

## Rules
1. Two wallets; balances never negative; every change is logged (source, amount).
2. Drift Dollars: primary, earned every race (payouts, drift bonus, bounties, level-ups, daily login). Gold: special and scarce (level milestones, daily streak, quests, achievements).
3. Gold earn rate target ≈ 60–90 / day of free play.
4. All prices in data/economy.json (and data/cars.json for cars).
5. A reward changes the wallet and the log together (one atomic grant).

## Acceptance
- GIVEN a purchase above balance
  THEN it is blocked with a "need X more" hint
- GIVEN a reward
  THEN the wallet and log update atomically

## Open questions
(none)

## Phase 4 implementation notes
- Gold sources built: level milestones and the daily streak. Quests, achievements and roulette are later phases, so the 60–90 / day target is not met yet (see the economy simulation report).
