---
id: SYS-03
title: AI Driver
status: Built
depends_on: [GDM-04, GDM-05, MAP-02]
---
## Story
As a player, I race rivals that drive like me, at a fair level, so races stay close.

## Rules
1. AI is matched by tier (PR in the full game) with limited rubber-banding so races stay close but fair (plan section 11).
2. The AI follows the track racing line and uses the same car model and physics as the player, so it can slide and drift.
3. Target speed = min(v_safe from look-ahead curvature, top speed) × tier skill scale; the AI brakes with the same brake law as GDM-04.
4. Tier skill (data/ai.json): speed scale and mistake chance (a short moment of carrying extra speed).
5. Rubber-banding changes target speed by at most ±8% within 80 m of the player and can be turned off in data/ai.json (rubber_band.enabled).
6. Drift behaviour: a short full-lock kick into tight corners; afterwards the path-following error counter-steers the slide.
7. Flee behaviour (Pursuit suspects): same driver, picks the main route or a shortcut alley each lap, fires one boost per cooldown when the police are close.
8. Auto-respawn (plan section 11 "Collision recovery"): when a car is off the track (far from every road, or in water), upside down, or below 2 m/s for 5 s, it is put back on the nearest track point facing forward after a short fade. Respawns are counted on the results screen and in the telemetry log. Tunables: data/walls.json → respawn.
Tunables: data/ai.json

## Acceptance
- GIVEN any placeholder track
  THEN the AI completes 20 laps with zero stuck events (stuck = under 2 m/s for 5 s)
- GIVEN rubber-banding switched off in data
  THEN the target speed does not depend on the gap to the player
- GIVEN a curve and two tiers
  THEN the higher tier has the higher target speed

## Open questions
(none)

## Phase 2 implementation notes
- Built: rules 1–7. Soak test: tests/soak/ai_soak.gd.
- Built (Phase 7): rule 8. "Upside down" cannot happen in the arcade model; the rule is kept in the code for later physics.
- Not built: traffic.
