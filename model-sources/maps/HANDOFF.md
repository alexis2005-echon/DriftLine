# Map overhaul: game code handoff

All six maps are built in `model-sources/maps/staged/`. Nothing is in `data/maps/` yet, and no game code, test or shader was changed. The Godot game has not been run against the new data.

## What the game does with the new data today

The new keys are ignored until the code below exists. Road, height, water and building changes take effect as soon as the files are copied.

## Conventions

- All `px` values are image pixels. World metres = px x `metres_per_pixel`. Image x is world x, image y is world z.
- Every `yaw` is in degrees. 0 faces +y in the image (world +Z). Positive turns clockwise seen from above.
- In Godot, a mesh whose front is +Z (Blender -Y) takes `rotation.y = -deg_to_rad(yaw)`.
- The facing vector is `(-sin(yaw), cos(yaw))` in image x, y.

## `parking_lots`

`[{px: [4 corners], entrance_px, yaw, bays, style}]`

| Map | Lots | Style |
|---|---|---|
| Mountain Pass | 1 | lookout |
| Suburban | 1 | asphalt |
| City | 2 | asphalt |
| Closed Circuit | 1 | asphalt |
| Coastal | 2 | asphalt |
| Dirt Rally | 1 | gravel |

- Corners 0-1 are the entrance edge. Corners 2-3 are the back edge. `yaw` points from the entrance into the lot.
- The lot is drivable. It uses the surface of its style: asphalt, gravel, or a lookout (paved, with the open view over the drop).
- Pave the short gap between the road edge and the entrance (the entrance is at most 10 m from the road centre).
- Paint bay lines, 2.8 m wide, along the back edge and along both side edges from 11 m past the entrance edge. `bays` is the total.
- Park cars in some of the edge bays. Keep the middle empty.
- A parked car is a solid obstacle.
- The data is already level at road height. Check that `flatten_under()` does not tilt the part of a lot near the road.

## `exit_roads`

`[{px: [[x, y], ...], barrier_px, barrier_yaw}]`

| Map | Exits |
|---|---|
| Mountain Pass | 3 |
| Suburban | 1 |
| City | 2 |
| Closed Circuit | 0 |
| Coastal | 2 |
| Dirt Rally | 2 |

- Each exit is 14 m wide. `px[0]` is on the main road and the last point is on the map border.
- Draw the whole exit as road.
- It is drivable from `px[0]` up to the barrier. Everything behind the barrier is scenery.
- The barrier is a solid wall in every mode, Police Pursuit included. It spans the full width at `barrier_px`.
- `barrier_yaw` is the direction toward the oncoming car.
- Each barrier has:
  - red and white barrier blocks across the full width (`road_dressing.gd` `_barriers()` already builds these for MAP-06);
  - two warning lamps;
  - cones in front;
  - one large ROAD CLOSED board, about 6 m wide, tilted back 30-40 degrees, facing the car. It is the only text on a sign.
- Exits are not in `graph`, `roads_px` or any route. Keep them that way: no AI, traffic, suspect, checkpoint or closure may use them.
- On two maps the start grid behind a sprint start lies where an exit continues (Mountain Pass top end, Coastal north). Check that all cars spawn clear of the barrier.

## Changes these two keys need in existing code

1. **Terrain.** Add the whole exit line, including the part behind the barrier, to the paths given to `terrain.flatten_under()` ([track.gd:122](../../scripts/track.gd#L122)). The map checker assumes this.
2. **Edge walls.** `wall_at()` ([track.gd:203](../../scripts/track.gd#L203)) treats ground more than 2.5 m past a road edge as a wall on Mountain Pass, Coastal and Closed Circuit. Lots and the open part of exits must be free.
3. **Guardrails.** `_guardrails()` must leave a gap at each lot entrance and exit mouth, and no invisible wall there.
4. **Respawn and road distance.** A car on a lot or an open exit must not count as off track.
5. **Trees, lamps and props.** Add lots, exits and placements to the blocked mask (`map_builder.gd` `_make_blocked_mask()`) and to prop placement.

The minimap PNGs already show lots and exits.

## `building_yaw`

One angle per `buildings_px` entry, on Mountain Pass (empty), Suburban, City and Coastal.

- `buildings_px` stays `[x, y, w, h, floors]`. It is the footprint before turning, snapped to the nearest axis: the long side is the larger of `w` and `h`.
- Centre the model on `(x + w/2, y + h/2)`. Its width (local x, along the street) is `max(w, h)` and its depth is `min(w, h)`. Turn it by the yaw.
- Today `_build_buildings()` picks 0 or 90 degrees from the footprint shape. Use `building_yaw` instead when the map has it.
- `stamp_buildings()` and the tree mask still use the unturned rectangle. The collision box of an angled building will not match its model until they use the turned footprint.

## `ground_px`

`[{type, px: [[x, y], ...]}]`, flat colour or material on the terrain, drawn under roads, lots and buildings. No collision.

Types in use: `plaza`, `park`, `parking`, `field_a`, `field_b`, `dirt_path`, `rock`, `forest_floor`, `sand`, `paddock`.

- `dirt_path` is decoration. It is not a road.
- `parking` is only a ground colour. The drivable lots are in `parking_lots`.
- The `plaza` areas on Closed Circuit are spectator banks. The raised ground is already in the height map.

## `forest_px`

`[{biome, density_per_km2, px}]`. Scatter trees of that biome inside the polygon at that density, in addition to the map-wide `trees`. Biomes in use: `pine`, `suburb`, `street`, `palm`, `sparse`.

## `placements`

`[{kit, px, yaw, scale}]`. Place the named model at `px`, on the terrain, turned by `yaw`.

The models do not exist yet (part E was skipped). Skip a missing kit without an error until they do.

| Map | Kits |
|---|---|
| Mountain Pass | `Tea_House`, `Log_Cabin`, `Cliff_Rock_Large`, `Fallen_Log` |
| Suburban | `Shed`, `Trampoline`, `Swing_Set` |
| City | none |
| Closed Circuit | `Pit_Building`, `Control_Tower`, `Tent_Paddock`, `Sponsor_Arch_Panel` |
| Coastal | `Seafood_Shack`, `Jetty_Section`, `Fishing_Boat` (jetties and boats stand at the shore or in water) |
| Dirt Rally | `Farmhouse`, `Grain_Silo`, `Tractor`, `Stacked_Bales` |

## Road graph changes

Dead-end stubs were removed, sharp joins were widened and the City junction knot was simplified, so edge and node numbers changed. `graph`, `roads_px`, `turns_px`, `junctions`, `routes` and `new_edges` were rebuilt to match. Anything outside the map pack that stores an edge or node number must be checked.

## Known leftovers

- **Mountain Pass:** the east exit starts just south of the east bend, because the bend has no room.
- **City:** the main square is only 38 x 32 m, at px (314, 816). Buildings are capped at 420 for phones. One second lane to the bridge approach was removed, and Crosstown Run drives the other one.
- **Coastal:** the south exit barrier is 13 m past the Coastal Run finish (30 m wanted). The map border is 17 m away and a longer exit needs a sharp turn.
- **Coastal and Dirt Rally:** hills were cut and filled to meet the slope limit. The Dirt Rally road height range went from 49 m to 32 m.

## Checking

`python tools/check_map_pack.py` checks `model-sources/maps/staged/` against `model-sources/maps/backup/`. Its slope, cliff and camera checks imitate `flatten_under()`. If that function changes, run the checker again and update its copy.
