---
id: GDM-30
title: Touge Duel
status: Built
depends_on: [GDM-08, GDM-15, GDM-27]
---
## Story
As a player, I duel one rival down a mountain road: first I chase, then I lead.

## Rules
1. Choose event > Mountain Pass > Touge duel, on Summit Run. One rival of the tier, close to the player's PR. No catch-up. Always clear weather.
2. Run 1: the rival starts 13 m ahead. Run 2: the player does. The gap when the first car reaches the end is the result of the run: + when the player is ahead.
3. The better total wins. Under 3 m apart there is one more run, led by whoever has the better total; it is won by whoever gained on the 13 m start.
4. 80 m ahead wins the duel at once.
5. Leaving the road costs 20 m on top of the stop.
6. Headlights off works as in a race (GDM-15).
7. HUD: gap, a bar towards 80 m, who leads, distance left. Between runs a card shows the last run and who leads next.
8. Pays the tier's purse for a win, 30% for a loss, plus the drift pay. The first win pays the first-win bonus once.

9. Story: Ines (5-K, Leaf Fall) and Dex's rematch (7-1, Upper Stacks) are touge duels. The King drives a car no quicker than the loaner, at tier pace plus story_bonus. The other Kings stay races.

Tunables: data/modes.json -> touge; tests/test_king_touge.gd.

## Implementation notes
- Files: scripts/logic/touge.gd, scripts/race/touge_rules.gd, scripts/ui/touge_card.gd, race_director.gd, race_hud.gd (update_touge), results_screen.gd (rows), economy.gd (purse_share), tests/test_touge_highway.gd.
- Counts as a duel in the stats. The replay holds all runs.
- Not done: phone check, balance against real players.
