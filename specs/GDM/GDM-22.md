---
id: GDM-22
title: Campaign
status: Built
depends_on: [SYS-07, GDM-12, GDM-23, GDM-24]
---
## Story
As a player with no signal, I follow a story from my first Tsubame to the last King, and every event moves me forward.

## Rules
1. Six chapters, one per tier, each 10 events and a King: 66 events in data/campaign.json, all offline.
2. Each event has 3 goals, one star each, won together or on different tries. The first goal clears the event.
3. Clearing event N opens N+1; so do three failed tries in a row. The King opens at 5 cleared events and 10 chapter stars.
4. Beating the King gives the next tier's licence, his Line Plate, 1 parts package, his quest's rewards and the pink slip (once, GDM-24), and opens the next chapter.
5. A tier is open by level or by licence, whichever comes first (`Campaign.tier_open`): shop, Choose event, King quests, tier ladder.
6. The player drives any of his cars that is of the tier, may enter the map and has the PR (GDM-23), or a free loaner with a Sport Turbo. Special events lend their vehicle.
7. A King drives the strongest car of his tier that may enter his route, 10% above a tier rival. After 3 losses in a row he drives 2% slower per loss, at most 6%. The player is not told; it is logged.
8. Pay: the normal race payout, plus 25% of the tier purse and 50% of the tier XP per new star, plus 1 purse and 2 x XP for the first win over a King. All 33 stars of a chapter: 30 Gold and a paint colour. Zones, time, cargo, gymkhana and taxi pay like a race: first goal = win.
9. Rivals follow the PR cap (GDM-07) and the map's car rules. Weather is clear; night only where the event says so.
10. Time events use the board's stock reference (GDM-18), the lap of the tier's weakest car without parts.
11. Drift and zone goals lie between a clean racing lap and drifting all of it, both measured with the scripted player on 2026-12-25.
12. Events 8 to 10 of each chapter (marked extra) were added on 2026-12-30, mostly on Prairie Junction, Patchwork Ridge and Ironhook Port. They stand before the King, who still opens at 5 cleared events and 10 stars. Once a chapter's King is beaten they no longer pull CONTINUE STORY back: they are offered after everything else.
Tunables: data/campaign.json

## Acceptance
- GIVEN a new game with no internet THEN chapter 1 can be started and finished
- GIVEN a player at level 3 who beats Dex THEN Tier D cars can be bought and Tier D events entered
- GIVEN star 3 earned on a second try THEN only star 3 pays

## Open questions
- What a chapter pays depends on drift points: with a driver who only races it is 49, 66, 38, 38 and 34% of the next tier's cheapest car. Judge after the phone test.
- The goal numbers of events 8 to 10 come from tools/story_goals.tscn: a race drift goal is about 0.55 of what the racing driver scores. Not yet driven by hand.
- Built: scripts/logic/campaign.gd, race_director.gd (ctx), main.gd. Tests: tests/test_campaign.gd. Dev: campaign=1-3 bot=1.
