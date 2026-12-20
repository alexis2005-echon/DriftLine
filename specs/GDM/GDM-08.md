---
id: GDM-08
title: Sprint Mode (A to B)
status: Built
depends_on: [GDM-02, GDM-03, GDM-04, GDM-05, GDM-06, GDM-07, SYS-03]
---
## Story
As a player, I race from Point A to Point B.

## Rules
1. 4–6 cars; ordered checkpoints; finish line at B.
2. Optional time-bonus gates in side-quest variants.
3. Same payout table as Circuit (GDM-07).
Tunables: data/modes.json → sprint.* (incl. missed_cp_penalty_s); track data/tracks/sprint_run.json (closed=false).

## Acceptance
- GIVEN all checkpoints passed and B reached first
  THEN result = 1st
- GIVEN a missed checkpoint
  THEN respawn at the last checkpoint (−3 s)

## Open questions
(none)

## Phase 2 implementation notes
- Built: A pad (green) and B pad (pink), ordered checkpoints, respawn at the last checkpoint with the 3 s penalty added to the time, 4 cars, results screen.
- Not built: time-bonus gates (side-quest variants).
