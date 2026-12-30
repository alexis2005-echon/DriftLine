---
id: SYS-11
title: Unlocks for Looks and Parts
status: Built
depends_on: [SYS-01, SYS-07, SYS-09]
---
## Story
As a player, looks and parts open as I gain levels and finish the story.

## Rules
1. A rule is a player level and a story step (an event, or a tier's King). Both must be met. data/unlocks.json holds them; scripts/logic/unlocks.gd judges them.
2. Parts and tyres: Budget Lv 1; Sport Lv 8 and event 1-5; Pro Lv 18 and the Tier D King. Wizard parts come from the roulette only.
3. Kits, from the car tier's unlock level (TL): Minimal TL; Sport TL+2 and the 5th event of the tier's chapter; Widebody TL+4 and the tier's King.
4. Rims, rim colours, stripes and paid decals follow data/unlocks.json. Factory rims, base paint, the stock kit and free decals are always open.
5. Cars keep their own rules. Gold may skip the level for cars only.
6. Save version 16: what a player already owns, wears or has stored stays open. Nothing is removed.
7. A part, kit or token won early goes to the inventory and shows what is needed to fit it.
8. No story event or King may need, for its PR bar, an item that it or a later event opens.
9. A locked item stays visible with a lock and the text of what is missing, and can be seen on the car. The rewards step says what a race opened, one line per type.
10. The unlock-all build opens everything.

## Acceptance
- GIVEN chapters 1 to 6 in order THEN every PR bar can be met with what is open
- GIVEN an old save THEN nothing it had is locked

## Open questions
(none)
- Built: tests/test_unlocks.gd.
