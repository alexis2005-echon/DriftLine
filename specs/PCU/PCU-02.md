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
5. Upgrade on a slot opens the player's spare parts for it when at least one is better than the fitted part. The window also leads to the shop's tiers and to taking the fitted part off.
6. With no better spare part, Upgrade opens the shop's tiers side by side (Budget Meal, Sport, Pro), each with what it changes, its DD and Gold price or the level it needs. Any unlocked tier can be bought, not only the next one. Every purchase still asks first.
7. Inventory shows every spare part and tyre set, equal parts together with a count, and fits them on the car on stage. Parts that would not improve the car cannot be fitted.

## Acceptance
- GIVEN Lv 7
  THEN the Sport tier is visible but locked with "Lv 8"
- GIVEN a purchase
  THEN the stat preview updates before confirming

## Open questions
(none)

## Paint and customizing
- Kits and paint has tabs for kits, paint (body colour, stripe, tyre smoke), decals and rims.
- Every car screen shows the maker's badge (a flat menu picture), the maker in small text and the car's name in large text. The car shop has a row of six maker badges as a filter.
- The maker's 3D badges (grille and trunk) are off: "show": false in data/badge_fixes.json, no player setting. 33 cars carry their name in chrome on the trunk, placed beside where the badge would be. Data: data/makers.json, data/badge_fixes.json.
- Decals: 36 invented brands and 6 crew tags (data/decals.json). 12 brands and the crew tags are free (Line Breaker needs Driver Rank 8), 24 brands cost 500 to 1,500 DD once for every car. Looks only: no effect on speed, grip or PR.
- Decals tab: six zones (door 3 per side, quarter 2 per side, hood 3, windshield 1, rear window 2, rear bumper 2), size, place, turn, colour and side. A locked decal can be tried on; leaving removes it.
- Six saved sets are shared by all cars: save, rename, use, or copy to another of the player's cars. Overwriting asks first. A zone the other car lacks is skipped and counted.
- The player's decals show in the garage, race, replay, own ghost, photo mode, cutscenes and results. Kings, story rivals and other racers wear fixed sets (data/rival_decals.json); police and traffic wear none.
