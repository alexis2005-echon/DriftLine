# Tier B car remodel: progress

Status (2027-01-02): all 19 cars are modelled (30-43 and 228-232). GLBs of 30-43 and their baked kits are in the project together.
228-232 are modelled but not in the game yet: their data is in docs/new_cars_B.json for the merge session.
Modelled is not the same as done: see the next list.

## NEEDS ANOTHER LOOK
The aim is 3 cm. Cars whose body outline is still over it, and views that no photo or sheet could confirm:

| Id | Why |
|---|---|
| 41 Lawine | No sheet of the estate exists here (the sheet is the older sedan), so nothing was measured. Shape is by eye from one front photo. Roof and tail NOT CHECKED |
| 35 Hooligan | Side 5.0 cm. No top, front or rear sheet. REAR NOT CHECKED |
| 34 Shinku | Front 6.4 cm at the roof edge. REAR NOT CHECKED |
| 38 Sturm | Side 6.7 cm: the sheet is the standard car, the photo the track version |
| 42 Rennwolf | About 6 cm wider each side than the sheet on purpose (race version). One long lamp instead of four round eyes, as on the photo |
| 228-232 | FACE NOT CHECKED against a photo: no photo could be opened. Lamps and tail follow the sheets only |
| 231 Stiletto | Also REAR NOT CHECKED (no rear sheet). Front 7.8 cm, side 5.6 cm |
| 230 Hakobune | Side 10.0 cm: the sheet's roof rails stand higher than the model's low ones |
| 229 Grauwolf | Front 7.2 cm, side 5.6 cm (the sheet's ground line leans by about 3 cm) |
| 39 Regalia | Front 5.6 cm, top 7.2 cm |
| 40 Gharial | Top 6.7 cm at the front corner. Head lamps look slightly small and low |
| 37 Enforcer | Side 5.6 cm, rear 5.0 cm |
| 33 Tsurugi | Side 5.0 cm at the wing foot |
| 30, 31, 32, 36, 43 | 3 to 6 cm in at least one view (table) |

## Largest gap in cm per view
As compare_views.py prints it (not the mean). "Body" = largest one left without wing edges and the very tip of nose and tail, where
a shift of 1-2 cm along the car reads as a big difference in height.

| Id | Car | Triangles | Side | Top | Front | Rear | Checks failed | Wing |
|---|---|---|---|---|---|---|---|---|
| 30 | Ryujin | 2389 | 12.2 nose tip, body 4.4 | 3.1 | 2.8 | 3.6 | 1 | kept, new supports |
| 31 | Kensei | 2214 | 3.9 | 5.3 | 4.2 | 5.8 | 1 | none |
| 32 | Kaminari | 2346 | 20.6 wing, 12.8 nose tip, body 3.3 | 4.7 | 3.9 | 5.0 | 1 | kept, new supports |
| 33 | Tsurugi | 2275 | 20.6 wing, body 5.0 | 2.5 | 3.9 | 4.4 | 1 | kept, new supports |
| 34 | Shinku | 2022 | 9.4 tail lip, body 2.2 | 4.7 | 6.4 | no sheet | 1, 6 (rear unseen) | none |
| 35 | Hooligan | 2378 | 17.2 tail edge, body 5.0 | no sheet | no sheet | no sheet | 1, 6 (rear unseen) | kept, side supports |
| 36 | Brawler | 2275 | 9.4 nose tip, body 3.9 | 27.8 last cm of the tail, body 5.3 | 2.2 | 2.2 | 1 | low spoiler on supports |
| 37 | Enforcer | 2028 | 15.6 tail end, body 5.6 | 13.6 tail end | 3.3 | 5.0 | 1 | none |
| 38 | Sturm | 2392 | 28.3 wing, body 6.7 | 15.3 tail end, body 3.1 | 10.6 roof corner | 9.4 roof corner | 1 | kept: on the photo, not on the sheet |
| 39 | Regalia | 2154 | 25.0 tail end, body 2.8 | 7.2 | 11.4 roof edge, 5.6 | 2.8 | 1 | none |
| 40 | Gharial | 2266 | 6.7 tail edge, body 3.3 | 7.5 mirror, 6.7 corner | 3.3 | 4.4 | 1 | none |
| 41 | Lawine | 2318 | not measured | - | - | - | 1 and 6 unproven | none |
| 42 | Rennwolf | 2352 | 28.3 wing, body 7.8 | 27.8 wing, about 6 wider | about 6 wider | about 6 wider | 1, on purpose | kept, race wing |
| 43 | Seraph | 2304 | 3.9 | 3.3 | 23.3 roof row, 4.4 | 19.4 roof row, 3.9 | 1 | none |
| 228 | Kaiju | 2164 | 20.0 wing, body 3.9 | 5.3 | 5.0 | 5.8 | 1, 6 (no photo) | yes, as on the sheet |
| 229 | Grauwolf | 2272 | 34.4 tail end, 17.2 nose tip, body 5.6 | 3.3 | 7.2 | 2.8 | 1, 6 (no photo) | none |
| 230 | Hakobune | 2278 | 10.0 roof rails | 4.4 | 4.2 | 4.2 | 1, 6 (no photo) | roof spoiler, as on the sheet |
| 231 | Stiletto | 2170 | 17.2 wing foot, 7.2 nose, body 5.6 | 4.4 | 10.3 roof row, 7.8 | no sheet | 1, 6 (no photo) | yes, as on the sheet |
| 232 | Gorgon | 2297 | 3.9 | 9.7 tail corners | 13.6 roof row, 3.6 | 5.3 | 1, 6 (no photo) | small blade, as on the sheet |

Left out of the numbers (skip in views_B.json): mirrors, antennas, 31's trunk spoiler, the top rows of the roof, 32's wing ends.
Underside, rear corner, lamps, side windows, wheels and triangle count were looked at on a render of every car and pass.

## Compromises
- 30, 32: one exhaust on the real car, two here (parts are mirrored).
- 31: the sheet has a small trunk spoiler, the photo's car shows none: left off.
- 33: the sheet has four round eyes, the photo long flat lamps: the photo decides.
- 34: hardtop on. Rear lamps: outline from the side view, inside by general knowledge.
- 35: the side drawing stretches the wheelbase to 2.75 m (real 2.64). Model follows the drawing. Width from the real width and the photo.
- 32, 36, 228: lower lip, and 32's rear fins, raised 2-3 cm after the kit check. The widebody kit takes the car's lowest point as its
  floor, so a deep lip left the flare feet hanging under the body.
- 41: roof rails are low (they sit on the roof); the builder's own rails cost 192 triangles.
- 231: pop-up lamps are separate Popup nodes, flush when closed.

## Kits and tests (run in a private copy, Godot 4.8)
- gen_kits.gd ids=30-43: 0 problems, 43 kits baked (42_gtr_widebody included). kits.json was not touched.
- ROW TO CHANGE in the table: 35. Its wing sits 0.53 m ahead of the tail, as on the real car; KitHull looks only in the last 0.45 m, so
  gen_kits logs "no factory wing found" twice. The kits fit without that extra part. New row: new_cars_B.json, existing_table_rows_to_change.
- test_car_glb 6/6, test_car_meshes 1/1, test_headlights 12/12, test_car_damage 8/8.
- NOT run: test_kits and the rest of the suite.
- The five new table rows were baked in the private copy as a trial: 15 of 15 fit. Those kits are not copied; the merge session bakes them.

## Photos
Only the local ones could be viewed. Web photo pages were found, but the pictures would not load here:
- 34: https://www.ebay.com/motors/blog/the-honda-s2000-adds-flair-to-the-classic-roadster (rear photo of the right version)
- 35: https://www.evo.co.uk/ford/focus-rs/20424/ford-focus-rs-mk2-2009-2011-review-specs-and-buying-guide-pictures (rear, rear quarter)
- 228-232: no page could be opened, so there is no link to log.

## Views (views_B.json, all 19 cars)
- 36: compare/36_top.png is the sheet's top view turned and widened (it was 6% too narrow), with a gap in the outline closed by hand.
- 37: compare/37_top.png is its top view with the width corrected.
- 38: ground lines set by hand. 39: uses 39_1.gif (on 39_2 wheelbase and length do not agree). 41: overlay only.
- 42: the sheet is the road version, 1.78 m wide. 231: top view comes from 231_2.gif.

## Good to know
- extra_B.py: flush_tail, front_lamp, seam, uprights (wing supports), flat_handles, pipes, bar, floor_strips, low_rails,
  fix_side_window_spike.
- Jagged lamp corners: end the rear outline at the corner's x and the wrap at the corner's y. Read both from Skin.rings[-1].
- Glass and extra stations must end ahead of the rear corner, or the skin folds (41, 43).
- Patches find no skin over a scoop(): use bar() for grille bars.
- Keep the lowest part of the car (lip, fins) within about 1.5 cm of the sill, or the widebody flares fail the kit check.
- A changed car needs its kits baked again: copy GLB and kits back together.

## Left for the merge session
Put docs/new_cars_B.json into data/ and tools/, change row 35, bake the kits of 228-232, record the commentary lines, run
tools/rate_cars.py (the five ratings are estimates), then the full suite. Look at the cars in the list at the top.
