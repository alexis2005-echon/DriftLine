# Traffic Models Rework Report (`traf_*`)

## Summary
Built all 16 final `traf_*.glb` traffic models from `_source_packs/traffic-rework-model/`, generated per-kind 512x512 RGBA damage decal atlases (`assets/textures/traffic/traf_*_decals.png`) and slot metadata (`data/traffic_decals.json`), wired GLB loading with one-time `push_warning` fallback into `scripts/cars/vehicle_models.gd`, added all 16 kinds to `data/traffic.json`, and retired `jeepney` across `data/`, `scripts/`, and `tools/`.

## Triangle Counts & Model Specs
All models use metres, origin on the ground at wheelbase centre, local forward `-Z`, at most 4 materials (`Traf_Paint`, `Traf_Glass`, `Traf_Trim`, `Traf_Lamp`), and standard nodes (`Body`, `Glass` where applicable, `WheelFL/FR/RL/RR`, `HeadLamp_L/R`, `TailLamp_L/R`).

| Kind | Category | Target Tris | Actual Tris | Materials | Special Nodes |
| :--- | :--- | :---: | :---: | :---: | :--- |
| `traf_hatchA` | Car | 1,200–2,000 | 1,316 | 4 | — |
| `traf_hatchB` | Car | 1,200–2,000 | 1,316 | 4 | — |
| `traf_sedanA` | Car | 1,200–2,000 | 1,296 | 4 | — |
| `traf_sedanB` | Car | 1,200–2,000 | 1,296 | 4 | — |
| `traf_sedanC` | Car | 1,200–2,000 | 1,296 | 4 | — |
| `traf_sedanD` | Car | 1,200–2,000 | 1,296 | 4 | — |
| `traf_suvA` | SUV | 1,800–2,600 | 2,188 | 4 | — |
| `traf_suvB` | SUV | 1,800–2,600 | 2,188 | 4 | — |
| `traf_vanA` | Van | 1,800–2,600 | 2,040 | 4 | — |
| `traf_vanB` | Van (Minibus) | 1,800–2,600 | 2,052 | 4 | — |
| `traf_cargoVan` | Van / Box | 1,800–2,600 | 2,454 | 4 | — |
| `traf_truckA` | Truck | 2,000–3,000 | 2,454 | 4 | — |
| `traf_truckB` | Truck (Carrier) | 2,000–3,000 | 2,502 | 4 | `MountedSedan` (separate, non-deforming) |
| `traf_bus` | Bus | 2,000–3,000 | 2,500 | 4 | `Glass` (bus windows separate, non-deforming) |
| `traf_forklift` | Utility | 1,200–2,000 | 1,668 | 3 | `MastForks` (separate, non-deforming) |
| `traf_container_truck` | Truck | 2,000–3,000 | 2,646 | 4 | `Load` (shipping container, hideable) |

## Reference Views & Missing Views
- Source folder located at `_source_packs/traffic-rework-model/` (hyphenated folder name; contained 15 five-view reference sheets: Front, Rear, Left Side, Right Side, Top, with exact dimensions).
- **Missing view / sheet:** `traf_container_truck` had no standalone sheet in `_source_packs/traffic-rework-model/`. Per spec, its cab and chassis were derived directly from `traf_truckA` (stretched slightly to 6.40 m for container framing) with a separate ribbed shipping container node named `Load`.
- All other 15 kinds had complete Front, Rear, Left, Right, and Top views.

## Damage Blend Shapes & Decal Atlases
- **Blend shapes on `Body` (all 16 kinds):**
  - `dent_front`, `dent_rear`, `dent_left`, `dent_right`, `dent_roof`, `crumple_front`, `crumple_rear`
  - Max inward displacement: 9.5% of `half_w` (dents) to 11.8% of `half_w` (crumples), keeping bumpers and panels recognizable.
  - **Non-deforming parts:** `WheelFL/FR/RL/RR`, `HeadLamp_L/R`, `TailLamp_L/R`, `Glass` (including bus windows), `MountedSedan`, `Load`, and `MastForks` (forklift mast and forks) are separate mesh nodes without shape keys.
- **Decal atlases:** 16 unbranded 512x512 RGBA PNG atlases in `assets/textures/traffic/traf_<kind>_decals.png` containing scratches, scuffs, dents with paint cracks, crushed bumper, broken headlamps/taillamps, cracked windscreen, and rust tiles on `traf_truckA` and `traf_truckB`.
- **Slot metadata:** Exported to `data/traffic_decals.json` with per-kind slot `name`, `position`, `normal`, and `size` in Godot coordinates (`-Z` forward, `+Y` up).

## `jeepney` Replacements
- `data/traffic.json`: Removed `jeepney` from `kinds` and `_comment`; replaced `jeepney` with `traf_vanB` in `sprint.maps.city`, `sprint.maps.suburban`, `pursuit.fleet.city`, and `pursuit.fleet.suburban`.
- `scripts/cars/vehicle_models.gd`: Removed the procedural `jeepney` branch and comment.
- `scripts/race/road_traffic.gd`: Extended `HEAVY_KINDS` with `traf_truckA`, `traf_truckB`, `traf_bus`, `traf_container_truck`.
- Confirmed zero remaining occurrences of `jeepney` in `data/`, `scripts/`, and `tools/`.

## Real-Name Audit (`data/`, `scripts/`, `assets/`)
- **New models & traffic files:** 0 hits for any real brand or model name in `tools/traffic_design_reference.json`.
- **Pre-existing non-traffic hits (left untouched per rules):**
  - `data/liveries.json:33` — existing player livery `#29` has `"name": "Lancer"`.
  - Generic English word matches only: `"Patrol"` (police patrol unit comments/strings/trophies) and `"Fit"` (verb `fit` in `CarFar.fit`, `dents.fit`, etc.).

## Open Issues & Next Steps
- `tests/test_traffic.gd` (pre-existing test) still references `"jeepney"` in its `KINDS` constant and checks procedural triangle counts (450–900); left untouched per instructions to only create/run `tests/test_traffic_models.gd`.
- Runtime blend-shape driving and decal projection onto traffic cars on collision can now read `body_mesh` meta and `data/traffic_decals.json` in the upcoming collision/physics rework.
