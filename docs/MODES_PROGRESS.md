# Modes and progression: progress

Plan: docs/DRIFTLINE_Modes_and_Progression_Plan.pdf (v1.2), story changed by docs/DRIFTLINE_Story_Plan_Update.md (1.3). Branch: modes-progression. P15 and P16 are not in scope.

## Packages
- [x] 11.1 Save v7 and Stats (SYS-07)
- [x] 11.2 RaceResult, objectives, stars (SYS-07, GDM-22)
- [x] 11.3 Competitive ruleset (SYS-08)
- [x] 11.4 Save signature and clock guard (SYS-09)
- [x] 12.1 Campaign data and logic (GDM-22)
- [x] 12.2 Director hooks (GDM-22)
- [x] 12.3 Campaign screens (UI-09)
- [x] 12.4 Story cards and radio (GDM-16)
- [x] 12.5 Content, chapters 1 to 3 (GDM-22, GDM-16)
- [x] 12.6 Content, chapters 4 to 6, balance (GDM-22, GDM-16)
- [x] 13.1 Trophy rules and grants (GDM-17)
- [x] 13.2 Cabinet, toasts, Driver Rank (UI-10)
- [x] 14.1 Mode and saved bests (GDM-18)
- [x] 14.2 Saved ghosts and replays (GDM-18)
- [x] 14.3 Medals, weekly, screen (GDM-18, UI-11)

Phone check of chapter 1 (gate after 12.2): waiting. All content was written before it, at the owner's request.

## Notes
- Online screens (UI-12): built 2026-12-25 as a preview marked Coming soon. No networking; P15 and P16 are not started.
- 11.2 to 14.3: built 2026-12-25 in one pass. Specs: SYS-07 to 09, GDM-16, 17, 18, 22, UI-09, 10, 11.
- After a change of physics, cars or parts: tests/sim/car_pace.gd and tools/rate_cars.py (PR), then tools/gen_medal_times.gd (medals), then tests/test_campaign.gd says which PR numbers in campaign.json moved.
- 14.x: the plan says 12 routes and 67 boards; the maps have 28 routes, so there are 153 boards.
- 12.x: Kings give a pink slip (GDM-24) and ask for a PR (GDM-23) since 2026-12-25, both on the Tier King quests. The campaign reuses them: a PR number per event, the King purse is 1 x the tier purse instead of 3 x.
- 11.1: save v6 is taken by the whole-car kits (PCU-05), so Save and Stats is v7 wherever the plan says v6. Its step in SaveSystem.migrate goes below the v6 one.
- 12.x: PR follows measured pace since 2026-12-25 (GDM-12). In the King quests the Tier F King now drives the Precinct and the Tier D King the Magnate. In the story Dex drives the Precinct too, but Mara keeps the Falke: her race is on dirt, where Powerhouse cars are not allowed.
- Films (GDM-28): built 2026-12-25 from Proposed-Cutscenes-NIS. 18 story films stand in for cards, 3 race intros; words stay in data/story.json. After moving an event to another route, change the film's track too (tests/test_cutscenes.gd says so).
- Rivals (GDM-27), highway run (GDM-29), touge duel (GDM-30), photo mode (UI-26), weather bonus (GDM-25): built 2026-12-25. Plan: docs/DRIFTLINE_Photo_Rivals_Touge_Highway_Plan.md. Highway medal scores: tests/sim/highway_sim.gd, again after a change of physics or of the road.
- Seasons (ENV-16), police in races (GDM-31), pursuit tools (GDM-32), traffic and chopper (GDM-33), camera views (GDM-34): built 2026-12-26. Plan: docs/DRIFTLINE_Seasons_Views_Police_Plan.pdf.
- Smackables (ENV-17) and gutter runs (ENV-18, GDM-40): built 2026-12-26. Plan: docs/DRIFTLINE_Smackables_Plan.pdf, state: docs/SMACKABLES_GUTTERS_PROGRESS.md.
