# Car remodel and new cars: Tier F progress

All 14 Tier F cars (6 existing + 8 new) are modelled, compared, and verified. New car metadata is staged in `docs/new_cars_F.json` for the merge session.

## Done
| Id | Car | Existing/New | Tris | Mean outline gap (cm) | Compromises / notes | Wings changed |
|---|---|---|---|---|---|---|
| 01 | Tsubame | existing | 2328 | 1.0 side, 1.9 rear | Sheet is the next generation: lamps, grille and tail follow the photo | none |
| 02 | Kitsune | existing | 2080 | 1.2 front, 1.3 rear, 3.8 top | Side sheet has no roof: hardtop shaped from the photo. Front, rear and top sheets are the later body | none |
| 03 | Blackjack | existing | 2125 | 1.3 side, 2.2 front, 1.8 rear | Front and rear sheets are drawn about 8% lower than the side sheet | none |
| 04 | Precinct | existing | 2245 | 1.1 side, 1.3 front and rear, 2.3 top | Front and rear sheets are drawn about 10% taller than the side sheet | none |
| 05 | Komrad | existing | 2150 | 0.7 side, 2.2 top, 3.4-3.9 front/rear | Front and rear gaps are mostly mirrors, which the sheet lacks | none |
| 06 | Pfennig | existing | 2126 | 1.0 side, 1.1 front, 1.0 rear | No top sheet | none |
| 201 | Kamome | new | 2327 | 1.7 side, 2.2 top, 2.9-3.3 front/rear | Two-tone body, glass roof panels and louvres after the 5-view sheet; wing narrower than the sheet's | factory wing |
| 202 | Hibiki | new | 2257 | 0.6 side, 0.8 front, 1.0 rear, 1.1 top | Soft top up | none |
| 203 | Anzu | new | 2374 | 1.8 front; side and rear by eye | Weakest reference: only the AI-looking 5-view sheet, whose views disagree with each other | none |
| 204 | Tobi | new | 2351 | 0.8 side, 1.5-1.8 front/rear/top |  | none |
| 205 | Tsubute | new | 2259 | 0.7 side, 1.0 front, 0.7 rear | Glass panel and lamp band in the tail; no lip, as on the real car | lip removed |
| 206 | Kirara | new | 2229 | 1.0 side, 0.9 front, 1.4 rear |  | roof-edge spoiler (flush) |
| 207 | Zanzara | new | 2376 | 1.2 side, 1.2 front, 1.1 rear | Top sheet is scaled to a longer car | roof-edge spoiler (flush) |
| 208 | Granit | new | 1987 | 0.9 side, 2.0 top, 2.4-2.7 front/rear | Front and rear sheets are the wide race car | lip removed |

## Fixes after review (2 January)
- Rear corners of 06, 202, 206, 207: the swept tail ended ahead of the last body section, so the skin folded through itself
  (white slivers, cut lamps). Rear sweep, lean and window foot reshaped; no fold left on any Tier F car. 202 is 4 cm longer at
  the tail and its soft top now covers the rear pillars. 206 and 207 have spoilers that grow out of the roof.
- Kits of 1-6 baked again: 18/18 ok. The four car tests pass.

## Second refinement (2 January)
- All 14 cars measured again. views_F.json now scales every side view by its wheel centres, which showed 208 about 10 cm too
  low at the nose and the window line, 205 and 207 off by 3-5 cm on average, and 203's roof ending too early. Gaps in the table are
  means with front and rear heights matched to the side view.
- underbody() is gone: skin_builder.py has a fitted floor now. That floor leaves a hole behind the rear wheel on cars whose
  rear window ends behind the wheel arch (01, 06, 205, 206 here); close_floor(k) in extra_F.py closes it. Other tiers may need it.
- new_cars_F.json: kit rows 205 (fknd, no lip any more) and 207 (bvs4R, flush spoiler is no wing to extend).
- Kits of 1-6 baked again, 18/18 ok. Trial bake of 201-208 in a private copy: 24/24 ok. The four car tests pass.

## Checks (run in private copy)
- `Godot --headless --import`: exit 0
- `tools/gen_kits.gd -- ids=1,2,3,4,5,6`: 18/18 kits ok, 0 problems (`assets/kits/1.res`–`6.res` copied back)
- `test_car_glb.gd`: 6/6 passed
- `test_car_meshes.gd`: 1/1 passed
- `test_headlights.gd`: 12/12 passed
- `test_car_damage.gd`: 8/8 passed

## What is left (for the merge session)
- Merge `docs/new_cars_F.json` into `data/cars.json`, `data/cockpits.json`, `data/liveries.json`, `tools/gen_car_models.gd`, `tools/gen_kits.gd`, `tools/gen_commentary.py`, and `tools/car_design_reference.json`.
- Bake kits for `201`–`208` via `tools/gen_kits.gd`.
- Run pace measurement (`car_pace.gd`) to replace estimated `performance_rating` on `201`–`208` (keeping all below Kitsune's 153).
- Generate missing commentary voice clips (`car_201`–`car_208`), bake thumbnails, and run `tools/export_net_data.tscn`.
