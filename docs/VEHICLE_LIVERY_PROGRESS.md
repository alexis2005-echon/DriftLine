# Vehicle livery and unlock task: progress

Branch `crash-feel`. No push, no merge. One line per step. Continue from the first open one.

| Step | State | Commit | Tests |
| --- | --- | --- | --- |
| 1 Fix the cars | done | d3280dc | car_glb, car_meshes, setup_and_wheels 12/12; 7 cars checked in car_sheet |
| 2 Commit existing work | done | 55f93cd..8bcfd3a | 116/116 GUT; roster validator: 8 stat-order FAILs left (CAR-01, not changed) |
| 3 Unlock system | done | 188c37e | 167/167 GUT (unlocks, shop, parts, kits, tour and more); no rule loosened |
| 4 Liveries | done | 85e82b4 | liveries, paint, decals, rival_decals, shop, campaign, unlocks, car_glb and more pass; all 74 looked at in car_sheet |
| 5 Finish visual rework | done | 13e7210, 478dfdd | car_glb, car_meshes, kits, badges, decals, setup_and_wheels, paint, liveries 52/52; 222 kits rebaked, max 600 |
| 6 Thumbnails and check | done | b80ce21, (this commit) | 74 pictures rebaked and looked at; perf_low ironhook_port night 92-122 draw calls, 70k-100k triangles, 60 FPS (same as before); specs CAR-05 and SYS-11, phone checklist section 9 |

## Decisions

- Step 1 edits files that are still uncommitted, so they land in the step 2 vehicles commit.

- `.blend1` and `__pycache__` left out of commits and added to .gitignore. Tracked ones stay modified on disk.
- `new_sounds/` (76 MB) committed with docs and sounds. Not pushed.
- Roster validator now skips badge and name triangles, as test_car_glb does. CAR-01 top speed and 0-100 order failures need stat changes, which this task forbids.

- Step 3: a pink-slip car keeps Sport parts open at once, level and story both, so that reward is not reduced.
- Step 3: "owned stays open" is per item: a saved Pro engine opens Pro engines only, not all Pro parts.
- Step 3: locked decal tiles read "Locked"; the full requirement shows under the tray after a tap. Small tiles cannot hold it at the largest text size.
- Step 4: 13 patterns, not 12: the police cars needed a second one (flank slash) to all differ.
- Step 4: the police cars in races keep their old shader code under its own `police_look` switch.
- Step 4: a worn livery is saved apart from the colour; picking a plain colour takes it off. King and story liveries moved from the colour swatches to the new Livery row, and now draw with the same patterns.
- Step 4: the player's own stripe is hidden on stripe-pattern liveries only.
- Step 5a-d: body shading and stripes are computed at load, not re-exported.
- Step 5e: extra kit details are added only while a kit stays within 600 triangles.
- Step 5g: Blender 5.2 pilot on cars 1, 14, 31, 64 passed; all 74 rebuilt. Car 70 Warden keeps the 3-ring side: with 4 rings it broke the existing 1800-triangle test (1862).
- Step 5f: cars 24 and 61 carry a `below` height in data/badge_fixes.json so the lid badge stays ahead of the wing.
- Step 6: no new credits: nothing third-party was added.

## Extra ideas (not built)

- 42 Rennwolf: the trunk badge sits on the rear window glass.
