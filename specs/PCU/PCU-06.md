---
id: PCU-06
title: Style Score & XP Multiplier
status: Built
depends_on: [PCU-05, GDM-14]
---
## Story
As a player, a well-built car earns more XP.

## Rules
1. Style is the points of the kit the car wears: Stock 0, Minimal 40, Sport 80, Widebody 125.
2. XP multiplier = 1 + Style / 250, capped at x1.50. It is shown in the Shop (Kits tab) and on the results screen, and applies to race XP only.
Tunables: data/style.json

## Acceptance
- GIVEN a stock car
  THEN multiplier = x1.00
- GIVEN Minimal, Sport or Widebody
  THEN multiplier = x1.16, x1.32 or x1.50

## Open questions
(none)
