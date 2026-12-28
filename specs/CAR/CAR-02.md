---
id: CAR-02
title: Pricing Rules
status: Built
depends_on: [CAR-01, GDM-12]
---
## Story
As a player, Imports are cheap, Powerhouse a bit more, Touring premium.

## Rules
1. DD = tierBase × categoryMult × (1 + 0.06 × rankInCategory). tierBase: F 2,500, D 12k, C 35k, B 90k, A 220k, S 550k. categoryMult: Import ×1.00, Powerhouse ×1.15, Touring ×1.60, Electric ×1.45 (proposed).
2. Gold = DD ÷ 200 (rounded to 5).
3. Every car has both a DD and a Gold price; paying Gold also skips the tier's level gate.
4. Tsubame is free and pre-owned.
5. First-prize money was raised 10% to pay for repairs and tyres (data/economy.json); tests/sim/economy_sim.gd keeps 12 to 20 races per new car.
Tunables: data/cars.json (tiers, category_price_multiplier, per-car prices).

## Acceptance
- GIVEN any tier
  THEN the cheapest Import ≤ the cheapest Powerhouse < the cheapest Touring
- GIVEN a Gold purchase below the level gate
  THEN the car is granted and usable

## Open questions
(none)
