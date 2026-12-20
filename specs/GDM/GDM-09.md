---
id: GDM-09
title: Police Pursuit (player = police)
status: Built
depends_on: [GDM-04, GDM-05, GDM-06, SYS-03, MAP-02]
---
## Story
As a player, I am the cop chasing a fleeing suspect.

## Rules
1. The player's car gets an automatic police livery + lightbar (cosmetic).
2. 1 suspect (later 2–3), city maps, 2:30 limit.
3. Bust fills at 12 m (faster when closer); Escape fills beyond 40 m.
4. Slam: drift into the suspect for +25% bust.
5. Suspect AI uses traffic, shortcuts and one boost per lap.
6. Bust = bounty in DD; escape or timeout = small consolation payout.
7. (Session brief) Bust only fills while the police car is in line behind the suspect (cone, default ±40°), and drains otherwise.
Tunables: data/modes.json → pursuit.*; suspect behaviour data/ai.json → flee.*; track data/tracks/city_block.json (branches = shortcut alleys).

## Acceptance
- GIVEN Bust = 100%
  THEN result = BUSTED, bounty paid
- GIVEN Escape = 100% or timer = 0
  THEN result = ESCAPED

## Open questions
(none)

## Phase 2 implementation notes
- Built: lightbar livery, suspect(s) fleeing along the loop and taking shortcut alleys, one boost per cooldown, bust and escape meters, 2:30 timer, results.
- Not built: Slam, traffic, wall hits.
- Built (Phase 7 part E): civilian traffic, 5 slow cars on seeded walks over the street network (data/modes.json pursuit.traffic). Touching one is a wall hit for the player. Suspects do not yet use traffic on purpose.
- Built (Phase 7 part F): two traffic cars drive the suspect's own route just ahead of it (shield_count). The suspect drives through them, the player cannot.
