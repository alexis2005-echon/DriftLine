# DriftLine map overhaul: context for Antigravity

Read this whole file before doing anything. It describes the project, what is wrong with the six maps, what you may change, and the order of work.

## 1. The game in short

- Portrait, one-thumb mobile drift racer in Godot 4.8. Project folder: `C:\Users\User\Desktop\DriftLine`.
- The camera is about 48 m up and 36 m behind the car, looking down. Roofs, ground patterns, road shape and big silhouettes matter most. Small wall details are not seen.
- Style: bright, clean, chunky low-poly with flat colours. Everything must be original: no real brands, logos or copied buildings.
- Six maps: City, Suburban, Coastal, Mountain Pass, Dirt Rally, Closed Circuit. Each is one complete map. Events (circuit, sprint, police pursuit) are paths through its roads.
- Cars drive on a flat plane in the simulation; height is visual only. So climbs do not slow a car, but they must look right and never hide the road.

## 2. Two agents, one project

Claude Code is working in the same folder on the game code. To avoid overwriting each other:

**You may create or edit only:**
- `tools/gen_map_pack.py`, `tools/carve_bridges.py`
- a new `tools/check_map_pack.py`
- `assets/map_kits/<map>/` (GLB models)
- `model-sources/maps/` (sources, previews, reports, staged map output, `progress.md`)

**You may write to `data/maps/driftline_map_pack/` only after I approve that map** (section 7).

**Never touch:** `scripts/`, `scenes/`, `tests/`, `specs/`, `assets/shaders/`, `addons/`, any other file in `data/` or `tools/`, or `project.godot`. Do not run git commands. Never delete existing files.

If a goal needs a change in a file you may not touch, do not work around it. Write it in `model-sources/maps/HANDOFF.md` for Claude Code.

## 3. How a map is made

1. `tools/traced_routes.json` holds the traced road network (read only). `tools/map_plan.json` holds planned extra roads, events, area names and landmark positions (read only).
2. `python tools/gen_map_pack.py` builds all six maps into `data/maps/driftline_map_pack/`: `<map>.json`, `<map>_height.png`, `<map>_water.png`, `<map>_minimap.png`. It needs numpy, scipy and Pillow and takes a few seconds.
3. `python tools/carve_bridges.py` must run right after it. It puts the river back under the City bridges. If you skip it, the bridges stand on land.
4. The game reads those files and builds the terrain, roads, houses and trees at load time.

Checked on 23 Dec 2026: running 2 and then 3 on the unchanged scripts gives images pixel-identical to the current ones and the same map data. So any difference you see comes from your edit. Comments that say "do not rerun gen_map_pack.py" only mean "not without step 3".

The top of `gen_map_pack.py` and the README text near its end explain every JSON field. Main facts:
- JSON coordinates are image pixels (888 x 1797). Metres = pixels x `metres_per_pixel`, which differs per map.
- The height grid is 296 x 599 cells, one cell = 3 px. The game multiplies heights by 1.15.
- Roads are 14 m wide. The game flattens the ground itself: it takes the terrain height along the road centre line, smooths it over +-40 m, keeps about 9 m to each side level, then blends into the terrain over 12 m. So the terrain you generate must already have the right height along the centre line.
- Ground steeper than 35 degrees becomes rock and acts as a wall.
- Mountain Pass, Coastal and Closed Circuit have guardrails 2.5 m from the road edge. City, Suburban and Dirt Rally do not.

## 4. What must not change

- Map ids, route ids, route names, modes, laps, tiers, map sizes and `metres_per_pixel`. Player saves use the route ids.
- Every existing route stays, with its length within 5% of today's `length_m`.
- No corner on any route under 13 m radius. Roads and routes both come from the graph edges.
- Circuit start lines stand on a straight of at least 60 m. Sprints start and finish at least 30 m from a junction.
- City roads within 40 m of the three river bridges (`data/bridges.json`) do not move, or the bridges no longer fit.
- No building, water or cliff on a road.
- The generator stays deterministic (fixed seeds). Working on one map must not change the output of another.
- JSON keys that exist keep their meaning and format. `buildings_px` stays `[x, y, w, h, floors]`, axis-aligned. New information goes in new keys, which the game ignores until Claude Code adds support.

