---
id: GDM-17
title: Trophies and Driver Rank
status: Built
depends_on: [SYS-07, GDM-22, GDM-18]
---
## Story
As a player, I always have something close to finishing, and my rank shows what I can do, not what I bought.

## Rules
1. 53 trophies in 6 groups, 1,615 points (data/trophies.json). The plan's 7 WLAN and online trophies come with those modes.
2. A condition is data: a StatReader number, >= or <=, a target, and at most one more condition. No trophy has its own code.
3. A trophy is granted once, never taken back, and pays at once: Gold by its tier, Drift Dollars as a share of the purse of the highest open tier.
4. Checked after a result, a purchase, a fitted part or kit, a pink slip, and once when a save is loaded. Several at once are one toast.
5. Driver Rank 1 to 10 by points; rank 10 needs 1,400. Ranks pay Gold and tickets and open looks in Shop > Paint: white, blue and orange smoke, the gold stripe, the LINE BREAKER badge.
6. Late Braker and Photo Finish show ??? and a hint until earned.
7. Changed from the plan: Head to Toe (7 kit slots) is Full Wardrobe, all 3 kits of one car. Road Atlas and the medal trophies ask for 12 different routes; there are 28 now.

## Acceptance
- GIVEN a trophy already earned THEN earning it again pays nothing
- GIVEN an old save with 20 cars THEN Small Garage and Big Garage are granted on first load, in one toast

## Open questions
(none)
- Built: scripts/logic/trophies.gd, paint.gd (ranks). Tests: tests/test_trophies.gd.
