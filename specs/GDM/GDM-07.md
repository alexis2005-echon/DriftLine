---
id: GDM-07
title: Circuit Mode
status: Built
depends_on: [GDM-02, GDM-03, GDM-04, GDM-05, GDM-06, SYS-03, MAP-02]
---
## Story
As a player, I race laps against rivals.

## Rules
1. 2–4 laps by track length; 6-car grid (you + 5 AI), standing start, 3-2-1-GO countdown.
2. 5 AI rivals at event PR ±15: rivals are the cars of the event tier closest to the player car's PR (including installed parts). No rival is more than `rival_pr_cap` (30) PR above the player; a short pool repeats cars.
3. Laps count only if every checkpoint is passed in order.
4. Last lap shows a "Final Lap" banner and a ghost line of your best lap.
5. Payout: 1st 100%, 2nd 70%, 3rd 50%, others 30% of the event purse, plus the drift bonus (GDM-05).
6. Wrong-way warning after 2 s against the racing line.
Tunables: data/modes.json → circuit.*, gate_half_m, wrong_way_s; track data/tracks/*.json (closed, checkpoints, grid).

## Acceptance
- GIVEN a skipped checkpoint
  THEN the lap is not counted
- GIVEN 1st place
  THEN payout = 100% purse + drift bonus

## Open questions
(none)

## Phase 2 implementation notes
- Built: laps, checkpoints with a gate (lateral limit) and a cut rule (a jump of more than 30 m in one tick counts as a cut), lap timer, best lap, position, Final Lap banner, wrong-way banner, results with Drift Dollars and XP (placeholder values in data/modes.json).
- Not built: ghost line, PR-based rival matching (rivals use the event tier), wall hits, car-to-car collisions.
- Built (Phase 7 part E): ghost of the best lap on the final lap (GhostLap, a translucent car); tier variants: B and A circuits run one extra lap, S runs two extra laps at night (data/modes.json tier_variants).
