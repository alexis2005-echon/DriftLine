---
id: ENV-01
title: Environment Presets (Sky, Fog, Tonemap)
status: Built
depends_on: [MAP-01, MAP-04, SYS-02]
---
## Story
As a player, each map has its own sky, light and mood, so a screenshot tells me which map it is.

## Rules
1. A new data/environments.json holds one preset per map, with day, dusk and night variants. Fields:
   - sky: top, horizon and ground colours of a procedural sky.
   - fog: colour, start and end distance, optional height fog.
   - sun: rotation, colour, energy. Night uses a dim moon and street lamps.
   - ambient: taken from the sky, with an energy value.
   - tonemap: Filmic or ACES, exposure, white point.
   - glow: threshold and strength. Headlights, brake lights and the boost flame pass it.
   - water: shallow and deep colour, wave scroll speed (Coastal, City river, Suburban pond).
2. _setup_world() in scripts/race/race_director.gd loads the preset by map_id and time of day. Top-tier events keep using the night variant.
3. Medium (default): blob shadows under cars only, linear depth fog tinted by map, Filmic tonemap, light glow. High: real cascade shadow from one light, height fog in valleys, a colour grade LUT per map.
4. Low turns glow and fog tint off. Quality presets in data/settings.json switch shadows, fog quality and glow.
5. Road against terrain keeps a luminance contrast of at least 3:1 under every preset.
6. Each map has one accent colour (landmark colour) in its preset.
Tunables: data/environments.json, data/settings.json

## Acceptance
- GIVEN each of the six maps
  THEN a preset exists for day, dusk and night
- GIVEN a night event
  THEN the night preset loads
- GIVEN quality Low
  THEN glow and fog tint are off
- GIVEN a screenshot of any map on Medium
  THEN road against terrain contrast is at least 3:1

## Open questions
(none)

## Implementation notes
- Phase A. Replaces the flat colour background, flat ambient light and single sun in _setup_world().
- Built: data/environments.json (6 maps x day / dusk / night, plus accent colour and grade per map); scripts/logic/env_preset.gd (variant choice, quality trimming), scripts/race/world_env.gd (ProceduralSky, depth fog, tonemap, glow, grade, sun or moon); RaceDirector._setup_world() / _apply_world() re-apply on live setting changes. City defaults to dusk, every night event uses the night variant (Track.force_night).
- Quality flags added to data/settings.json: glow_mult (0 / 0.6 / 1), fog_tint, height_fog, grade, blob_shadow, skid_persist, prop_density. Prefs copies them to Config.physics.perf.
- Water: assets/shaders/water.gdshader, colours and scroll speed from the preset. Cars get a soft blob shadow (scripts/vfx/blob_shadow.gd) unless real shadows are on (High).
- Colour grade: High uses a generated 3D LUT per map (scripts/logic/grade_lut.gd: brightness, contrast, saturation and a warm or cool tint, 16 x 16 x 16, no texture files). Checked with a render: an extreme red tint turned the grass dark red, so the channel order is right.
- Colour space fix found by rendering: palette and vertex colours are authored as sRGB but were drawn as linear, which washed the ground out to pale mint. Terrain, trees, roofs, props, furniture, road and building shaders now treat them as sRGB. Night variants are 1.8x brighter than before so the road stays readable.
- Headlight beams are a soft additive shader (assets/shaders/headlight.gdshader).
- Road against terrain 3:1 is checked in tests/test_road_dressing.gd and tests/test_landmarks.gd (stripes, snow and wet sand included).