## 5. What is wrong now

### All maps
- Away from the roads the land is one flat colour with stripes: no fields, paths, plazas, yards or groups of trees.
- Leftover road stubs of 3 to 24 m at many ends, and some very sharp road joins. They look like spikes and broken corners.

### Mountain Pass (most important)
- It is completely flat. Every road is at 6 m for all 4.4 km. Cause: in `make_maps()` the height is `150 * smoothstep(d / 240) + noise * smoothstep(d / 100) + 5`, where `d` is the distance to the nearest road. Height never depends on where along the road you are.
- Stubs under 25 m: edges 0, 1, 8, 9, 14, 20, 22. Edge 16 (31 m) is a very short link.

### City
- Buildings stand on a fixed 27 m grid that ignores the roads.
- Sharp joins (px): (487,651), (525,647), (466,682), (531,691), (359,1436). The first four are one knot of tiny road pieces around (450-690, 590-770) by the north bridge.
- Dead-end stubs under 25 m: edges 0, 3, 4, 8, 9, 54, 63, 82, 83.
- Unused short links: edges 2, 5, 14, 26.
- No open spaces, park or main square.

### Suburban
- 149 of the 360 houses overlap another house. Cause: `building_field()` checks distance to roads and water, but never to houses already placed.
- Houses stand in a single thin line along the roads.
- Sharp joins (px): (484,429), (400,1119). Stubs: edges 0 and 5.

### Coastal
- Only 6 houses. About 20% of the road has nothing within 30 m.
- Road slopes over 12%: about 19% near px (305,1401) and 15% near (412,1251), smoothed over 80 m. Short stretches reach about 31%.
- Sharp joins (px): (460,1176), (786,1002), (814,1330). Stubs: edges 0, 1, 4, 6.

### Dirt Rally
- Road slopes over 12%, smoothed: about 28% near px (353,1021), 24% near (287,1063) and (670,898), 21% near (331,646), 14% near (364,1313). Short stretches reach about 33%.
- Sharp join: (758,1255). Stubs: edges 9, 11, 12, 13.
- The same straw field everywhere.

### Closed Circuit
- The roads are fine. Trackside is empty: no paddock, pit area, car park or spectator banks.

Edge numbers and pixels are from the current JSON files. Edge numbers change once you remove an edge, so locate things by pixel position.

## 6. What to build

### A. Road clean-up (all maps)
- Contract every dead-end stub shorter than 25 m into its junction or road, before routes are built. A route that started on a stub starts on the real road instead.
- Straighten or widen sharp joins so that two roads leave a junction at 50 degrees or more where the route rules in section 4 allow it. If one cannot be fixed without breaking a rule, leave it and list it in the report.
- City knot by the north bridge: simplify it to fewer, clearer junctions. Do not break any route.

### B. Heights
- **Mountain Pass:** a real pass. Give each junction an elevation, run smooth road profiles between them along each edge, then shape the mountains around the roads: a rock wall on one side, a drop or valley on the other, peaks well above the road. Target 60 to 90 m between the lowest and highest road point in game. Summit Run must clearly climb or descend along its length, and Ridge Loop must have both a climb and a descent.
- Two roads near each other at different heights need room for the bank between them. If there is no room, bring their heights closer.
- **All maps:** no road slope over 12% in game (10.4% in the generated data), measured over 20 m. Coastal and Dirt Rally keep their hills, but cut and fill along the roads. `grade_new_roads()` already does this for new roads and is a good starting point.
- Never let a slope beside the road block the camera's view of the road.

