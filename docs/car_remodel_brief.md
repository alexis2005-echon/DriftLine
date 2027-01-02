# Car remodel: rules for six sessions side by side

One session per tier, then one merge session. Where this part and the brief below differ, this part wins.

| Tier | Existing | Police | New cars to model |
|---|---|---|---|
| F | 1-6 | | 201-208 |
| D | 7-14 | leave 70 | 209-219 |
| C | 15-29 | leave 71 | 220-227 |
| B | 30-43 | leave 72 | 228-232 |
| A | 44-52 | 73 after 51 | 234-239, 241, 242 |
| S | 53-69 (64, 66, 67, 68, 57 first) | 74 after 66 | 243-246 |

233, 240, 247, 248, 249 and 250 are finished.

## A tier session writes only
- tools/blender/cars/NN_name.py and assets/cars/Tier_X/NN_Name.glb of its own cars
- tools/blender/cars/extra_<tier>.py for any helper that skin_builder.py lacks
- docs/car_references/views_<tier>.json (compare_views.py reads every views*.json), and compare/ images of its own cars
- docs/car_remodel_progress_<tier>.md: cars done, largest gap of each, compromises, wings added or removed, what is next
- docs/new_cars_<tier>.json: for each new car, all that step 3 needs (cars.json entry, body base, cockpit row, gen_kits TABLE
  line with three kit names, livery, real name). Values only, merged by nobody yet
- assets/kits of its own EXISTING cars, through gen_kits.gd -- ids=...

It never edits skin_builder.py, car_builder.py, compare_views.py, anything in data/, scripts/ or tests/, tools/gen_*.gd, or
another tier's files. Checks: import, gen_kits with ids, then only test_car_glb, test_car_meshes, test_headlights and
test_car_damage. Imports and tests run in a private copy of the project; only the files listed above are copied back.

## The merge session, after all six
Integrates every docs/new_cars_<tier>.json (step 3), checks names, kit names, liveries and prices against each other, fixes the
TABLE rows of cars whose wing changed, bakes all kits, runs the 13 tests, then does "AT THE VERY END".

---

# The brief

DriftLine cars: (A) remodel the 69 existing roster cars to closely match the real cars, and (B) create and fully integrate the 50 new cars in the table below. References: docs/car_references/index.html. Start right away; no plan review. If docs/car_remodel_progress.md exists, read it first and resume from there.

REFERENCES
- In index.html each car is an <article> with blueprint images (front / rear / side / top), a <p class="note">, and for existing cars "In game: <b>Name</b> #id". Parse the HTML; don't open it in a browser.
- Blueprints are hotlinked. Download each car's sheets once to docs/car_references/blueprints/<id>_<n>.<ext>. If downloads fail, stop and tell me; never model from memory.
- Existing cars also have a real photo: the left half of _source_packs/move-out/docs/irl-and-driftline-vehicles/<id>_<Name>.png. Ignore the right half (an old model). Blueprint = shape; photo = surface depth, details and the tie-breaker.
- Some new cars have a local 5-view sheet in Tier_F/ or Tier_D/. Those look AI-generated: use them for colour and detail, and the blueprint for shape.
- Read every note. Sheets of another year or version: 1, 2, 18, 36, 41, 49, 50, 53, 54, 56, 59, 60, 221, 226, 244. Missing views: top 6, 12, 22, 24; all but side 25, 26, 29, 35; rear 34, 45, 231; front 47. Photo only: 61. Link only: 69, 233, 240, 247, 248, 249, 250. 203 has only its 5-view sheet and a link. For these, use the photo or link, or find real photos of that exact car online.
- Real names, logos and badges never appear in the game or in any shipped file. Put the real names of new cars only in tools/car_design_reference.json.

HOW CARS ARE BUILT
- One script per car, tools/blender/cars/NN_name.py, on top of skin_builder.py, exporting assets/cars/Tier_X/NN_Name.glb. Edit scripts, never GLBs. Read skin_builder.py, then 20_cuneo.py and 41_lawine.py as examples.
- Needs Python 3.13 and `pip install bpy==5.3.1`. Run a car script directly to build it.
- shape() sets proportions in metres; dress(k) adds lamps, grilles, vents, wings and pop-ups. Front is -Y.
- Extend skin_builder.py where real shapes need it: recessed side scoops, sculpted doors, rounder arches, buttresses, a wraparound windscreen, a pickup bed (219). Flat black patches are not enough for big openings. Existing cars must keep building.

STEP 1: COMPARISON TOOL
Write tools/blender/cars/compare_views.py <id>: render the GLB orthographically (front, rear, left, top), scale each blueprint view to it by wheel centres (side) or overall width/length (others), and save ONE sheet per car to docs/car_references/compare/ with blueprint, model and outline overlay per view, plus the photo beside a 3/4 render. Print the biggest outline gaps in cm. Sheet layouts and side-view direction vary, so check them.

