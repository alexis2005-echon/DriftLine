# DriftLine whole-car kits: plan

Status: built on 2026-12-25 (PCU-05, PCU-06, UI-21). The kits live in the Kits tab of the rebuilt Shop; livery and badge are in its Paint tab. Mockup: `docs/DRIFTLINE_Car_Kits_Mockup.html`.
Goal: replace the 7 kit slots with 3 complete kits per roster car (69 x 3 = 207). One tap fits a full kit.

## 1. Files

**Removed**
- The 28 kits in `data/kits.json`, the 7 slots, 4 families, set bonus and neon night bonus.
- In `data/style.json`: `slots`, `slot_names`, `slot_points`, `rarity_mult`, `set_bonus`, `neon_night_bonus`, `families`, `family_names`, `family_colors`.
- In code: `Style.set_info`, the `night` argument of the style functions, `KitShop.unequip(slot)`, `ShopScreen._kit_tile`, the family chips and "Reset Stock".

**Changed**

| File | Change |
|---|---|
| `data/kits.json` | 207 recipes (section 2) |
| `data/style.json` | Adds `level_points` {minimal 40, sport 80, widebody 125}. Prices become {common 0.10, rare 0.25, epic 0.50}. `xp_divisor`, `xp_cap` and `gold_divisor` stay |
| `data/quests.json` | `q_neon_1` reward becomes `"kit": "rare"`; the `kit_slot` key leaves the comment |
| `data/special_vehicles.json` | Lumen blurb loses "(kits allowed)" |
| `tools/gen_kits.gd` | Rewritten: holds the table from section 4 and writes the 207 recipes |
| `tools/car_sheet.gd` | `fam=` becomes `kit=minimal`, `sport` or `widebody` |
| `scripts/cars/kit_mesh.gd` | Rewritten: one recipe plus one hull gives one merged mesh, cached by kit id |
| `scripts/cars/car_glb.gd` | New `hull_for(car_id)` with the extra measurements. `fit_for` keeps its keys |
| `scripts/cars/car_models.gd` | `kits: Dictionary` becomes `kit: Dictionary` (empty = Stock). The kit is still a child of the body, so it rolls with it |
| `scripts/logic/kit_shop.gd` | `buy` and `equip` refuse a kit made for another car; new `unequip(car_id)`; `open_token` only draws kits of owned cars |
| `scripts/logic/style.gd` | `score` = points of the equipped level |
| `scripts/logic/quests.gd` | `_pick_kit` filters on rarity and owned cars; `kit_slot` branches go |
| `scripts/logic/profile.gd` | `equipped` becomes {car id: kit id}. `owned_kits` and `kit_tokens` stay |
| `scripts/logic/save_system.gd` | New version step (section 5) |
| `scripts/config.gd`, `scripts/game_state.gd` | `kits_for(car_id)`, `equipped_kit(car_id)`; style functions lose `night`; the price uses the kit's own car tier |
| `scripts/car_controller.gd`, `scripts/race/race_director.gd` | `kits` becomes `kit`. Special vehicles always get none (Lumen wears the active car's kits today) |
| `scripts/quests/neon_night_run.gd` | Calls `style_score` without `night` |
| `scripts/ui/shop_screen.gd` | Customize tab rebuilt as in the mockup; the preview also gets the player's paint, stripe and badge |
| `scripts/ui/room_shop.gd` | Card text "%d slots, %d families..." becomes "3 full kits for every car." |
| `tests/test_style.gd`, `test_quests.gd`, `test_car_glb.gd`, `test_parts.gd` | Kit cases updated. The dirt access test in `test_style.gd` stays as it is |
| Specs PCU-05, PCU-06, GDM-10, UI-05 | Rules rewritten to match |

**Added:** `tests/test_kits.gd`.
**Not touched:** car GLBs, Blender scripts, `scripts/cars/car_kit.gd`, paint, stripes, badges, roulette odds. Other files that contain the word "kit" (props, landmarks, lamps) are about map props.

## 2. kits.json format

One entry per kit. Lengths are metres in hull space, before the 1.15 visual scale. Every part is optional except `front`, `skirts` and `rear`. The builder reads positions from the hull, so a recipe only holds shape and size.

```json
{
  "id": "6_sport",
  "car": 6,
  "level": "sport",
  "rarity": "rare",
  "name": "Coin Flip",
  "front":  { "type": "blade", "height": 0.19, "out": 0.035, "blade": 0.075, "intake": "wide", "finish": "paint" },
  "skirts": { "type": "stepped", "height": 0.13, "out": 0.03, "rise": 0.03, "finish": "paint" },
  "rear":   { "type": "diffuser", "height": 0.24, "out": 0.04, "fins": 3, "finish": "dark" },
  "aero":   { "type": "roof", "length": 0.24, "lift": 0.03, "plates": true, "finish": "paint" },
  "vents":  null,
  "flares": null
}
```

- `id` is `<car id>_<level>`. `rarity` is tied to `level`.
- `finish` is `paint` (follows the car's paint colour) or `dark` (satin black). These are the only two materials.
- Widebody recipes fill `flares`, for example `{ "type": "angular", "out": 0.095, "band": 0.115 }`.
- `aero.type` is one of `ducktail`, `low`, `pedestal`, `swan`, `gt`, `roof`, `roof_split`, `roof_double`, `lip`, `factory_lip`, `factory_plates`, `factory_second`, or null.

## 3. Mesh builder

**Following the hull.** Each part is a strip of cross-sections (stations):
1. At each station, cast rays inward at the hull triangles to find the real surface.
2. Smooth the hits, then push them out by `out` to make the outer face.
3. Sink the inner edge 10 mm inside the hull, so there is no gap.
4. Join the stations, with extra ones at corners. A lip therefore wraps the nose, and a flare grows out of the fender and fades back into it.

**The rules**

| Problem | Rule |
|---|---|
| Floating parts | Every inner edge is anchored to a ray hit. If a ray misses, that station is dropped. Wing posts and end plates start 10 mm below the surface they stand on |
| Covered lights | Head and tail lamp boxes, plus 15 mm, are no-go zones. The bumper top is lowered to stay under them. The night lamp quads in `car_controller.gd` (y 0.47 to 0.61 in hull space) count too |
| Wheel clipping | Nothing may enter a cylinder around each axle with the radius of the wheel arch. A tyre steered to its 28 degree limit still fits inside it when seen from the side |
| Scraping the road | Bumpers and diffusers stay above a line that rises 3 degrees from the car's middle, because the body pitches up to 3 degrees. Skirts stay within 15 mm of the stock sill height |
| Livery stripe | Hood vents start outside the stripe, which is 14% of the half width |
| Badge | It lies on the rear deck, where a big ducktail would cover it. The badge moves forward by the ducktail's length |

**Extra hull measurements, in `CarGlb.hull_for`**

| Measurement | Why |
|---|---|
| Lamp boxes, head and tail | No-go zones |
| Arch radius, front and rear | Flares and wheel clearance. Measured at 1.13 x the tyre radius on the 5 mockup cars |
| Underside height at nose, sill and tail | The nose sits higher than the sill (Pfennig 0.23 against 0.15 m) |
| Side outline (top and bottom height along the car) | Lips, ducktails and roof spoilers |
| Half width along the car at 4 heights | Lips and skirts that wrap corners |
| Real end of the deck or roof | `deck_h` cannot be used for this: it returns the roof on hatches (Pfennig 1.43) and the factory wing on others (Condor 1.59) |
| Factory wing: yes or no, height, span | See question 2 |

Measured from the GLBs for the mockup cars, in metres:

| Car | Length | Width | Height | Sill height | Tyre radius | Arch radius | Axles (z) |
|---|---|---|---|---|---|---|---|
| 6 Pfennig | 4.19 | 1.76 | 1.49 | 0.15 | 0.31 | 0.35 | -1.20, 1.31 |
| 1 Tsubame | 4.34 | 1.70 | 1.46 | 0.16 | 0.30 | 0.34 | -1.34, 1.21 |
| 2 Kitsune | 4.01 | 1.72 | 1.22 | 0.14 | 0.29 | 0.33 | -1.16, 1.11 |
| 26 Fjord | 4.76 | 1.78 | 1.50 | 0.16 | 0.32 | 0.35 | -1.43, 1.24 |
| 46 Kabuto | 4.48 | 1.84 | 1.17 | 0.12 | 0.31 | 0.34 | -1.32, 1.21 |

**Triangle targets:** Minimal 160, Sport 360, Widebody 600 (hard cap). Flares take about 290 of the Widebody's 600, so its wings and bumpers must stay simple.

## 4. All 69 cars

The look uses a fixed set of phrases, and each phrase is one part type in the recipe. I checked by script that no two cars in a category share a recipe at the same level, and that all 207 names are different. **FW** = the car's GLB already has a wing or spoiler (25 cars, see question 2). I found these by measuring the models, so step 1 should confirm the list by eye.

### Tier F

| Id | Name | Tier | Body shape | Minimal | Sport | Widebody |
|---|---|---|---|---|---|---|
| 1 | Tsubame | F | Compact sedan | **Fledge**: curled lip, tapered skirts, plain valance | **Wingbeat**: twin-step splitter, stepped skirts, 2-fin diffuser, low wing | **Stormfront**: round flares, wide-mouth bumper, wide flat skirts, 4-fin diffuser, pedestal wing |
| 2 | Kitsune | F | Small roadster, hardtop | **Russet**: split lip, rounded skirts, corner valances, faint ducktail | **Foxfire**: blade splitter, raked skirts, 3-fin diffuser, pedestal wing, twin hood vents | **Ninefold**: swept-back flares, vented-corner bumper, side-blade skirts, 4-fin diffuser, big ducktail |
| 3 | Blackjack | F | 80s square coupe | **Ante**: flat lip, level skirts, plain valance | **Double Down**: shovel splitter, raked skirts, 2-fin diffuser, tall ducktail | **High Roller**: angular flares, deep one-mouth bumper, stepped skirts, 4-fin diffuser, big ducktail |
| 4 | Precinct | F | Full-size sedan | **Night Shift**: chin lip, level skirts, plain valance | **Callout**: blade splitter, stepped skirts, 3-fin diffuser, low wing | **Riot Line**: square-shouldered flares, jutting-chin bumper, wide flat skirts, 5-fin diffuser, big ducktail |
| 5 | Komrad | F | Boxy 70s sedan | **Sunday Best**: flat lip, level skirts, corner valances | **Five Year Plan**: blade splitter, raked skirts, 2-fin diffuser, tall ducktail | **Iron Harvest**: angular flares, jutting-chin bumper, stepped skirts, 4-fin diffuser, big ducktail |
| 6 | Pfennig | F | Upright hatch | **Loose Change**: flat lip, level skirts, plain valance, tiny roof lip | **Coin Flip**: blade splitter, stepped skirts, 3-fin diffuser, roof spoiler | **Jackpot**: angular flares, deep one-mouth bumper, wide flat skirts, 5-fin diffuser, two-deck roof wing |

### Tier D

| Id | Name | Tier | Body shape | Minimal | Sport | Widebody |
|---|---|---|---|---|---|---|
| 7 | Tenjin | D | Mid-engine wedge coupe | **Plum Branch**: V lip, knife-edge skirts, plain valance, faint ducktail | **Skybreak**: winglet splitter, scooped skirts, 3-fin diffuser, pedestal wing, nose vents | **Stormscroll**: round flares, triple-intake bumper, scooped skirts, 5-fin diffuser, GT wing |
| 8 | Hayate | D | 90s hatch | **Draft**: flat lip, knife-edge skirts, plain valance, tiny roof lip | **Crosswind**: twin-step splitter, stepped skirts, 2-fin diffuser, roof spoiler | **Gale Force**: angular flares, wide-mouth bumper, wide flat skirts, 4-fin diffuser, long roof wing |
| 9 | Kaiten | D | Wedge coupe, glass hatch | **First Turn**: corner lips, tapered skirts, corner valances, faint ducktail | **Full Spin**: shovel splitter, raked skirts, 3-fin diffuser, tall ducktail, twin hood vents | **Whirlpool**: swept-back flares, vented-corner bumper, wide flat skirts, 5-fin diffuser, GT wing |
| 10 | Touge | D | Light 80s hatch-coupe | **Downhill**: flat lip, level skirts, notched valance, faint ducktail | **Hairpin**: blade splitter, stepped skirts, 2-fin diffuser, tall ducktail | **Summit King**: angular flares, deep one-mouth bumper, stepped skirts, 4-fin diffuser, big ducktail |
| 11 | Outlaw | D | 60s muscle coupe | **Dusty Road**: chin lip, level skirts, plain valance, faint ducktail | **Quickdraw**: shovel splitter, raked skirts, 2-fin diffuser, tall ducktail, louvred hood | **Long Rider**: swept-back flares, jutting-chin bumper, wide flat skirts, 4-fin diffuser, big ducktail |
| 12 | Magnate | D | Big slab-sided sedan | **Pinstripe**: curled lip, tapered skirts, notched valance | **Boardroom**: twin-step splitter, stepped skirts, 3-fin diffuser, low wing, twin hood vents | **Hostile Takeover**: square-shouldered flares, wide-mouth bumper, wide flat skirts, 5-fin diffuser, big ducktail |
| 13 | Baronet | D | Upright 80s sedan | **Signet**: flat lip, level skirts, plain valance | **Duel at Dawn**: blade splitter, raked skirts, 2-fin diffuser, low wing | **Coat of Arms**: angular flares, deep one-mouth bumper, wide flat skirts, 5-fin diffuser, pedestal wing |
| 14 | Falke | D | Sport coupe | **Fledgling**: curled lip, tapered skirts, plain valance, faint ducktail | **Stoop**: twin-step splitter, stepped skirts, 3-fin diffuser, low wing, twin hood vents | **Apex Hunter**: round flares, vented-corner bumper, stepped skirts, 5-fin diffuser, swan-neck GT wing |

### Tier C

| Id | Name | Tier | Body shape | Minimal | Sport | Widebody |
|---|---|---|---|---|---|---|
| 15 | Shiden | C | Hatch, factory roof spoiler **FW** | **Static**: corner lips, knife-edge skirts, plain valance, factory wing kept | **Live Wire**: winglet splitter, finned skirts, 2-fin diffuser, lip on factory wing | **Overload**: angular flares, vented-corner bumper, stepped skirts, 5-fin diffuser, second blade over factory wing |
| 16 | Hokuto | C | Rally sedan, factory wing **FW** | **Dipper**: chin lip, level skirts, notched valance, factory wing kept | **Night Stage**: shovel splitter, finned skirts, 3-fin diffuser, end plates on factory wing, twin hood vents | **Northern Crown**: angular flares, wide-mouth bumper, side-blade skirts, 5-fin diffuser, larger end plates on factory wing |
| 17 | Senko | C | Curvy coupe, low hoop spoiler **FW** | **Glint**: curled lip, rounded skirts, plain valance, factory wing kept | **Afterimage**: winglet splitter, raked skirts, 3-fin diffuser, lip on factory wing, twin hood vents | **Flashpoint**: round flares, triple-intake bumper, side-blade skirts, 6-fin diffuser, larger end plates on factory wing |
| 18 | Umbra | C | Rounded coupe, factory wing **FW** | **Half Shade**: V lip, rounded skirts, corner valances, factory wing kept | **Long Shadow**: canard splitter, raked skirts, 3-fin diffuser, end plates on factory wing | **Totality**: swept-back flares, deep one-mouth bumper, wide flat skirts, 4-fin diffuser, second blade over factory wing |
| 19 | Hime | C | Long-nose 70s coupe | **Ribbon**: flat lip, rounded skirts, plain valance, faint ducktail | **Court Dance**: shovel splitter, raked skirts, 2-fin diffuser, tall ducktail, twin hood vents | **Warrior Crown**: round flares, jutting-chin bumper, stepped skirts, 4-fin diffuser, big ducktail |
| 20 | Cuneo | C | Short wedge, mid-engine | **Cobble**: chin lip, knife-edge skirts, corner valances, faint ducktail | **Alpine Stage**: shovel splitter, scooped skirts, 2-fin diffuser, roof spoiler, nose vents | **Hill Climber**: square-shouldered flares, jutting-chin bumper, scooped skirts, 4-fin diffuser, GT wing |
| 21 | Plume | C | Tiny mid-engine roadster | **Feather**: split lip, rounded skirts, plain valance, faint ducktail | **Quill**: blade splitter, scooped skirts, 3-fin diffuser, low wing, nose vents | **Full Plumage**: round flares, vented-corner bumper, scooped skirts, 5-fin diffuser, big ducktail |
| 22 | Highball | C | Smooth muscle coupe, lip wing **FW** | **On the Rocks**: curled lip, rounded skirts, plain valance, factory wing kept | **Double Pour**: twin-step splitter, raked skirts, 3-fin diffuser, lip on factory wing, twin hood vents | **Last Call**: round flares, wide-mouth bumper, wide flat skirts, 5-fin diffuser, larger end plates on factory wing |
| 23 | Wildhorse | C | Retro muscle fastback | **Halter**: flat lip, tapered skirts, plain valance, faint ducktail | **Canter**: blade splitter, raked skirts, 3-fin diffuser, tall ducktail, louvred hood | **Breakaway**: square-shouldered flares, deep one-mouth bumper, wide flat skirts, 5-fin diffuser, big ducktail |
| 24 | Condor | C | Winged long-nose muscle **FW** | **Thermal**: V lip, level skirts, plain valance, factory wing kept | **Updraft**: shovel splitter, raked skirts, 2-fin diffuser, end plates on factory wing, louvred hood | **Andes**: swept-back flares, jutting-chin bumper, stepped skirts, 4-fin diffuser, larger end plates on factory wing |
| 25 | Kanzler | C | Luxury coupe | **Protocol**: curled lip, tapered skirts, notched valance, faint ducktail | **State Visit**: twin-step splitter, raked skirts, 3-fin diffuser, tall ducktail, twin hood vents | **Iron Mandate**: round flares, wide-mouth bumper, wide flat skirts, 5-fin diffuser, big ducktail |
| 26 | Fjord | C | Estate | **Still Water**: chin lip, level skirts, notched valance, tiny roof lip | **Cold Front**: shovel splitter, finned skirts, 4-fin diffuser, split roof spoiler, louvred hood | **Icebreaker**: square-shouldered flares, jutting-chin bumper, stepped skirts, keel diffuser, long roof wing |
| 27 | Orbis | C | Round-roof coupe | **Halo**: curled lip, rounded skirts, plain valance, faint ducktail | **Low Orbit**: blade splitter, raked skirts, 3-fin diffuser, tall ducktail | **Gravity Well**: round flares, vented-corner bumper, wide flat skirts, 5-fin diffuser, big ducktail |
| 28 | Vespera | C | Mid-engine coupe | **Dusk**: V lip, knife-edge skirts, plain valance, faint ducktail | **Evening Star**: winglet splitter, scooped skirts, 3-fin diffuser, low wing, nose vents | **Nightfall**: round flares, triple-intake bumper, scooped skirts, 5-fin diffuser, GT wing |
| 29 | Lanze | C | Long-nose roadster | **Pennant**: split lip, rounded skirts, notched valance, faint ducktail | **Tilt**: canard splitter, stepped skirts, 3-fin diffuser, tall ducktail, louvred hood | **Jouster**: swept-back flares, jutting-chin bumper, side-blade skirts, 5-fin diffuser, pedestal wing |

### Tier B

| Id | Name | Tier | Body shape | Minimal | Sport | Widebody |
|---|---|---|---|---|---|---|
| 30 | Ryujin | B | Rally sedan, factory wing **FW** | **Tide Pearl**: corner lips, tapered skirts, plain valance, factory wing kept | **Riptide**: canard splitter, finned skirts, 4-fin diffuser, lip on factory wing, louvred hood | **Sea Dragon**: angular flares, vented-corner bumper, wide flat skirts, 6-fin diffuser, second blade over factory wing |
| 31 | Kensei | B | Wide fastback coupe | **First Cut**: V lip, tapered skirts, plain valance, faint ducktail | **Open Stance**: canard splitter, stepped skirts, 3-fin diffuser, pedestal wing, twin hood vents | **Grandmaster**: round flares, wide-mouth bumper, stepped skirts, 6-fin diffuser, GT wing |
| 32 | Kaminari | B | Square coupe, factory wing **FW** | **Low Rumble**: flat lip, level skirts, corner valances, factory wing kept | **Thunderclap**: blade splitter, stepped skirts, 4-fin diffuser, end plates on factory wing, twin hood vents | **Storm Drum**: square-shouldered flares, deep one-mouth bumper, wide flat skirts, 5-fin diffuser, second blade over factory wing |
| 33 | Tsurugi | B | Hatch-coupe, factory wing **FW** | **Hairline**: flat lip, knife-edge skirts, plain valance, factory wing kept | **Honed Edge**: blade splitter, finned skirts, 3-fin diffuser, lip on factory wing | **Broadblade**: swept-back flares, vented-corner bumper, stepped skirts, 4-fin diffuser, larger end plates on factory wing |
| 34 | Shinku | B | Open-top roadster shape | **Ember Line**: V lip, knife-edge skirts, notched valance, faint ducktail | **Red Shift**: winglet splitter, raked skirts, 4-fin diffuser, low wing, twin hood vents | **Scarlet Tide**: round flares, vented-corner bumper, stepped skirts, 5-fin diffuser, swan-neck GT wing |
| 35 | Hooligan | B | Rally hatch, roof spoiler **FW** | **Curfew**: corner lips, knife-edge skirts, notched valance, factory wing kept | **Back Alley**: canard splitter, finned skirts, 3-fin diffuser, end plates on factory wing, twin hood vents | **Riot Act**: square-shouldered flares, wide-mouth bumper, side-blade skirts, 6-fin diffuser, second blade over factory wing |
| 36 | Brawler | B | Broad modern muscle | **Jab**: corner lips, tapered skirts, notched valance, faint ducktail | **Uppercut**: canard splitter, stepped skirts, 4-fin diffuser, low wing, louvred hood | **Haymaker**: round flares, wide-mouth bumper, side-blade skirts, 6-fin diffuser, GT wing |
| 37 | Enforcer | B | Muscle sedan | **Good Cop**: chin lip, level skirts, notched valance, faint ducktail | **Shakedown**: twin-step splitter, stepped skirts, 3-fin diffuser, tall ducktail, louvred hood | **Heavy Hand**: angular flares, jutting-chin bumper, wide flat skirts, 5-fin diffuser, big ducktail |
| 38 | Sturm | B | V8 sport coupe, factory wing **FW** | **Overcast**: corner lips, tapered skirts, plain valance, factory wing kept | **Squall**: twin-step splitter, stepped skirts, 4-fin diffuser, end plates on factory wing, twin hood vents | **Supercell**: square-shouldered flares, vented-corner bumper, wide flat skirts, 6-fin diffuser, second blade over factory wing |
| 39 | Regalia | B | Grand tourer | **Cufflink**: V lip, rounded skirts, plain valance, faint ducktail | **Black Tie**: twin-step splitter, raked skirts, 4-fin diffuser, tall ducktail | **Coronation**: round flares, deep one-mouth bumper, stepped skirts, 5-fin diffuser, big ducktail |
| 40 | Gharial | B | Mid-engine fastback | **Waterline**: split lip, rounded skirts, plain valance, faint ducktail | **Snapjaw**: blade splitter, scooped skirts, 3-fin diffuser, tall ducktail, nose vents | **Death Roll**: swept-back flares, vented-corner bumper, scooped skirts, 5-fin diffuser, pedestal wing |
| 41 | Lawine | B | Fast estate | **First Snow**: corner lips, tapered skirts, plain valance, tiny roof lip | **Slab Break**: twin-step splitter, stepped skirts, 4-fin diffuser, roof spoiler, twin hood vents | **Whiteout**: angular flares, wide-mouth bumper, wide flat skirts, 6-fin diffuser, two-deck roof wing |
| 42 | Rennwolf | B | Race coupe, high wing **FW** | **Lone Wolf**: chin lip, knife-edge skirts, plain valance, factory wing kept | **Pack Hunt**: canard splitter, finned skirts, 4-fin diffuser, end plates on factory wing, louvred hood | **Alpha Howl**: angular flares, vented-corner bumper, side-blade skirts, 7-fin diffuser, larger end plates on factory wing |
| 43 | Seraph | B | Tall electric SUV | **Lightwing**: curled lip, tapered skirts, plain valance, tiny roof lip | **Six Wings**: twin-step splitter, stepped skirts, 3-fin diffuser, split roof spoiler | **Archlight**: round flares, deep one-mouth bumper, wide flat skirts, keel diffuser, long roof wing |

### Tier A

| Id | Name | Tier | Body shape | Minimal | Sport | Widebody |
|---|---|---|---|---|---|---|
| 44 | Oni | A | Heavy coupe, factory wing **FW** | **Half Mask**: chin lip, level skirts, corner valances, factory wing kept | **Iron Club**: canard splitter, stepped skirts, 5-fin diffuser, lip on factory wing, louvred hood | **Red Ogre**: square-shouldered flares, wide-mouth bumper, stepped skirts, 7-fin diffuser, second blade over factory wing |
| 45 | Ronin | A | Hot hatch, factory wing **FW** | **Open Road**: split lip, tapered skirts, notched valance, factory wing kept | **Lone Blade**: winglet splitter, raked skirts, 5-fin diffuser, end plates on factory wing, twin hood vents | **Masterless**: angular flares, wide-mouth bumper, wide flat skirts, 6-fin diffuser, second blade over factory wing |
| 46 | Kabuto | A | Mid-engine, hoop spoiler **FW** | **Visor**: V lip, knife-edge skirts, corner valances, factory wing kept | **Crest**: winglet splitter, scooped skirts, 5-fin diffuser, end plates on factory wing, nose vents | **War Helm**: round flares, triple-intake bumper, scooped skirts, 7-fin diffuser, second blade over factory wing |
| 47 | Ironclad | A | Race coupe, high wing **FW** | **Riveted**: chin lip, knife-edge skirts, notched valance, factory wing kept | **Gun Deck**: canard splitter, finned skirts, 5-fin diffuser, end plates on factory wing, louvred hood | **Dreadnought**: square-shouldered flares, vented-corner bumper, side-blade skirts, 7-fin diffuser, larger end plates on factory wing |
| 48 | Defiant | A | Retro muscle coupe | **Raised Brow**: flat lip, level skirts, notched valance, faint ducktail | **Stand Ground**: shovel splitter, raked skirts, 3-fin diffuser, tall ducktail, louvred hood | **No Surrender**: angular flares, deep one-mouth bumper, wide flat skirts, 5-fin diffuser, big ducktail |
| 49 | Duelist | A | Short grand tourer | **Kid Glove**: V lip, tapered skirts, plain valance, faint ducktail | **En Garde**: canard splitter, raked skirts, 4-fin diffuser, tall ducktail, louvred hood | **Final Pace**: round flares, vented-corner bumper, side-blade skirts, 6-fin diffuser, big ducktail |
| 50 | Pfeil | A | Rear-engine coupe, high wing **FW** | **Nock**: curled lip, knife-edge skirts, plain valance, factory wing kept | **Fletching**: canard splitter, finned skirts, 4-fin diffuser, lip on factory wing, nose vents | **Broadhead**: round flares, vented-corner bumper, stepped skirts, 6-fin diffuser, second blade over factory wing |
| 51 | Picador | A | Mid-engine wedge | **Cape**: split lip, knife-edge skirts, corner valances, faint ducktail | **Lance Point**: winglet splitter, finned skirts, 4-fin diffuser, low wing, nose vents | **Arena**: angular flares, triple-intake bumper, scooped skirts, 6-fin diffuser, GT wing |
| 52 | Argent | A | Long-nose grand tourer | **Polish**: curled lip, rounded skirts, notched valance, faint ducktail | **Quicksilver**: shovel splitter, raked skirts, 4-fin diffuser, tall ducktail, louvred hood | **Silver Bullet**: swept-back flares, jutting-chin bumper, stepped skirts, 6-fin diffuser, big ducktail |

### Tier S

| Id | Name | Tier | Body shape | Minimal | Sport | Widebody |
|---|---|---|---|---|---|---|
| 53 | Kamui | S | Hybrid mid-engine coupe | **Quiet Spirit**: corner lips, knife-edge skirts, plain valance, faint ducktail | **Spirit Gate**: twin-step splitter, scooped skirts, 5-fin diffuser, low wing, nose vents | **Great Bear**: round flares, vented-corner bumper, scooped skirts, 7-fin diffuser, swan-neck GT wing |
| 54 | Shura | S | Heavy track coupe, factory wing **FW** | **Calm Before**: corner lips, knife-edge skirts, corner valances, factory wing kept | **War Path**: canard splitter, stepped skirts, 5-fin diffuser, end plates on factory wing, louvred hood | **Battle Realm**: angular flares, vented-corner bumper, side-blade skirts, 7-fin diffuser, larger end plates on factory wing |
| 55 | Kodama | S | Front-engine supercar | **Whisper**: V lip, knife-edge skirts, corner valances, faint ducktail | **Resonance**: twin-step splitter, raked skirts, 5-fin diffuser, pedestal wing, twin hood vents | **Old Forest**: swept-back flares, triple-intake bumper, stepped skirts, 7-fin diffuser, swan-neck GT wing |
| 56 | Rattler | S | Long-nose race coupe, wing **FW** | **Warning Shake**: split lip, knife-edge skirts, plain valance, factory wing kept | **Strike**: canard splitter, finned skirts, 5-fin diffuser, lip on factory wing, louvred hood | **Fangs Out**: round flares, wide-mouth bumper, side-blade skirts, 7-fin diffuser, second blade over factory wing |
| 57 | Thunderhead | S | Low mid-engine supercar | **Anvil Cloud**: V lip, knife-edge skirts, plain valance, faint ducktail | **Downburst**: winglet splitter, scooped skirts, 5-fin diffuser, tall ducktail, nose vents | **Storm Wall**: swept-back flares, vented-corner bumper, scooped skirts, 7-fin diffuser, big ducktail |
| 58 | Desperado | S | Long-tail mid-engine supercar | **Bandanna**: split lip, knife-edge skirts, corner valances, faint ducktail | **High Noon**: twin-step splitter, scooped skirts, 4-fin diffuser, pedestal wing, nose vents | **Last Stand**: round flares, triple-intake bumper, scooped skirts, 7-fin diffuser, swan-neck GT wing |
| 59 | Stampede | S | Modern muscle fastback, lip wing **FW** | **Trot**: corner lips, tapered skirts, plain valance, factory wing kept | **Gallop**: twin-step splitter, stepped skirts, 4-fin diffuser, lip on factory wing, twin hood vents | **Herd Breaker**: square-shouldered flares, deep one-mouth bumper, stepped skirts, 6-fin diffuser, larger end plates on factory wing |
| 60 | Hellhound | S | Supercharged muscle coupe | **Leash**: corner lips, knife-edge skirts, plain valance, faint ducktail | **Off Leash**: canard splitter, stepped skirts, 4-fin diffuser, tall ducktail, louvred hood | **Three Heads**: angular flares, triple-intake bumper, wide flat skirts, 6-fin diffuser, GT wing |
| 61 | Carbonio | S | Faceted supercar, high wing **FW** | **Raw Weave**: flat lip, knife-edge skirts, plain valance, factory wing kept | **Hex Core**: canard splitter, finned skirts, 5-fin diffuser, end plates on factory wing, nose vents | **Diamond Press**: angular flares, vented-corner bumper, scooped skirts, 7-fin diffuser, larger end plates on factory wing |
| 62 | Colossus | S | Heavy round supercar | **Pedestal**: curled lip, rounded skirts, corner valances, faint ducktail | **Titan Step**: twin-step splitter, scooped skirts, 4-fin diffuser, tall ducktail, nose vents | **World Bearer**: round flares, wide-mouth bumper, scooped skirts, 6-fin diffuser, big ducktail |
| 63 | Nocturne | S | Low wedge supercar, factory wing **FW** | **Soft Pedal**: V lip, knife-edge skirts, plain valance, factory wing kept | **Minor Key**: winglet splitter, scooped skirts, 5-fin diffuser, lip on factory wing, nose vents | **Grand Finale**: square-shouldered flares, triple-intake bumper, scooped skirts, 7-fin diffuser, second blade over factory wing |
| 64 | Supremo | S | Hybrid supercar | **Prologue**: V lip, knife-edge skirts, corner valances, faint ducktail | **Podium Lap**: winglet splitter, scooped skirts, 5-fin diffuser, tall ducktail, nose vents | **Final Word**: swept-back flares, vented-corner bumper, scooped skirts, 7-fin diffuser, swan-neck GT wing |
| 65 | Sarthe | S | Mid-engine coupe, side blade | **Warm-up Lap**: curled lip, knife-edge skirts, corner valances, faint ducktail | **Night Stint**: blade splitter, finned skirts, 5-fin diffuser, pedestal wing, nose vents | **Dawn Finish**: square-shouldered flares, wide-mouth bumper, side-blade skirts, 7-fin diffuser, GT wing |
| 66 | Fulcrum | S | Teardrop supercar, active wing **FW** | **Balance Point**: split lip, knife-edge skirts, plain valance, factory wing kept | **Leverage**: winglet splitter, scooped skirts, 5-fin diffuser, end plates on factory wing, nose vents | **Tipping Point**: swept-back flares, wide-mouth bumper, scooped skirts, 7-fin diffuser, larger end plates on factory wing |
| 67 | Arachne | S | Open-top hybrid supercar | **Silk Thread**: split lip, knife-edge skirts, plain valance, faint ducktail | **Web Trap**: blade splitter, scooped skirts, 5-fin diffuser, swan-neck wing, nose vents | **Orb Weaver**: swept-back flares, vented-corner bumper, side-blade skirts, 7-fin diffuser, swan-neck GT wing |
| 68 | Nordlys | S | Cab-forward supercar, wing **FW** | **Faint Glow**: corner lips, knife-edge skirts, plain valance, factory wing kept | **Solar Wind**: twin-step splitter, scooped skirts, 5-fin diffuser, end plates on factory wing, nose vents | **Polar Night**: round flares, vented-corner bumper, scooped skirts, 7-fin diffuser, second blade over factory wing |
| 69 | Fenghuang | S | Electric supercar, tall wing **FW** | **Ash**: V lip, knife-edge skirts, plain valance, factory wing kept | **Rebirth**: winglet splitter, finned skirts, 5-fin diffuser, lip on factory wing, nose vents | **Sunfeather**: round flares, triple-intake bumper, side-blade skirts, 7-fin diffuser, larger end plates on factory wing |

## 5. Save migration

- The code is at save version 5 on every branch. `docs/MODES_PROGRESS.md` plans "Save v6" for package 11.1, but nothing there is started.
- **The next free version is 6. If kits are built first, kits take v6 and package 11.1 becomes v7.** Whichever ships second must take the higher number. If kits shipped as v7 first, a v6 step added later would never run for players already on v7.

Steps for `from_version < 6`:
1. Count the entries in `owned_kits` and add that number to `kit_tokens`.
2. Set `owned_kits` to an empty list.
3. Set `equipped` to an empty dictionary, so every car is Stock.
4. Leave paint, stripe, badge, wallet, parts and quests alone.

`migrate()` runs its newest step first, so this step must go at the **bottom**, after the step that creates `owned_kits` for old saves. `Profile.from_dict` also drops kit ids that are not in the new format.

## 6. Build steps

Each step should fit one 5-hour session and ends in a commit. Run only the named test file, then the full GUT suite once in step 6. Work on a new `car-kits` branch from `car-feel`, after committing or finishing the work now open in the working tree. It changes `car_controller.gd` and `race_director.gd`, which kits also touch.

| Step | Work | Small GUT tests | Commit |
|---|---|---|---|
| 1. Hull | `CarGlb.hull_for` | `test_kits.gd`: all 69 cars give finite values, arch radius is larger than tyre radius, the 25 FW cars are found | "PCU-05: hull measurements for kits" |
| 2. Builder | New builder under a temporary class name, with recipes for the 5 mockup cars. Time it on the phone | 15 kits: at most 600 triangles, at most 2 surfaces, no vertex in a wheel or lamp zone, every part touches the hull | "PCU-05: kit mesh builder" |
| 3. Recipes, F to C | `gen_kits.gd` with the table for cars 1 to 29, written to a temporary file. Look at `car_sheet` once per level | Same mesh checks for 87 kits; no repeated recipe in a category | "PCU-05: kits for tiers F to C" |
| 4. Recipes, B to S | Cars 30 to 69 | Same checks for all 207; exactly 3 levels per car | "PCU-05: kits for tiers B to S" |
| 5. Switch over | `kits.json`, `style.json`, shop logic, style, quests, save v6, race, and a plain working Customize tab. Old code goes in this commit, so the game never has two systems | Points 0, 40, 80, 125 and x1.50; prices; wrong car refused; token only draws for owned cars, else 20 Gold; a v5 save with 4 kits gives 4 tokens and Stock; stats unchanged | "PCU-05, PCU-06: whole-car kits, save v6" |
| 6. Shop screen | Final Customize tab from the mockup, room card text, specs, old tests cleaned up. Full suite once, then a phone check | Tapping a card spends nothing; button text is right for each state | "UI-05: Customize tab for whole-car kits" |

Step 4 is the largest. If it runs long, commit after car 52 (end of tier A) and finish tier S in the next session.

## 7. Risks

- **Build time on the phone.** Ray casts in GDScript may cause a short hitch when a kit is first shown. Step 2 measures it. If it takes over 50 ms, `gen_kits.gd` can save the finished meshes as files, as `gen_props.gd` does for props.
- **Triangles.** Cars have 1,313 to 1,662 triangles, so a car with a Widebody can reach about 2,260. The 2,000 cap in `test_car_glb.gd` and `validate_roster.gd` checks stock cars and still passes. Kits get their own 600 check.
- **Visual width.** Flares add about 10 cm per side but the hitbox stays the same, so a Widebody can touch a wall on screen just before the hit counts.
- **Body roll.** The body leans up to 6 degrees over wheels that do not lean. The tyres already cut into the stock arches at full lean, and flares will show the same thing.
- **Repetition.** 207 kits come from about 65 part shapes. Sizes and shapes are tuned per car, but some Minimal kits will look related.
- **Token value.** A token can give a tier S Widebody worth 275,000 DD. That follows from a fully random draw.

## 8. Open questions

1. **Save number.** Can kits take v6 and the modes plan move to v7? *Recommended: yes, if kits are built first.*
2. **Factory wings.** 25 cars have a wing or spoiler built into the GLB, so a new wing would mean two wings. *Recommended: keep the factory wing and extend it: a lip or end plates for Sport, a second blade or larger plates for Widebody.*
3. **Does BUY also equip the kit?** *Recommended: yes, so one tap fits it.*
4. **Wheels under Widebody flares.** The wheels would look sunk in by about 10 cm. *Recommended: move the wheel nodes out by about 4 cm on Widebody only. This is visual and does not edit the GLB.*
5. **Neon Night Run.** Its goal is 5,000 points and Style counts x40, so a Widebody (125 x 40 = 5,000) wins with no drifting. A full old Showboat set did this too, but a tier F Widebody costs only 1,250 DD. *Recommended: lower `style_weight` to 20 and update the goal text.*
6. **Rare kit reward with none left.** Two quests give a Rare kit, and a player with one car can only use one. *Recommended: give 1 kit token instead.*
7. **Many old kits, few cars.** A player with one car and 28 old kits gets 28 tokens: 3 kits, then 25 x 20 = 500 Gold. *Recommended: accept it, but ask for confirmation before a token turns into Gold, so players can save tokens for their next car.*
8. **Tier F Gold prices.** The current formula rounds to 5 Gold for all three kits. *Recommended: a minimum of 5, 10 and 15 Gold for Minimal, Sport and Widebody.*

## Ideas, not included

- Show the equipped kit in the Garage and hub as well. Today kits only appear in the shop and in races.
