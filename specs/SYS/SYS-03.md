---
id: SYS-03
title: AI Driver
status: Built
depends_on: [GDM-05, MAP-02]
---
## Story
As a player, I race rivals that drive like me, at a fair level, so races stay close.

## Rules
1. AI is matched by tier (PR in the full game) with limited rubber-banding so races stay close but fair (plan section 11).
2. The AI follows the track racing line and uses the same car model and physics as the player, so it can slide and drift.
3. Target speed = min(v_safe from look-ahead curvature, top speed) × tier skill scale; above it the AI brakes (scripts/logic/corner_speed.gd). Suspects and traffic do the same; the player's car never brakes by itself.
3a. Rivals (racers) plan each corner between the grip speed and what a slide holds (`racer.plan_share`, per tier, 0.5) and brake only as late as the distance left allows (`plan_brake`, `plan_drift`). They skip a gutter whose safe speed is under `gutter_keep` (0.85) of their speed. The wall look-ahead is 0.2 s (data/walls.json `ai_lookahead`).
4. Tier skill (data/ai.json): speed scale and mistake chance (a short moment of carrying extra speed).
5. Rubber-banding changes target speed by at most ±8% within 80 m of the player and can be turned off in data/ai.json (rubber_band.enabled).
6. Drift behaviour: the driver pulls the handbrake when the coming corner needs more turning than grip gives (`drift_need`), steers the slide along its line, and lets go when the nose points down the road (`drift_release_deg`, `drift_release_s`).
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

## Rivals that race (rivals only; Pursuit suspects, traffic and the bot keep the behaviour above)
9. Racing line: per route, a smooth lateral offset per sample (out-in-out, minimum curvature), computed once, at least
   1.5 m inside the road edge. The AI steers to centre + offset and takes corner speed from the curvature of that path.
   `PathSamples.points` stays the centreline.
10. Personality: seeded traits (lane bias up to 2.5 m, braking point, corner speed, aggression, consistency, drift kick
    threshold, timing and length) from about five archetypes; a grid never has one archetype only. Same seed, same race.
    No target is closer than 1.5 m to the road edge.
11. Awareness: each rival knows the other cars' distance along the road, lateral position and speed. With no room it
    matches speed and keeps a gap; with room it picks a side (inside of the next corner first), commits, passes and
    merges back. Side by side it holds at least 2.8 m between centres. Tiers A and S may defend with one move per
    straight, never into a car alongside. The target lane changes at a limited rate. At the start a rival holds its grid
    lane for 60-80 m with a small reaction delay. Mistakes are visible: run wide, brake late or slide.
12. Catch-up (replaces rule 5 for rivals): each rival has its own target gap to the player, spread from ahead to
    behind, with a dead zone; subtle, and weaker at higher tiers.

## Acceptance (rivals that race)
- GIVEN any route THEN the racing line stays on the road
- GIVEN the same seed THEN the race is the same
- GIVEN a slower car ahead with room THEN the rival picks a side; with no room it follows without contact
- GIVEN a grid THEN the catch-up targets are spread out

## Pack baseline (Stage 0, before any behaviour change)
`ai_soak.gd -- pack`, seed 20261220: closed_circuit_lap, ridge_loop, downtown_loop, dirt_rally_loop (6 cars, 3 laps),
bridge_run, coastal_run (4 cars). Do not re-measure after behaviour has changed.

| tier | lateral RMS m | within 3 m % | bumps/car/lap | overtakes/race (races with one) | finish gap s | lap avg s | wall hits | stuck | DNF |
|---|---|---|---|---|---|---|---|---|---|
| F | 1.20 | 14.3 | 82.2 | 3.7 (6/6) | 4.3 | 78.84 | 0 | 0 | 0 |
| D | 1.33 | 5.4 | 40.3 | 0.8 (2/6) | 6.5 | 67.66 | 0 | 0 | 0 |
| C | 1.48 | 12.5 | 51.1 | 1.5 (3/6) | 10.6 | 65.42 | 0 | 0 | 0 |
| B | 1.58 | 10.4 | 51.0 | 2.3 (5/6) | 5.1 | 62.63 | 0 | 0 | 0 |
| A | 1.68 | 12.5 | 42.3 | 3.2 (5/6) | 6.8 | 59.40 | 0 | 0 | 0 |
| S | 1.79 | 10.6 | 43.3 | 1.8 (5/6) | 5.3 | 56.99 | 0 | 0 | 0 |
| all | 1.50 | 11.0 | 51.7 | 2.2 (26/36) | 6.4 | 65.16 | 0 | 0 | 0 |

## Pack result (Stage 4, all stages in)
Same command, seed and routes as the baseline.

| tier | lateral RMS m | within 3 m % | bumps/car/lap | overtakes/race (races with one) | finish gap s | lap avg s (vs baseline) | wall hits | stuck | DNF |
|---|---|---|---|---|---|---|---|---|---|
| F | 3.10 | 1.3 | 0.60 | 14.0 (6/6) | 12.2 | 77.85 (-1.3%) | 0 | 0 | 0 |
| D | 3.13 | 1.8 | 1.05 | 11.8 (6/6) | 5.5 | 67.32 (-0.5%) | 1 | 0 | 0 |
| C | 3.11 | 2.3 | 1.25 | 17.5 (6/6) | 4.4 | 64.02 (-2.1%) | 2 | 0 | 0 |
| B | 3.21 | 2.0 | 1.09 | 13.5 (6/6) | 4.7 | 61.34 (-2.1%) | 1 | 0 | 0 |
| A | 3.17 | 2.3 | 1.25 | 17.0 (6/6) | 5.2 | 57.89 (-2.5%) | 2 | 0 | 0 |
| S | 3.19 | 1.8 | 0.84 | 11.7 (6/6) | 7.7 | 55.73 (-2.2%) | 1 | 0 | 0 |
| all | 3.15 | 1.9 | 1.01 | 14.3 (36/36) | 6.6 | 64.03 (-1.7%) | 7 | 0 | 0 |

Every target is met except wall hits (7 against 0). All of them come from visible mistakes: with mistakes off there are none.
Lap times are matched in a pack, so a rival alone on the road is slower than before these rules.

## Tuning for the handbrake drift
- `tests/soak/scripted_player.gd` plays like a person: arrows and handbrake only, ten decisions a second. The soak drives
  every race route with it and prints how much slower a rival of the car's tier is (PLAYER lines).
- Target: tier F rivals 2 to 8% slower. data/ai.json -> racer: speed_scale F .93, D .98, C 1.12, B 1.12, A 1.22, S 1.26;
  allowance 0.42 (extra corner speed), handling_use 1 (trusts the car's handling), brake_look_s 1.0 (brakes later).
  Higher tiers land at about 3 to 14%, before catch-up.
- The pack tables above are from before the handbrake drift.

## GDM-27
The five archetypes are now five named kinds of driver and differ more. Their rules and numbers are in GDM-27.