STEP 2: TIER BY TIER
First remodel 64, 66, 67, 68, 57 (weakest now). Then for tiers S, A, B, C, D, F in that order: remodel the tier's existing cars, model its new cars, integrate the new cars (step 3), then run the tier checks (step 4). The game must work after every tier.
Per car:
1. Proportions first: roofline, glass angles, hood and deck height, belt line, overhangs, wheel size and position, cabin width against body.
2. Then identity: outline and position of lamps, grille, intakes, side openings, windows, pillars and wheel style, on front, rear AND sides.
3. Build, compare, correct. At most 3 rounds per car.
Done: outlines within about 3 cm where a correct view exists, and recognisable from each view without its name. If one can't get there, log why and move on.

Model rules:
- At most 2400 triangles per car including wheels (entry-level phones).
- Smooth roof without facets; full-size rear windows on coupes.
- A spoiler only if the real version has one.
- Working pop-ups (k.popup), flush when closed: 7, 9, 10, 17, 20, 24, 46 and new 209, 215, 216, 231, 237, 238, 239.
- Roof rails on 26 and 41 sit on the roof.
- Same node, material and wheel names as existing cars. Damage dents, paint, liveries and headlights depend on them.
- Police cars: 73 follows 51's new shape and 74 follows 66's, keeping their police look. Leave 70, 71, 72.

NEW CARS (id | real car | game name | maker | category)
IDs start at 201 because special vehicles already use 101 and up.
Tier F
201 | Autozam AZ-1 | Kamome | hagane | Import
202 | Honda Beat | Hibiki | hagane | Import
203 | Nissan Figaro | Anzu | asahina | Touring
204 | Datsun 510 | Tobi | asahina | Import
205 | Honda CR-X | Tsubute | hagane | Import
206 | Toyota Starlet Glanza | Kirara | asahina | Import
207 | Abarth 595 | Zanzara | valtieri | Touring
208 | Volvo 240 Turbo | Granit | halvorsen | Touring
Tier D
209 | Nissan 180SX (S13) | Ryusei | hagane | Import
210 | Toyota Chaser JZX100 | Karasu | asahina | Import
211 | BMW M3 E30 | Sperber | halvorsen | Touring
212 | DeLorean DMC-12 | Epoch | ashcombe | Touring
213 | Nissan 300ZX Z32 | Tatsumaki | hagane | Import
214 | Mazda RX-8 | Uzumaki | asahina | Import
215 | Porsche 944 Turbo | Bussard | halvorsen | Touring
216 | BMW 850CSi E31 | Habicht | halvorsen | Touring
217 | Pontiac Firebird Trans Am 1977 | Bandolero | ironfield | Powerhouse
218 | Dodge Charger R/T 1970 | Bootlegger | ironfield | Powerhouse
219 | GMC Syclone | Whirlwind | ironfield | Powerhouse
Tier C
220 | Nissan Silvia S15 | Mikazuki | hagane | Import
221 | Toyota GR86 | Hakuba | asahina | Import
222 | Honda Prelude (5th gen) | Yoake | hagane | Import
223 | Mitsubishi Evo VI | Arashi | hagane | Import
224 | Lancia Delta Integrale Evo II | Torrente | valtieri | Touring
225 | Renault Clio V6 | Farfadet | valtieri | Touring
226 | Alfa Romeo Giulia Quadrifoglio | Ardente | valtieri | Touring
227 | Lexus IS300 | Seiran | asahina | Import
Tier B
228 | Nissan Skyline GT-R R32 | Kaiju | hagane | Import
229 | BMW M5 E39 | Grauwolf | halvorsen | Touring
230 | Nissan Stagea 260RS | Hakobune | hagane | Import
231 | Lotus Esprit V8 | Stiletto | ashcombe | Touring
232 | TVR Sagaris | Gorgon | ashcombe | Powerhouse
233 | Hyundai N Vision 74 | Mirae | asahina | Electric
Tier A
234 | Toyota Supra A80 | Daimyo | asahina | Import
235 | Porsche 911 Turbo 930 | Orka | halvorsen | Touring
236 | Porsche 959 | Komet | halvorsen | Touring
237 | Ferrari F40 | Vesuvio | valtieri | Touring
238 | Ferrari Testarossa | Branchia | valtieri | Touring
239 | Lamborghini Countach LP5000 QV | Spigolo | valtieri | Touring
240 | Chevrolet Corvette C8 | Tarpon | ironfield | Powerhouse
241 | Jaguar XJ220 | Caracal | ashcombe | Touring
242 | Dodge Viper GTS 1996 | Cottonmouth | ironfield | Powerhouse
Tier S
243 | McLaren F1 | Paragon | ashcombe | Touring
244 | Pagani Zonda Cinque | Libeccio | valtieri | Touring
245 | Porsche Carrera GT | Donnerkeil | halvorsen | Touring
246 | Mercedes CLK GTR | Richter | halvorsen | Touring
247 | Aston Martin Valkyrie | Morrigan | ashcombe | Touring
248 | Rimac Nevera | Bura | halvorsen | Electric
249 | Koenigsegg Jesko Absolut | Valborg | halvorsen | Powerhouse
250 | Gordon Murray T.50 | Maelstrom | ashcombe | Touring

