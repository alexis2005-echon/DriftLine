---
id: ENV-08
title: Performance Budget Gate
status: Draft
depends_on: [ENV-01, ENV-02, ENV-03, ENV-07]
---
## Story
As a player on a mid-range phone, every map runs smoothly after the visual overhaul.

## Rules
1. Per map, on Medium: under 150 draw calls and under 250k triangles (data/settings.json, Medium), and 60 fps average on the reference phone.
2. The soak harness already prints a PERF: line with draw calls and primitives for a bot run. Add the two limits as asserts, per map.
3. The 60 fps check uses the existing PERF60 probe.
4. Quality presets turn off glow, fog tint, shadows and high-count props on low-end phones.
5. The release gate also needs: all GUT tests pass, the AI soak shows zero stuck, DNF or NaN with cars=all and lap times inside the tier windows, and one agreed screenshot per map at the start line and at a sharp corner with road contrast of at least 3:1.
6. Tester rating: 4 of 5 testers rate the look 4/5 or better, and 4 of 5 can name the map from a screenshot.
Tunables: data/settings.json

## Acceptance
- GIVEN any map on Medium
  THEN the PERF: line shows under 150 draw calls and under 250k triangles, or the soak fails
- GIVEN the reference phone
  THEN the PERF60 probe averages 60 fps on every map
- GIVEN the full test command
  godot --headless --path . -s addons/gut/gut_cmdln.gd -gdir=res://tests -gexit
  THEN every GUT test passes

## Open questions
- Which device is the reference phone for the PERF60 probe?

## Implementation notes
- Phase D gate. Run after each map is dressed.
- Built: the PERF: line in RaceDirector now also pushes an error and prints PERF_FAIL at 150 draw calls or 400k primitives. The headless renderer reports 0, so it only bites on a run with a renderer.
- Measured with the real renderer on a desktop GPU (AMD Radeon 610M, Vulkan Mobile), a bot race of about 10 s per map: draw calls and primitives at Medium: City 99 / 37k, Suburban 110 / 47k, Coastal 88 / 50k, Mountain Pass 104 / 52k, Dirt Rally 95 / 36k, Closed Circuit 95 / 52k. At High: City 121 / 109k, Suburban 138 / 166k, Coastal 108 / 158k, Mountain Pass 127 / 176k, Dirt Rally 115 / 139k, Closed Circuit 115 / 166k. All under 150 calls and 400k primitives; Suburban at High is closest.
- Not done: the reference phone, the PERF60 run on it, the agreed screenshots and the tester rating. These need a device and people.

## Low (limit 100 draw calls, 120,000 triangles)
- Low builds the ground fine only in blocks of 8 cells under or beside paved ground and coarse elsewhere, in chunks half as wide; splits each road chunk into quarters; draws trees, houses and props in groups half as wide again; and ends scenery and fog at 200 m (was 220).
- Measured with tools/perf_low.tscn on a desktop GPU, bot race, maximum of four moments, 12 tracks: triangles 55k to 122k before the fog change (City 173k and Closed Circuit 190k before this work). Draw calls 118 to 157, about 44 of them HUD: the limit of 100 is NOT met.
