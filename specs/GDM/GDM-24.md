---
id: GDM-24
title: Pink Slips
status: Built
depends_on: [GDM-10, GDM-23, PCU-02]
---
## Story
As a player, I beat a King and drive home in a car I won.

## Rules
1. The first win over a Tier King, and nothing else, gives a pink slip pick. A King beaten before this existed gives it on the next win.
2. Three slips lie face down. Each hides a different car the player does not own, of the tier after the King's (Tier S for the last one), with one Sport part fitted, a different slot on each.
   The slips of the Tier F King hold no Powerhouse: those cars may not enter dirt events, and most of story chapter 2 is on dirt (data/quests.json -> reward.slip_categories).
3. The slip the player turns over is theirs at once. The other two are shown and gone. There is no second pick.
4. The three are drawn once and saved with the win. Closing the game brings the same slips back before the hub.
5. A car won this way may use Sport parts at any level (the shop asks for level 8 otherwise).
6. With fewer than three cars left the King's own tier fills up; with none left the King pays `pink_slip_gold` (50).
7. King rewards are half of what they were (F 10, D 15, C 20, B 30, A 40, S 60 Gold) to balance the car. The story mode purse for a King drops from 3 to 1 times the tier purse for the same reason (GDM-22, not built).
Tunables: data/quests.json

## Acceptance
- GIVEN three slips and a restart of the game
  THEN the same three cars wait
- GIVEN one slip turned over
  THEN a tap on another does nothing

## Open questions
(none)
- Built: scripts/logic/pink_slips.gd, scripts/ui/pink_slip_screen.gd, GameState.take_pink_slip(). Tests: tests/test_pr_and_pink_slips.gd.