STEP 3: INTEGRATE EACH NEW CAR
Every new car must be a full roster car: buyable, drivable, upgradable, customisable, usable by AI rivals and in every mode that reads the roster. Grep for how an existing car (e.g. 69) is referenced, and check that nothing assumes ids are consecutive or end at 74.
- data/cars.json: full entry in the existing schema. Stats follow the category profile in specs/CAR/CAR-01.md and the already balanced numbers of that tier. Real top speed only shapes the order; keep it in the game's range. Don't rerun tools/balance_stats.py; it is run-once.
- Kings must stay the fastest car of their tier: Kitsune, Falke, Lanze, Rennwolf, Argent, Nordlys. Every new car's performance_rating stays below its King's. Don't change existing cars' stats, prices or ratings. Prices use the tier base and category multiplier, spread inside the tier's existing price range, and never above the King's car. A dearer car must beat each cheaper one of its tier in at least one stat.
- tools/gen_car_models.gd (body base and colour per id), then regenerate data/car_models.json.
- tools/gen_kits.gd: one TABLE row per car with three new, unique kit names.
- data/cockpits.json: interior, driver side and dial_max by its rule.
- data/liveries.json: one original signature livery per car with a unique name and design. Unlock level and story event must rise with price inside the tier, so re-spread the tier's rules where needed; the dearest car keeps "king:<tier>".
- tools/gen_commentary.py: add each car's "Today's machine is the ..." line and generate only the missing clips. If the voice environment isn't installed, make a missing clip skip silently and list it for me.
- tools/car_design_reference.json: real name, modelers only.
- Engine sound, handling, damage, decals, trunk name, thumbnails, garage filters, car shop, collection counts and trophies: confirm they pick the new cars up, and fix any that don't.
- Old saves must load unchanged, with the new cars simply not owned. Story events, King cars and pink slips stay as they are.
- Garage and shop lists must stay smooth with 124 cars on a weak phone: load only visible models and thumbnails.
- Tests that hardcode 74, 80, 223 or range(1, 75): derive the numbers from the roster instead (test_car_glb, test_cockpits, test_kits, test_liveries, test_makers, test_save_roster).

STEP 4: AFTER EACH TIER
Godot: C:\Users\User\Desktop\Godot_v4.8-stable_win64.exe, from the project folder.
1. --headless --path . --import
2. Body kits: --headless --path . -s tools/gen_kits.gd -- ids=64,66 for remodelled cars only. When the table changed or cars were added, run it once without ids so data/kits.json updates. It must report 0 problems. If a factory wing was added or removed, fix that car's TABLE row.
3. Only these tests: test_car_glb, test_car_meshes, test_kits, test_decals, test_decals_everywhere, test_liveries, test_headlights, test_car_damage, test_cockpits, test_makers, test_save_roster, test_unlocks, test_car_rating.
   Example: --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tests/test_kits.gd -gexit
   Known failure from before this work: test_car_rating, "Picador is no better than the cheaper Vanguard". No new failures allowed.
4. Update docs/car_remodel_progress.md: cars modelled, cars integrated, largest remaining gap per car, compromises, what's next.
5. Show me one contact sheet for the tier (reference beside model), then continue without waiting.

AT THE VERY END
- Measure the new cars' pace with the two car_pace.gd runs described at the top of tools/rate_cars.py and set performance_rating for the new cars only, still below each King.
- Bake thumbnails once: --path . res://tools/bake_car_thumbs.tscn (needs a window, so no --headless), then reimport.
- Run tools/export_net_data.tscn, because the online hash changes with the roster. Don't deploy the server; remind me to.

GENERAL RULES
- Another session may be editing this project. Re-read a file before editing it, make small targeted edits, and don't touch driving physics, maps, UI layout or story content beyond what is listed here.
- Keep it cheap: no browser automation, no subagents, no full test suite, no review passes, one comparison image per round.
- If the session is running low, finish and integrate the current car, update the progress file and stop cleanly.
- Don't commit to git unless I ask.
- Finish with a short summary: what changed, the weakest matches and why, missing voice clips, and what I should test on the phone.
