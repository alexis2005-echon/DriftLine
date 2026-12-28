---
id: GDM-13
title: Car Unlocking
status: Built
depends_on: [GDM-11, GDM-12, GDM-14, CAR-02]
---
## Story
As a player, I unlock cars with Drift Dollars or Gold.

## Rules
1. Dealer shows both prices; the DD path requires the level gate.
2. Gold purchases skip the level gate (CAR-02). Switch: data/economy.json → gold_skips_level_gate.
3. Owned cars keep upgrades and kits forever; owned cars persist in the save (SYS-01). The player picks one active car; the starter (Tsubame) is free and pre-owned.
4. Tier King liveries unlock via side quests, not purchase.

## Acceptance
- GIVEN enough DD and level
  THEN Buy grants the car and deducts DD
- GIVEN enough Gold below the level gate
  THEN Buy (Gold) grants the car

## Open questions
(none)
- Built (Phase 7 part E): garage paint row (10 body colours, owned quest liveries as extra colours) saved per car (profile.paint); the badge text button was later replaced by the Decals tab (PCU-02). Data: data/paint.json.
- Built (Phase 7 part F): stripe layer. A flat centre stripe over hood, roof and boot lid, picked per car in the garage (6 choices), and each Tier King livery brings its own stripe.
