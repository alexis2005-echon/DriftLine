# Car remodel and new cars: Tier C progress

## Second pass, 2 Jan 2027 (this section wins over the older one below)
All 23 cars were rebuilt from curves read off a metric grid laid over each blueprint; faces, tails and side details redrawn.
Scripts, GLBs, compare/ sheets, contact sheet, views_C.json and the kits of 15-29 are all new. 2003 to 2384 triangles.

Mean outline gap in cm (side / front / rear / top). Single worst points are mostly mirrors, aerials, dimension lines and the top roof row.
15: 2.9 / 1.7 / 1.4 / 2.9 | 16: 1.9 / 3.9 / 3.0 / 2.3 | 17: 2.2 / 1.3 / 1.8 / 1.8 | 18: 1.6 / 9.3* / 9.2* / 2.2 | 19: 7.8* / 1.5 / 2.5 / 6.2*
20: 2.5 / 3.5 / 2.9 / 1.4 | 21: 1.1 / 3.4 / 0.9 / 1.6 | 22: photos only | 23: 1.9 / 2.5 / 2.3 / 0.7 | 24: not measured | 25: side 1.5
26: side 1.6 | 27: 1.0 / 2.0 / 3.7 / 1.9 | 28: 5.4* / 4.3 / 18.5* / 2.6 | 29: side 1.0 | 220: 1.4 / 3.8 / 2.9 / 2.8
221: 1.2 / 1.5 / 1.7 / 2.3 | 222: 4.4 / 7.6* / 5.6 / 3.6 | 223: 1.5 / 3.1 / 2.6 / 2.9 | 224: 2.1 / 1.9 / 4.0 / 2.5
225: 1.9 / 2.0 / 2.4 / 1.4 | 226: front 1.3, rear 1.6 (side and top by eye) | 227: 1.3 / 1.6 / 1.5 / 1.2
(* the sheet's own outline is broken there, so the number says little)

- Kept: 20 Cuneo has fixed round lamps, no pop-ups. 17 and 24 keep working pop-ups.
- Wings: 23 Wildhorse now has its factory deck wing (blueprint and photo): TABLE row 23 must change from ftpd to ftpw (the kits
  in assets/kits were baked that way). 225's roof edge is flush, so its row in new_cars_C.json is now bkpr. 20's roof blade is lower.
- extra_C.py: fix_side_window_spike, places, one_tip, hood_scoop, hoop.
- Checks in a private copy: import, 45/45 kits without problems, test_car_glb, test_car_meshes, test_headlights, test_car_damage 27/27.
  The kits of 220-227 can only be baked after they are in the roster.
- Weakest: 22 (tiny photos, no top view), 24 (no top view, nose width by eye), 25 / 26 / 29 (side view only), 221 and 226 (sheets of
  another version; faces not checked against a photo), 28 (side window ends too early).
- Next: nothing left in this tier; the merge session takes over.

---

# First pass (older; its gaps, triangle counts and car notes no longer apply)

## Done (Existing 15-29 + New 220-227)
| Id | Car | Tris | Largest outline gap per view (cm) | Compromises / notes | Wings changed | Photos used |
|---|---|---|---|---|---|---|
| 15 | Shiden | 2270 | side 27.8 (rear tip), front 38.9 (roof edge), rear 81.1 (ground edge), top 14.4 (mirror) | Swept EK9 hatch, recessed upper/lower grilles with `scoop()`, tilted Type R roof spoiler, `fix_side_window_spike()` | none (kept roof spoiler) | `15_Shiden.png` |
| 16 | Hokuto | 2334 | side 24.4 (wing), front 78.6 (ground edge), rear 51.1 (wing/roof), top 20.8 (mirror) | Blobeye STI headlights, recessed 3-piece grille & intercooler mouth, hood scoop, STI box wing with end plates | none (kept STI wing) | `16_Hokuto.png` |
| 17 | Senko | 2302 | side 23.9 (blueprint Spirit R wing), front 49.2 (roof edge), rear 88.1 (blueprint wing/scale), top 24.7 (nose tip) | Resculpted with narrow teardrop FD cabin (`cabins`/`feet`), frameless side glass, coke-bottle haunches, low sloped nose, sleek working `k.popup()`, smiling mouth & fender gill `scoop()` | none | `17_Senko.png` |
| 18 | Umbra | 2376 | side 30.0 (rear wing), front 76.1 (blueprint 1995 ground/bumper), rear 77.5 (ground/roof), top 21.7 (tail tip) | Blueprint is 1995 pre-facelift; face, recessed intercooler & fog scoops, full-width red tail bar & 2Gb hoop wing match 1999 photo | none (kept hoop wing) | `18_Umbra.png` |
| 19 | Hime | 2282 | side 22.8 (blueprint 240ZG long G-nose), front 28.9 (roof edge), rear 7.2, top 16.1 (nose) | Standard 240Z length (`4.115 m`) with sugar-scoop lamps, recessed grille `scoop()`, fender mirrors only (removed duplicate door mirrors) | none | `19_Hime.png` |
| 20 | Cuneo | 2340 | side 29.4 (nose tip), front 42.5 (roof edge), rear 41.7 (roof edge), top 33.6 (nose tip) | Fixed flush round Stratos rally headlights per user request (no pop-ups); visor windscreen, recessed lower mouth `scoop()`, roof & ducktail spoilers, engine slats | none | `20_Cuneo.png` |
| 21 | Plume | 2153 | side 7.8, front 47.2 (roof edge), rear 46.4 (blueprint diffuser line) | Side matches blueprint within 7.8 cm worst (1.3 cm mean); recessed side air intakes & smiling front mouth `scoop()`, twin hood vents, quad round taillights | none | `21_Plume.png` |
| 22 | Highball | 2214 | side 38.3 (tail tip), front 41.9 (blueprint scale), rear 34.4 (blueprint scale) | No top view; recessed twin-kidney Pontiac grilles & lower mouth `scoop()`, round fogs, twin hood nostrils, low factory wing | none (kept wing) | `22_Highball.png` |
| 23 | Wildhorse | 2098 | side 28.3 (tail tip), front 52.2 (roof edge), rear 65.3 (roof edge), top 20.6 (tail) | Shark-nose recessed honeycomb grille `scoop()` with twin round GT fogs, recessed round headlamps, 3-bar taillights on black GT deck panel, removed bogus side black patch | none | `23_Wildhorse.png` |
| 24 | Condor | 2335 | side 17.8 (rear wing tip), front 26.4 (wing), rear 11.9 | No top view; arrow nose cone, working `k.popup()` flush when closed, black vinyl roof, swept-back head-high Superbird wing aligned to blueprint | none (kept high wing) | `24_Condor.png` |
| 25 | Kanzler | 2262 | side 35.6 (rear bumper end; 1.4 mean) | Side blueprint only; pillarless glasshouse, twin-oval peanut headlamps, recessed chrome slatted grille & lower intake `scoop()` | none | `25_Kanzler.png` |
| 26 | Fjord | 2345 | side 40.0 (rear bumper end; 2.4 mean) | Side blueprint only; roof rails sit directly on the roof, Volvo slatted grille with diagonal slash, full-height vertical taillights capped cleanly at 0.955 m | none | `26_Fjord.png` |
| 27 | Orbis | 2268 | side 41.1 (tail end), front 44.7 (roof edge), rear 85.6 (ground edge), top 19.4 (tail) | Bauhaus dome coupe to printed blueprint specs (`4.041 x 1.764 x 1.346 m`), recessed Mk1 grilles `scoop()`, dual tips, trunk lip | none | `27_Orbis.png` |
| 28 | Vespera | 2304 | side 45.0 (blueprint line leak), front 53.6, rear 90.8 (line leak), top 22.5 | Narrow mid-engine cabin (`cabins`/`feet`), recessed Trilobo shield & lower whisker `scoop()`, recessed side engine scoop, single round taillights | none | `28_Vespera.png` |
| 29 | Lanze | 2272 | side 23.3 (blueprint antenna; 2.5 mean) | Side blueprint only; long-hood E89 Z4, recessed chrome twin-kidney grilles & bumper intakes `scoop()`, L-shaped taillights | none | `29_Lanze.png` |
| 220 | Mikazuki | 2302 | side 17.2 (tail/wing; 1.5 mean), front 42.2 (roof edge; 3.9 mean), rear 43.3 (roof edge; 3.7 mean), top 20.3 (tail corner; 2.3 mean) | 1999 Nissan Silvia S15 Spec-R Aero: cat-eye headlamps, slim upper grille, triple `scoop()` aero bumper intakes, wraparound taillights, 3-pillar Spec-R wing | kept 3-pillar wing per blueprint | face not checked (blueprint `220_1.gif` + web specs) |
| 221 | Hakuba | 2276 | side 32.8 (tail tip; 1.3 mean), front 42.8 (roof corner; 3.1 mean), rear 37.5 (roof corner; 2.7 mean), top 19.4 (mirror; 2.2 mean) | 2022 Toyota GR86 (blueprint `221_1.png` is 2012 BRZ for proportions): rectangular matrix `scoop()` grille, tall vertical corner air curtains, boomerang fender vent, C-bracket taillights + black garnish bar, integrated ducktail lip | added integrated GR86 ducktail lip | face not checked (blueprint `221_1.png` + web specs) |
| 222 | Yoake | 2088 | side 26.7 (dim-line bleed; 1.5 mean), front 31.7 (dim line; 4.2 mean), rear 45.6 (roof corner; 3.5 mean), top 15.6 (mirror; 3.4 mean) | 1999 Honda Prelude 5th gen BB6: tall vertical rectangular headlamps, slim `scoop()` grille, wide `scoop()` lower intake with clear bumper signals, boxy greenhouse, wide trapezoidal taillights | none | face not checked (blueprint `222_2.gif` + web specs) |
| 223 | Arashi | 2388 | side 27.8 (wing tip; 1.9 mean), front 38.3 (roof corner; 4.9 mean), rear 38.9 (roof corner; 5.1 mean), top 25.0 (mirror; 3.3 mean) | 1999 Mitsubishi Lancer Evo VI GSR: sharp headlamps, split `scoop()` upper grille, deep `scoop()` intercooler mouth, big round rally fogs in dark bumper pockets, twin center hood vent, flared 4-door sedan, triangular taillights, tall Evo VI wing | kept tall Evo VI wing per blueprint | face not checked (blueprint `223_1.gif` + web specs) |
| 224 | Torrente | 2124 | side 23.9 (spoiler tip; 1.6 mean), front 25.0 (roof edge; 3.9 mean), rear 75.3 (ground line; 6.8 mean), top 21.7 (mirror; 3.2 mean) | 1993 Lancia Delta HF Integrale Evo II: quad round headlamps in full-width dark fascia, ribbed `scoop()` grille, `scoop()` lower intake, dual hood louvers, wide box-flared fenders, tilted Evo II roof spoiler, rectangular taillights | kept tilted Evo II roof spoiler per blueprint | face not checked (blueprint `224_1.png` + web specs) |
| 225 | Farfadet | 2258 | side 10.0 (1.8 mean), front 14.7 (3.6 mean), rear 55.3 (roof edge; 4.3 mean), top 18.3 (nose/tail tip; 3.0 mean) | 2003 Renault Clio V6 Phase 2: swept triangular headlamps, twin upper grille slots, deep `scoop()` radiator intake, round fogs, massive mid-engine side `scoop()`, twin central exhausts in rear mesh diffuser, roof-edge spoiler | kept subtle roof-edge spoiler per blueprint | face not checked (blueprint `225_1.gif` downsampled to `225_ref_small.png` + web specs) |
| 226 | Ardente | 2348 | side 69.4 (dim lines; 9.6 mean), front 46.9 (roof edge; 2.7 mean), rear 59.4 (dim lines; 11.4 mean), top 55.6 (dim lines; 9.4 mean) | 2016 Alfa Romeo Giulia Quadrifoglio (blueprint `226_1.png` is standard Giulia): deep V-shaped Scudetto `scoop()` shield, aggressive twin lower `scoop()` intakes, angry headlamps, twin Quadrifoglio hood vents, side fender gill, carbon trunk lip, quad exhaust tips | added subtle carbon trunk lip per Quadrifoglio | face not checked (blueprint `226_1.png` + web specs) |
| 227 | Seiran | 2229 | side 26.7 (faint trunk line; 3.9 mean), front 72.5 (faint bumper; 10.9 mean), rear 85.3 (faint bumper; 33.4 mean), top 15.0 (mirror; 1.7 mean) | 2001 Lexus IS300 (XE10): trapezoidal chrome-framed slatted `scoop()` grille, swept multi-reflector headlamps, wide `scoop()` lower intake + round fogs, iconic clear-lens circular Altezza taillights + inner trunk round lamps | none | face not checked (blueprint `227_1.gif` + web specs) |

## Verification & Deliverables (Complete)
- **All 23 Tier C GLBs** (`15`–`29` existing + `220`–`227` new, leaving police car `71` untouched) built under 2400 triangles (range `2088`–`2388`), with `fix_side_window_spike()` and the updated `skin_builder.py` underside floor.
- **`docs/new_cars_C.json`**: Staged `cars`, `body_by_id`, `cockpits`, `gen_kits_table`, `liveries`, `commentary`, `real_names` for `220`–`227`; validated all PRs `< 29 Lanze` (365), price/stat monotonicity across Tier C Import & Touring, `dial_max`, and zero kit/livery name collisions.
- **Private-copy Godot verification**: `--import` (exit 0), `gen_kits.gd -- ids=15..29` (45/45 kits ok, 0 problems; copied back to `assets/kits/`), and GUT tests (`test_car_glb`, `test_car_meshes`, `test_headlights`, `test_car_damage`: **27/27 passed**).
- **Contact sheet**: `docs/car_references/compare/tier_C_contact_sheet.png`.
- **Needs another look / weakest matches**:
  - `220`–`227`: marked **face not checked** against direct real photos (no local photos; modelled from blueprints + web-search specs).
  - `25 Kanzler`, `26 Fjord`, `29 Lanze`: side-only blueprints (front/rear/top proportions modelled from IRL photos).
  - `17 Senko`: resculpted with narrow FD cabin and working `k.popup()` flush when closed; blueprint includes Spirit R wing and slightly wider roof curve than the bare body.
  - `20 Cuneo`: fixed flush round Stratos rally headlights per user override (no pop-ups).