### C. Buildings
- No building overlaps another. Keep at least 3 m between footprints, measured with the building turned to any angle.
- City: place buildings in rows along the streets, facing them, with blocks behind. Footprints 16-20 m by 13.5-16.5 m, so the finished City models (18 x 15 m) fit with little stretching. Keep the tall centre and lower edges. Leave space for one main square, one park and small car parks.
- Suburban: houses 10 x 8 m in small neighbourhoods, with some second rows, not one line along every road. Keep between 280 and 360.
- Coastal: small groups of houses near the beaches, 25 to 40 in total, at least 8 m from any road.
- Mountain Pass, Dirt Rally and Closed Circuit: leave `buildings_px` empty. Their buildings are placed as models later (next part).

### D. New data keys for Claude Code to use later
- `building_yaw`: one angle in degrees per entry of `buildings_px`, same order. 0 = the front faces +y in the image (down). Positive turns clockwise seen from above.
- `ground_px`: list of `{"type", "px": [[x,y], ...]}` polygons, drawn under everything: `plaza`, `park`, `parking`, `field_a`, `field_b`, `dirt_path`, `rock`, `forest_floor`, `sand`, `paddock`. They must not cover a road.
- `forest_px`: list of `{"biome", "density_per_km2", "px"}` polygons for real groups of trees.
- `placements`: list of `{"kit", "px": [x,y], "yaw", "scale"}` for special models from `assets/map_kits/`, for example the pit building or farmhouse. At least 6 m from any road edge.
- Keep each map under about 60 polygons and 40 placements. This is a phone game.

### E. Models
- The nine City models are finished and approved. Do not change them.
- Remaining models, all under 300 triangles unless noted:
  - Suburban: House_Gable, House_Hip, House_LShape, House_TwoStorey, House_Garage (footprint exactly 10 x 8 m); Shed (3 x 2.5 m), Trampoline, Swing_Set (under 150)
  - Coastal: Beach_House (10 x 8 m), Seafood_Shack (6 x 5 m), Fishing_Boat (7 m), Jetty_Section (8 x 3 m)
  - Mountain Pass: Log_Cabin (8 x 6 m), Tea_House (9 x 7 m), Cliff_Rock_Large (8 to 10 m), Fallen_Log (6 m)
  - Dirt Rally: Farmhouse (10 x 8 m), Grain_Silo (4 m wide, 11 m tall), Tractor (4 m), Stacked_Bales (4 x 3 m)
  - Closed Circuit: Pit_Building (24 x 8 m), Control_Tower (6 x 6 m, 14 m tall), Sponsor_Arch_Panel (6 m, abstract shapes), Tent_Paddock (5 x 5 m)
- Same technical rules as the City models: 1 unit = 1 m, transforms applied, origin at the footprint centre, lowest point at Z = 0, front faces Blender -Y, "+Y Up" on export, flat-colour materials only (max 8), glowing parts use Window_Lit or Sign_Lit with Emission, no textures, no collision, no lights or cameras.

### F. Parking lots and closed exit roads

Dead ends must look planned. After the stub clean-up only five true dead ends are left, so the places where stubs were removed are used too. Every true dead end becomes a parking lot or an exit road.

**Parking lots** (`parking_lots`: list of `{"px": [[x,y] x4], "entrance_px": [x,y], "yaw", "bays", "style"}`)
- A lot opens off the end or side of a road, about 35-45 m by 25-30 m, level, at the height of the road. Bays run along the outer edges only. The middle stays empty, so a car can drift round it and drive out again.
- `style`: `asphalt`, `gravel` (Dirt Rally) or `lookout` (Mountain Pass, with a view over the drop).
- A lot may touch its own road at the entrance. It never covers any other road, building, water or cliff, and never the start grid or finish line of a sprint.

**Exit roads** (`exit_roads`: list of `{"px": [[x,y], ...], "barrier_px": [x,y], "barrier_yaw"}`)
- An exit continues a road outwards, 14 m wide, with a gentle curve at most, until it leaves the map. It looks as if the road goes on to the next town. Its last point lies on the map border.
- It is scenery behind a barrier: do NOT add it to `graph`, `roads_px` or any route. The suspect in Police Pursuit must never choose it.
- The barrier closes the whole width. It never stands closer than the present end of the road, so no sprint loses its grid or run-off. At a sprint finish leave 30 m of open road past the line, or as much as the map allows. At a side exit the barrier stands about 13 m from the centre of the main road.
- Shape the terrain for exits like any road: height along the centre line, level for 9 m each side, 12% at most in game, no water or cliff. Buildings, ground areas and placements keep the same distance as from other roads.

