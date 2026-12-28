---
id: GDM-23
title: PR Requirements and Loaners
status: Built
depends_on: [GDM-07, GDM-10, GDM-12, PCU-01]
---
## Story
As a player, I never meet cars far stronger than mine, and I always see what PR an event asks for.

## Rules
1. An event of a tier asks for the PR of the weakest stock car of that tier (F 115, D 215, C 315, B 415, A 515, S 615). Every car may race in its own tier. Choose event shows the PR needed and the player's; START is off below it.
2. A Tier King asks for a car of his tier with his own PR minus `king_pr_gap` (25). A mid-tier car reaches that with a full Sport set.
   Needs with the stock cars: F 146, D 257, C 354, B 443, A 539, S 643. The King drives the strongest car of the tier; of equals, the most expensive.
3. A player whose car does not qualify may borrow a loaner for a King: the weakest car of the tier that is strong enough, stock with a Sport Turbo, free, and never the King's own car. Loaner wins pay in full.
4. Race rivals are at most `rival_pr_cap` (30) PR above the player (GDM-07). A King is not bound by it; rule 2 is his limit.
5. Story events (GDM-22) carry their own PR number in data/campaign.json and use the same loaner rule, limited to cars that may enter the route (docs/DRIFTLINE_Story_Plan_Update.md).
Tunables: data/quests.json -> king_pr_gap; data/modes.json -> rival_pr_cap; data/parts.json -> pr_per_point

## Acceptance
- GIVEN the stock starter and the Tier F King
  THEN he asks for PR 146, the race is refused and a loaner is offered
- GIVEN any car in its own tier
  THEN no race rival is more than 30 PR above it

## Open questions
(none)

## Notes
- PR follows measured pace since 2026-12-25 (GDM-12 rule 5).
- Built: scripts/logic/pr_rules.gd, scripts/ui/pr_prompt.gd. Tests: tests/test_pr_and_pink_slips.gd.
