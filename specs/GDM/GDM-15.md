---
id: GDM-15
title: Headlights Off (Blind Attack)
status: Built
depends_on: [SYS-03, ENV-10, ENV-11]
---
## Story
As a player, I switch my headlights off at night to slip up on a rival, and pay for it by seeing less road.

## Rules
1. Circuit and Sprint only. A round headlight button sits at the bottom right above the speed gauge (bottom left for left-handed). It shows only while lamps are lit. Desktop key: L.
2. A touch on the button toggles the lights and never steers or boosts, also while another finger steers.
3. Lights off hides the player's lamps, beams and idle tail lights. Brake lights still work. The car keeps a soft moonlight edge (ENV-13). Lights are on at race start and again after each day.
4. A rival loses the player only when all are true: it is dark enough for lamps, the player is behind it, the player's lights have been off for 1 s, and the cars are not alongside. Lights on, daylight or being alongside makes the player visible at once. Rivals behind the player always see it.
5. At night a rival that sees lit headlights 4 to 20 m behind moves part of the way toward that car: at most 0.6 m (F) to 1.6 m (S), at a limited speed, always leaving room to pass and never into a car alongside.
6. A rival that has lost the player drops that move and its defence and returns to its line. When the player then appears alongside, the rival lifts to 94 % of its target speed for 0.6 s, once per pass.
7. The nearest rival ahead within 20 m carries a "Sees you" (gold) or "Lost you" (cyan) tag. A small "HIDDEN" banner shows when it loses the player. The words carry the meaning.
8. Lights off changes no speed, score or nitro. Its only gain is that rivals do not see the player; its price is a shorter view (about 130 m).
9. The switch is smooth: lamps, road light, view distance and a dark edge vignette fade over 0.45 s both ways.
10. Deterministic for the same seed and inputs. Daytime rival behaviour does not change.
Tunables: data/ai.json (night), data/feedback.json (headlights, lights)

## Acceptance
- GIVEN night, the player behind with lights off for 1 s and not alongside
  THEN the rival does not see the player
- GIVEN daylight
  THEN rival plans are the same with lights on or off
- GIVEN lit headlights behind
  THEN the rival moves toward them no further than its tier limit
- GIVEN a lost rival and the player alongside
  THEN it hesitates once in that pass
- GIVEN a touch on the headlight button
  THEN the lights toggle and the car neither steers nor boosts

## Open questions
(none)

## Implementation notes
- Files: scripts/logic/ai_field.gd, scripts/logic/ai_racecraft.gd, scripts/logic/ai_driver.gd, scripts/race_input.gd, scripts/car_controller.gd, scripts/ui/race_hud.gd, scripts/race/race_director.gd, data/ai.json, data/feedback.json, assets/ui/icons/headlight*.svg, tests/test_headlights.gd.
- Rule 5 applies to any lit car behind, rivals included, not only the player.
- The headlight button is not offered in the tutorial, Test Drive, side quests or Pursuit. The Tier King duel is a Circuit race, so it has it.
- Headless night races at tier S (City bridge run, Closed Circuit) had no wall hits or respawns, and rival finish times stayed within 0.4 s of the same race without the cover move.
- Not done: phone check of pressing the button while steering, and whether the dark road is readable enough.
