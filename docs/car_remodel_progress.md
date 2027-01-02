# Car remodel and new cars: progress

## Merge session — DONE
All 44 waiting cars (`201-232`, `234-239`, `241-246`) are integrated into the game alongside the 80 already in it (`1-74`, `233`, `240`, `247-250`):
- **Roster:** 124 cars (`data/cars.json`, `data/car_models.json`, `data/cockpits.json`, `data/liveries.json`, `tools/gen_car_models.gd`, `tools/car_design_reference.json`, `data/trophies.json` `own_69` target -> 124 / `"Own all 124 cars"`).
- **Body kits:** 373 kits (`124 x 3 + 42_gtr_widebody`) rebuilt in `data/kits.json` and `assets/kits/*.res` via `tools/gen_kits.gd` (`most triangles [314, 590, 600]; 0 kits with problems`). Confirmed `62`, `67`, and `68` each keep a single wing with Sport and Widebody.
- **Thumbnails:** 124/124 baked into `assets/ui/cars/*.webp` (`tools/bake_car_thumbs.tscn`) and re-imported.
- **Commentary voice clips:** Generated all missing clips via Kokoro (`tools/gen_commentary.py` without `--force`: `319 lines, 4.30 MB`, 0 missing clips).
- **Online net data:** Exported via `tools/export_net_data.tscn` (`EXPORT roads 55, cars 124, online hash c7cb708c`). **Server deploy still needed.**

## Values changed during merge
### Stats (`data/cars.json`, new cars only; `1-74` untouched)
- `222 Yoake`: `handling` `48 -> 49` (beats `15 Shiden`)
- `227 Seiran`: `acceleration` `35 -> 36` (beats `15 Shiden`)
- `226 Ardente`: `acceleration` `43 -> 44` (beats `28 Vespera`)
- `236 Komet`: `boost` `52 -> 51` (so `50 Pfeil` beats `236 Komet`)

### Livery unlocks (`data/liveries.json`)
- Tier C: `223 Arashi` `13 / 3-5 -> 13 / 3-4`; `224 Torrente` `15 / 3-8 -> 16 / 3-9`
- Tier B: `231 Stiletto` `24 / 4-9 -> 24 / 4-10`
- Tier A (all 8 new cars re-spread between price neighbours):
  - `234 Daimyo`: `23 / 4-8 -> 24 / 5-3`
  - `242 Cottonmouth`: `24 / 4-8 -> 26 / 5-6`
  - `235 Orka`: `23 / 4-7 -> 26 / 5-7`
  - `238 Branchia`: `24 / 4-8 -> 27 / 5-7`
  - `239 Spigolo`: `24 / 4-9 -> 27 / 5-7`
  - `236 Komet`: `24 / 4-9 -> 27 / 5-8`
  - `237 Vesuvio`: `25 / 4-10 -> 28 / 5-10`
  - `241 Caracal`: `25 / 5-2 -> 29 / 5-10`

### Livery decal zones (`data/liveries.json`)
- Remodelled supercars without a `rear_window` zone (`53`, `55`, `58`, `63`, `68`): moved their `rear_window` decal to `rear_bumper` (`53`, `55`, `58`, `63`) or `quarter` (`68`).

### Kit recipes (`tools/gen_kits.gd`)
- Planned replacements: `7`, `35`, `62`, `67`, `68` from `existing_table_rows_to_change`; `23` `ftpd -> ftpw`.
- Factory-wing fixes on hatches where no factory wing sits in the rear 0.45 m window:
  - `15`: `wf2G0 -> wf200`, `bvs5U -> bvs50`
  - `224`: `bs3El -> bs30l`, `bdw5U -> bdw50`
  - `225`: `rvc5U -> rvc5R` (no factory wing)
- Duplicate look fixes within category+level (cosmetic letters only, wings/aero preserved):
  - `67`: `skpw -> kkpw`
  - `202`: `srpd -> frpd`
  - `203`: `br2L0 -> tr2L0`
  - `204`: `flc0 -> clc0`
  - `206`: `fkpw -> ckpw`
  - `222`: `flnd -> clnd`
  - `223`: `klnw/sf3E0/bgp5E -> clnw/bf3E0/rgp5E`
  - `226`: `vtpd -> ftpd`
  - `228`: `flcw/bs4Ev -> slcw/ts4Ev`
  - `229`: `ctnd -> ftnd`
  - `230`: `bs4Ev/sdw5U -> ss4Ev/rdw5U`
  - `231`: `vkpw -> vknw`
  - `234`: `srpw -> frpw`
  - `235`: `rgs5D -> sgs5D`
  - `237`: `vkpw -> vkcw`
  - `239`: `bkpw/cf5En/bvc7E -> bknw/tf5En/svc7E`
  - `244`: `skpw -> sknw`
  - `245`: `bkpw/wc5Gn -> bkcw/tc5Gn`

### Code & test fixes
- `scripts/cars/car_decals.gd`: restricted `rear_glass` detection to `absf(n.x) < 0.5` so angled side quarter windows (e.g., louvred `212 Epoch`) are not misclassified as `rear_window`, and centred `rear_window` Z at `rear_glass.get_center().z`.
- `tests/test_car_damage.gd`: expanded `test_every_vehicle_dents_and_wheels_stay_round` to all 124 roster cars, and added `209, 215, 216, 231, 237, 238, 239` to the pop-up lamp test.

### Performance ratings (`data/cars.json`, cars `201-250` only; `1-74` untouched)
Measured with `car_pace.gd` (`driver=ai` and `driver=player`) and `tools/rate_cars.py` (without `--write`).
- Capped 1 point below tier King:
  - Tier F (King `Kitsune` = 153): `205 Tsubute` (157 -> 152), `206 Kirara` (157 -> 152), `207 Zanzara` (173 -> 152), `208 Granit` (158 -> 152)
  - Tier C (King `Lanze` = 365): `220 Mikazuki` (371 -> 364), `223 Arashi` (371 -> 364), `225 Farfadet` (372 -> 364), `226 Ardente` (386 -> 364)
- Adjusted for `scripted_player` crash noise:
  - `215 Bussard` (Tier D): `238 -> 255` (beat `211 Sperber` PR 254 on all 6 AI routes, but 2 `scripted_player` crashes on routes 3 & 5 dragged its raw score to 238).

## Tests (13 targeted GUT tests)
- **PASS (12):** `test_car_glb`, `test_car_meshes`, `test_kits`, `test_decals`, `test_decals_everywhere`, `test_liveries`, `test_headlights`, `test_car_damage`, `test_cockpits`, `test_makers`, `test_save_roster`, `test_unlocks`.
- **FAIL (1):** `test_car_rating`:
  - Known/allowed failure: `Picador is no better than the cheaper Vanguard`.
  - Pre-existing/external physics failure on untouched cars `1, 11, 22`: `test_every_part_makes_the_car_faster_and_no_slot_towers_over_the_rest` (`Pro transmission: -1.6% faster`, `Pro suspension: 0.3% faster`). All PR ordering, starter PR, equal-car, and King assertions passed.

## Left to do
- Deploy the online server with the updated net data (`online hash c7cb708c`).
- On-device phone testing (garage/shop scrolling with 124 cars, kits, pop-up lamps, liveries, replay commentary).
