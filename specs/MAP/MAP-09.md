# MAP-09: one road surface per map

**Why.** Roads were separate 14 m strips stacked at slightly different heights, with a round patch on every junction. Strips and patches cut through each other. Half of the triangles showed their back side, so the road was lit from below and looked black.

**What.** `tools/build_roads.py` reads the planned network in `model-sources/maps/staged/` and writes the pack in `data/maps/driftline_map_pack/`.

1. A node where only two roads meet becomes a normal bend (radius up to 26 m).
2. Sprint start and finish lines move along the road until the whole grid stands on road and there is room to stop.
3. Every old dead end gets a parking lot beside the nearest road with room (`dead_ends`, `parking_lots[].dead_end_ids`).
4. Exit roads are joined to the road as it now runs; their barrier always stands off every road.
5. All roads, turns, exits and lots are merged into one outline with 9 m corner fillets. Shoulder, kerbs, edge lines and guardrails are cut from that outline, so nothing overlaps.

**Run it after any change to the staged maps:** `python tools/build_roads.py [map ids]` (needs numpy, scipy, shapely 2, Pillow). It prints the checks for every route. `gen_map_pack.py` alone no longer updates the game's maps.

| File per map | Use |
|---|---|
| `<map>_roads.json` | road mesh, rails, parked cars, wheel stops (`scripts/maps/road_surface.gd`) |
| `<map>_surface.png` | distance to the road edge: collision, off-road grip, placement |
| `<map>_ground.png` | ground colour areas (fields, parks, sand) |

The PNG files must keep the import type "Keep File", or they are missing on the phone.

**Rules in tests** (`tests/test_road_surface.gd`): every route has 5.5 m of road on both sides; every grid slot is on the road and free; the surface covers its outline exactly once; lots are drivable, parked cars and exit barriers are solid.

**Node and edge numbers changed** with the staged network. The old dead-end numbers are kept in `dead_ends`.

**Changed on purpose:** road colour from #1F2024 to charcoal #4B4C50 (dirt #7A5F45), so the contrast rule against the ground is now 1.6:1 instead of 3:1, with a 4:1 white edge line. Wear lanes are drawn by the shader. Dirt Rally has no painted lines or kerbs.

**Not done:** the models named in `placements` do not exist yet and are skipped.
