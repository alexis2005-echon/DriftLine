---
id: PCU-01
title: Upgrade Tiers
status: Built
depends_on: [CAR-01, GDM-12, PCU-03]
---
## Story
As a player, upgrades go from Budget Meal to Drift Wizard.

## Rules
1. Four tiers per part: Budget Meal +4, Sport +8, Pro +12, Drift Wizard +20 stat points (flat, added to the car's base stat, capped at 100).
2. Each part slot holds one tier; installing a higher tier replaces the lower one (the replaced part goes back to the inventory).
3. Drift Wizard parts also add a small visual flair (glowing tire smoke, blue flame on boost). (Visual flair is cosmetic and built later.)
4. Source: Budget Meal - Shop (Lv 1+); Sport - Shop (Lv 8+) or Parts Packages; Pro - Shop (Lv 18+) or Parts Packages; Drift Wizard - Roulette only.
5. Price per part (DD) = % of the car tier's base price: Budget 10%, Sport 25%, Pro 50%, by car tier F 250 / 625 / 1,250 ... S 55,000 / 137,500 / 275,000 (table in data/parts.json). Gold price = DD ÷ 200 rounded to 5 (same rule as cars).
6. Upgrades add PR: performance_rating + 0.6 × (sum of bonus points): a full Sport set adds 24, Pro 39, Drift Wizard 60. A fully upgraded car stays within the next tier floor +45 (GDM-12), so the best ones may enter events of the next tier (GDM-23).
Tunables: data/parts.json

## Acceptance
- GIVEN Pro Engine installed
  THEN Acceleration = base + 12

## Open questions
(none)
