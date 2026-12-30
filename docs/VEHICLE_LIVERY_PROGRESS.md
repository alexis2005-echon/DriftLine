# Vehicle livery and unlock task: progress

Branch `crash-feel`. No push, no merge. One line per step. Continue from the first open one.

| Step | State | Commit | Tests |
| --- | --- | --- | --- |
| 1 Fix the cars | done | d3280dc | car_glb, car_meshes, setup_and_wheels 12/12; 7 cars checked in car_sheet |
| 2 Commit existing work | done | 55f93cd..8bcfd3a | 116/116 GUT; roster validator: 8 stat-order FAILs left (CAR-01, not changed) |
| 3 Unlock system | done | (this commit) | 167/167 GUT (unlocks, shop, parts, kits, tour and more); no rule loosened |
| 4 Liveries | open | | |
| 5 Finish visual rework | open | | |
| 6 Thumbnails and check | open | | |

## Decisions

- Step 1 edits files that are still uncommitted, so they land in the step 2 vehicles commit.

- `.blend1` and `__pycache__` left out of commits and added to .gitignore. Tracked ones stay modified on disk.
- `new_sounds/` (76 MB) committed with docs and sounds. Not pushed.
- Roster validator now skips badge and name triangles, as test_car_glb does. CAR-01 top speed and 0-100 order failures need stat changes, which this task forbids.

- Step 3: a pink-slip car keeps Sport parts open at once, level and story both, so that reward is not reduced.
- Step 3: "owned stays open" is per item: a saved Pro engine opens Pro engines only, not all Pro parts.
- Step 3: locked decal tiles read "Locked"; the full requirement shows under the tray after a tap. Small tiles cannot hold it at the largest text size.

## Extra ideas (not built)
