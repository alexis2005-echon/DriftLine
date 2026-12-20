---
id: PCU-02
title: Performance Shop
status: Built
depends_on: [PCU-01, PCU-03, GDM-11]
---
## Story
As a player, one shop handles upgrades, roulette and customization.

## Rules
1. Three tabs: Upgrades, Roulette, Customize. Opens on the currently selected car. (Customize arrives in Phase 6.)
2. The Upgrades tab shows the next tier price per part and what is gated by level.
3. Prices and stock come from data; no limited-time pressure timers on core upgrades.
4. Buying a part pays DD or Gold and installs it on the selected car; parts from packages and roulette are tokens in the inventory and are installed from there. Uninstalled parts return to the inventory.

## Acceptance
- GIVEN Lv 7
  THEN the Sport tier is visible but locked with "Lv 8"
- GIVEN a purchase
  THEN the stat preview updates before confirming

## Open questions
(none)
