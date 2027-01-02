# Car remodel: Tier D progress

All 19 cars are modelled: 8 existing (7-14) and 11 new (209-219). New-car data waits in docs/new_cars_D.json. 70 was left alone.

## Done
Mean outline gap in cm, largest in brackets. Mirrors, raised lamps, the last roof rows and broken tyres on the sheets are left out (`skip` in views_D.json).

| Id | Car | Tris | Side | Top | Front | Rear | Notes and compromises |
|---|---|---|---|---|---|---|---|
| 7 | Tenjin | 2399 | 1.3 (5.0) | 1.4 (16.9) | 1.0 (17.5) | 0.6 (10.0) | Sheet drawn 4.14 m long, real 4.17. Flying buttresses with a sunken, louvred engine cover. Arched tail wing added |
| 8 | Hayate | 2005 | 0.7 (8.3) | 1.7 (11.9) | 1.1 (6.7) | 1.5 (3.9) | Hatch foot has no ring of its own (too close to the tail); glass edge slightly soft |
| 9 | Kaiten | 2321 | 1.0 (5.0) | 2.7 (9.4) | 2.9 (13.6) | 1.8 (9.4) | Front view of the sheet is 6% lower than its side view: front gap is the sheet's |
| 10 | Touge | 2136 | 0.7 (6.1) | 0.7 (3.9) | 1.7 (5.0) | 2.6 (17.5) | Black body hides most trim; hatch lip modelled |
| 11 | Outlaw | 2072 | 0.7 (3.3) | 3.4 (42.5) | 2.0 (20.0) | 4.4 (54.7) | Top view comes from another sheet and disagrees at both bumpers; hidden lamps behind the dark grille |
| 12 | Magnate | 2199 | 5.1 (10.0) | - | 1.2 (4.2) | 1.2 (3.1) | Blurred sheet, drawn 4% too tall: scaled to the real 1.49 m, which is most of the side gap. No top view: plan by eye |
| 13 | Baronet | 2220 | 0.6 (9.4) | 0.7 (5.0) | 0.5 (2.8) | 0.6 (2.5) | Star and mirrors left off |
| 14 | Falke | 2374 | 0.5 (3.9) | 0.7 (12.2) | 0.9 (5.0) | 0.9 (3.6) | Power dome not raised; best match of the tier with 213 |
| 209 | Ryusei | 2356 | 0.8 (24.4) | 3.5 (16.7) | 1.9 (7.8) | 1.4 (6.7) | Small sheet with a watermark at the rear |
| 210 | Karasu | 2210 | 3.4 (5.6) | - | - | - | WEAKEST. The sheet is a tuned car with one side view only: kit and big wing left off, front, rear and plan from the 5-view sheet |
| 211 | Sperber | 2185 | 0.7 (5.0) | 1.1 (8.1) | 1.3 (4.4) | 1.6 (5.6) | Box arches follow the plan, no separate lip |
| 212 | Epoch | 2098 | 0.5 (10.6) | 1.6 (5.6) | 2.7 (19.2) | 3.7 (26.1) | Side and top are the prototype sheet, front and rear the 1981 sheet: they disagree above the belt |
| 213 | Tatsumaki | 2284 | 0.6 (2.2) | 0.4 (4.2) | 1.1 (9.2) | 0.8 (1.9) | Glass roof panels as dark patches |
| 214 | Uzumaki | 2244 | 1.1 (7.2) | 2.7 (13.6) | 1.8 (15.6) | 6.1 (23.1) | Redone 2 Jan after review: the second sheet was 4% too short. Now the first sheet's side and top, face and fender vents of the 2004 car |
| 215 | Bussard | 2257 | 0.5 (2.2) | 6.4 (10.0) | 0.7 (5.0) | 0.8 (9.7) | Plan drawn 9 cm wider than the car's own front view: narrowed to the real 1.735 m, which is the top gap |
| 216 | Habicht | 2354 | 0.6 (2.8) | 0.9 (8.6) | 1.2 (2.8) | 2.3 (3.6) | Redone 2 Jan: twin round pop-ups, smoked lower strip with one small lamp |
| 217 | Bandolero | 2220 | - | 2.0 (5.0) | 2.2 (10.8) | 3.0 (17.5) | 1977 side view is a drawing full of measures, overlay only; front, rear and top of 1978. No bird on the hood (it is a real badge), gold pin lines instead |
| 218 | Bootlegger | 2270 | 0.8 (3.9) | 1.7 (4.4) | 5.1 (23.1) | 5.7 (21.9) | Stock 1969 sheet; face and tail of 1970. Front and rear views are 8% lower than the side view. Rear window sunk between the buttresses |
| 219 | Whirlwind | 2378 | 1.8 (15.0) | 2.3 (14.2) | 1.8 (10.8) | 3.7 (12.8) | Front and rear views 8-10% lower than the side view. Open bed with a flat floor |

## Wings
- 7: arched factory wing added. Its kit row must change: see `existing_table_rows_to_change` in docs/new_cars_D.json.
- 8 roof lip and 10 hatch lip are lips only, rows unchanged.
- New cars with a wing: 209, 210, 211. Lips or ducktails: 213, 214, 215 (rubber), 217.

## Floor (2 Jan)
- skin_builder.py already had the fix from another session, so it was not edited here. All 19 cars were rebuilt with it.
- On cars with an extra body ring between wheel and bumper that fix leaves a strip open beside the wheel (up to 15 cm on 217). extra_D.py `floor_strips()` closes it. OTHER TIERS: cars whose SPEC has a station outside the wheel arches need the same.
- Left as asked: the flat floor between the arches sits 1 cm above the sill edge, a hairline from very low angles.

## Rear lights (2 Jan)
- All 19 use `flush_tail()` in extra_D.py. Wrapped round the corner: 7, 8, 9, 12, 13, 14, 209, 210, 211, 214, 215, 216, 219. Not wrapped: 10, 11, 212, 213, 217, 218.

## Checks
Run in a private copy, 2 Jan, on the final models:
- import: exit 0
- gen_kits ids=7-14 with the project's present table: 24 kits, 0 problems, copied back to assets/kits
- test_car_glb 6/6, test_car_meshes 1/1, test_headlights 12/12, test_car_damage 8/8
- With new_cars_D.json merged into the private copy only: 274 kits, 0 problems; test_car_glb, test_headlights and test_car_damage cover the new cars too; test_kits 9/9. On the models before the floor and light changes: test_liveries 10/10, test_cockpits 4/4, test_makers 5/5, test_save_roster 8/8
- Not finished: test_car_rating ran out of time in the small test machine. Not run: test_decals, test_decals_everywhere, test_unlocks

## Left for the merge session
- Merge docs/new_cars_D.json. Its prices, stats, names, liveries and kit rows were tried in a private copy of the project.
- performance_rating of 209-219 is an estimate (all below Falke's 260): measure the pace.
- Commentary clips car_209 to car_219, thumbnails, trophies own_69, export_net_data.

## Good to know
- extra_D.py: panes() side windows by outline, doors(), lens(), projector() (a lamp where only the projector shines), popup_rounds(), well() (a sunken floor: pickup bed, engine cover, buttress window), hood_bulge(), band(), flush_tail(), floor_strips().
- A body ring closer to the nose or tail than the corner's sweep plus lean folds the skin and opens a hole beside the lamps.
