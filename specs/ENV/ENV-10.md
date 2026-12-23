---
id: ENV-10
title: Day and Night Cycle
status: Built
depends_on: [ENV-01, ENV-02, ENV-09, MAP-07]
---
## Story
As a player, I see time pass while I race: a race can start in daylight and finish at night.

## Rules
1. One game day lasts 12 real minutes. The clock advances only while racing, not in the test drive or the tutorial. The hour is saved in the profile.
2. The look is blended from the day, dusk and night presets (ENV-01). Keyframes: 00:00 night, 04:48 night, 06:00 dusk colours (dawn), 07:30 day, 16:30 day, 18:00 dusk, 19:36 night. At dawn the sun yaw is mirrored.
3. S-tier events and night quests start at 21:30 on their own copy of the clock and do not change the saved hour. The night style bonus is decided at race start.
4. The sun moves every frame. Sky, fog, ambient, water, window light, lamp glow, road dampness and flare brightness update twice a second. Only shader parameters and environment values change: no mesh or material is rebuilt during a race.
5. Sun shadows (High) fade out before night.
6. Every car has night lights. The clock decides when they show.
7. The HUD shows the time (HH:MM) as a third chip under the lap chip.
8. The road stays at least 3:1 against the ground on screen at every hour. At dusk and night the ground gets a moonlight floor (a share of its own colour); the road stays dark.
Tunables: data/time.json, data/environments.json

## Acceptance
- GIVEN a keyframe hour
  THEN the blended look equals that preset
- GIVEN any hour, midnight included
  THEN nothing jumps
- GIVEN noon
  THEN lamps are off; GIVEN dusk or night, THEN they glow
- GIVEN a race is left
  WHEN the clock has moved
  THEN the hour is saved and loads again
- GIVEN an S-tier event
  THEN it starts at 21:30 and the saved hour does not change

## Open questions
(none)

## Implementation notes
- Files: scripts/logic/world_clock.gd, scripts/logic/env_preset.gd, scripts/logic/profile.gd, scripts/race/race_director.gd, scripts/race/world_env.gd, scripts/track.gd, scripts/car_controller.gd, scripts/ui/race_hud.gd, scripts/maps/map_builder.gd, scripts/maps/bridge_builder.gd, scripts/maps/flare_gate.gd, assets/shaders/terrain.gdshader, data/time.json, tests/test_day_night.gd.
- The night preset now applies to every night-tier event picked in Event Select, not only to circuits.
- Measured road against ground on desktop screenshots: 3.1:1 or more (city at 06:00, 18:00 and midnight; mountain pass and City on Low at midnight). `ground_lift` in data/time.json trades this against a darker night.
- Low quality has a flat terrain material, so its moonlight floor uses one ground colour per map.
- Not done: phone check of night brightness, frame rate and the clock across a long race.