**Where** (pixels; move a spot by up to 60 px if it does not fit, or drop it and say so in the report)

| Map | Parking lots | Exit roads |
|---|---|---|
| Mountain Pass | lookout beside the road near the top end (176,299), clear of the Summit Run grid and the Pass Descent finish | from the top end (176,299) to the west or north border; from the east bend (827,740) to the east border; from the valley bend (324,1411) to the south border |
| Suburban | the cul-de-sac (725,428), past the finish of North Court Run | from about (684,763) to the east border |
| City | about (377,1135); one more near downtown if there is room | from (792,1660) to the south-east; from about (77,421) to the west |
| Coastal | beach car parks at about (272,765) and (398,1301) | from (178,59) to the north; from (773,1773) to the south |
| Dirt Rally | gravel yard at about (508,1285) | from about (761,1284) to the east; from about (542,1461) to the south |
| Closed Circuit | paddock car park beside the pit area | none, it is a private track |

**Barrier and sign**, for Claude Code to build and place (describe them in HANDOFF.md): red and white barriers across the full width, two warning lamps, cones in front, and one large ROAD CLOSED board. The board is about 6 m wide, tilted back 30-40 degrees so it can be read from the high camera, and faces the oncoming car. This is the only text allowed on a sign.

**Checker:** exits stay out of the graph and reach the border; barriers are not closer than allowed; lots and exits are clear of other roads, buildings, water and cliffs; slopes are within the limit; no true dead end is left without a lot or an exit.

## 7. How to work

**Set-up, once**
1. Copy `data/maps/driftline_map_pack/`, `tools/gen_map_pack.py` and `tools/carve_bridges.py` to `model-sources/maps/backup/`. That folder is ignored by Godot.
2. Let both scripts read an output folder from the environment variable `MAP_PACK_OUT`, with today's folder as the default. Always use `model-sources/maps/staged/` while you work.
3. Run both scripts unchanged into `staged/` and confirm that the images match the current ones exactly and the JSON data is equal. If not, stop and tell me.
4. Write `tools/check_map_pack.py`. It checks a pack folder against the backup and prints PASS or FAIL per map for: every rule in section 4, road slopes, building overlaps, buildings against roads and water, stubs under 25 m, sharp joins, polygons on roads. It also prints road height range, total road length and number of buildings.

**Then one map at a time, in this order:** Mountain Pass, Suburban, City, Coastal, Dirt Rally, Closed Circuit. For each map:
1. Roads (A) with parking lots and exit roads (F), then heights (B), then buildings and new keys (C, D). Roads come first because everything else depends on them.
2. Generate into `staged/`, run the checker, and fix every FAIL.
3. Confirm that the other five maps did not change.
4. Save `model-sources/maps/report_<map>.png`: before and after from above side by side, with roads, water, buildings, trees and ground areas drawn, plus a height profile of each route.
5. Add a short entry to `model-sources/maps/progress.md`: what changed, checker result, anything left open.
6. **Stop and wait for my approval.** Do not start the next map.
7. After I approve, copy only that map's four files from `staged/` to `data/maps/driftline_map_pack/`. Do not touch any `.import` file.
8. Then make that map's models (E) with one preview image, and stop again.

**Handoff.** After each approved map, update `model-sources/maps/HANDOFF.md` for Claude Code: new keys and their meaning, new models with sizes, and code changes you recommend but did not make.

## 8. Done means

- The checker passes on all six maps.
- Mountain Pass climbs and descends, with peaks and drop-offs.
- No overlapping houses, no stubs, and no unexplained sharp joins.
- Every dead end is a parking lot or a closed exit road.
- Every route still exists and drives the same roads or cleaner ones.
- Nothing outside the allowed folders has changed.
