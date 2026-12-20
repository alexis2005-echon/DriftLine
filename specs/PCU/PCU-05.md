---
id: PCU-05
title: Body Customization Slots
status: Built
depends_on: [PCU-02, CAR-03]
---
## Story
As a player, I change bumpers, skirts, wide body, spoiler, hood/roof and neon.

## Rules
1. Seven slots: front bumper, rear bumper, side skirts, wide body kit, spoiler, hood / roof, neon underglow; each kit is cosmetic only (no performance stats).
2. Four kit families: Street (clean street style, subtle lips and ducktail), Track (aero splitters, canards, GT wing), Rally (mud flaps, roof scoop, light pods), Showboat (huge wide body, chrome, neon everything). Every slot has one kit per family (28 kits, data/kits.json), each with a rarity: Common, Rare or Epic.
3. Wide body widens the visual shape only; the physics hitbox is unchanged (fairness).
4. Kits fit all 5 base body meshes (Hatch, Sedan, Coupe, SUV, Supercar) through attachment points derived from the body base data (data/car_models.json).
5. Kits are unlocked by roulette kit tokens, packages/quests later, or bought in the Customize tab (DD or Gold, price = % of the car tier's base price by rarity, data/style.json). The equipped kit set is saved per car.
Tunables: data/kits.json, data/style.json

## Acceptance
- GIVEN a kit installed
  THEN it renders correctly on every car of that body base
- GIVEN any kit
  THEN car stats are unchanged

## Open questions
(none)
