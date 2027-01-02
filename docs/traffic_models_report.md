# Traffic models

17 models in `assets/models/traffic/`, rebuilt from scratch on 2027-01-02. `traf_pickup` is new (double cab, real Hilux-class size, no badges).

## How they are made
- `tools/blender/vehicles/traffic_specs.py`: the shapes, measured in metres off `_source_packs/traffic-rework-model/`. Change a car here.
- `tools/blender/vehicles/traffic_body.py`: the builder. One closed body shell per vehicle; lamps, grilles, windows, door gaps and wheel arches are cut into it.
- `tools/blender/vehicles/build_traffic_models.py [kind ...]`: trucks' loads, bus and forklift parts, wheels, export. Needs `pip install bpy`.
- `tools/blender/vehicles/render_traffic_previews.py out.png [kind ...]`: contact sheet.
- `tools/gen_traffic_decals.py`: damage decal atlases and `data/traffic_decals.json`; run it after a size change.

## Contract with the game
Metres, origin on the ground between the axles, -Z forward. Nodes `Body` (7 damage blend shapes), `Glass`, `WheelFL/FR/RL/RR`, `HeadLamp_L/R`,
`TailLamp_L/R`. Materials `Traf_Paint` (tinted by the game), `Traf_Glass`, `Traf_Trim`, `Traf_Metal`; the forklift's crates use `Traf_Wood`.

| Kind | Length x width x height (m) | Triangles | Extra nodes |
| :--- | :---: | :---: | :--- |
| `traf_hatchA` | 3.98 x 1.70 x 1.42 | 2829 |  |
| `traf_hatchB` | 4.05 x 1.69 x 1.48 | 2819 |  |
| `traf_sedanA` | 4.54 x 1.74 x 1.46 | 2840 |  |
| `traf_sedanB` | 4.63 x 1.78 x 1.44 | 2901 |  |
| `traf_sedanC` | 4.56 x 1.76 x 1.48 | 2803 |  |
| `traf_sedanD` | 4.64 x 1.82 x 1.41 | 2899 |  |
| `traf_suvA` | 4.61 x 1.86 x 1.67 | 3112 |  |
| `traf_suvB` | 5.15 x 2.00 x 1.95 | 3102 |  |
| `traf_pickup` | 5.33 x 1.85 x 1.81 | 2909 |  |
| `traf_vanA` | 5.64 x 2.00 x 2.12 | 2874 |  |
| `traf_vanB` | 5.20 x 1.88 x 2.27 | 2921 |  |
| `traf_cargoVan` | 4.43 x 1.69 x 2.19 | 2570 |  |
| `traf_truckA` | 5.64 x 2.04 x 2.89 | 2900 |  |
| `traf_truckB` | 5.60 x 2.04 x 2.08 | 4653 | `MountedSedan` |
| `traf_container_truck` | 6.09 x 2.44 x 2.95 | 3094 | `Load` (container, hideable) |
| `traf_bus` | 10.14 x 2.49 x 3.05 | 2900 |  |
| `traf_forklift` | 3.45 x 1.15 x 2.14 | 2584 | `MastForks`, `Load` (pallet and five crates) |

Length is without the door mirrors.

## Notes
- The sheets of hatchA (height includes the aerial), cargoVan, trucks and bus do not match their printed sizes exactly; widths and lengths follow the print, proportions follow the drawing.
- `traf_container_truck` has no sheet: truckA's cab with a longer frame and a ribbed container.
- The old kind `pickup` now loads `traf_pickup`; the player's Hauler keeps its own model.
- The models before this rebuild are in `_source_packs/backup_traffic_before_remodel.zip`.
