---
id: PCU-04
title: Upgrade Acquisition & Roulette
status: Built
depends_on: [PCU-01, PCU-02, GDM-11, GDM-14]
---
## Story
As a player, I get parts by buying, from packages, or from roulette, and I can trust the roulette.

## Rules
1. Shop: Budget at Lv 1, Sport at Lv 8, Pro at Lv 18.
2. Parts Packages (level-ups, quests, bounties) contain 3 random Budget/Sport/Pro parts, never Drift Wizard. Package and roulette parts are tokens you install on any owned car.
3. Drift Wizard: roulette only. No Drift Wizard parts are sold directly.
4. Roulette: 60 Gold or 1 Roulette ticket per spin; 10 spins = 540 Gold and guarantees at least 1 Pro part.
5. Published odds (shown on screen): Drift Dollars (small) 28%, Sport part 18%, Pro part 16%, Drift Dollars (large) 12%, Gold refund (20) 10%, Customization kit 10%, XP x2 booster (3 races) 4%, Drift Wizard part 2%.
6. Pity: a Drift Wizard part is guaranteed by spin 50 since the last one; the counter is visible and resets only when a Drift Wizard part drops. The natural Wizard chance is set so that pity included, the Wizard rate equals the published 2%.
7. Duplicates of a maxed slot (on the active car) convert to Gold.
8. Fairness: odds exactly as published; seeded RNG with an audit log (spin, roll, outcome, pity).
Tunables: data/roulette.json, data/parts.json

## Acceptance
- GIVEN 10,000 simulated packages
  THEN zero Drift Wizard parts appear
- GIVEN a Drift Wizard token
  THEN it can be installed once on any car
- GIVEN 100,000 simulated spins
  THEN each outcome is within ±0.5% of its published odds
- GIVEN 49 spins without a Wizard part
  THEN spin 50 yields one

## Open questions
(none)
