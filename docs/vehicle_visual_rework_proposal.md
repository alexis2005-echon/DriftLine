# DriftLine — Vehicle Visual Rework Proposal & Mockup Preview

> [!IMPORTANT]
> **No game files have been modified.** All prototype renders, scripts, and comparison boards were saved outside `c:\Users\User\Desktop\DriftLine` inside this conversation's artifact directory. This proposal awaits your approval before Phase 1 begins.

---

## Baseline Snapshot (Read-Only Audit)

- **Engine & Renderer:** Godot `4.8-stable`, **Forward Mobile** (`renderer/rendering_method="mobile"`, ETC2/ASTC).
- **Mobile Perf Baseline** ([calls_low.log](file:///c:/Users/User/Desktop/DriftLine/.superpowers/sdd/FIX_PLAN/calls_low.log), `ironhook_port:night_shift`, 4 cars, Low quality, AMD Radeon 610M): **92–122 draw calls total** (~17–22 car draw calls across 13 car mesh instances), **70k–100k primitives total**, **60 FPS**.
- **Roster:** **69 cars** across 6 tiers (`F: 6`, `D: 8`, `C: 15`, `B: 14`, `A: 9`, `S: 17`) and 4 categories (`Import: 25`, `Touring: 26`, `Powerhouse: 16`, `Electric: 2`).
- **Model Pipeline:** `01_tsubame.py` is standalone (929 lines); the other **68 scripts** share [car_builder.py](file:///c:/Users/User/Desktop/DriftLine/tools/blender/cars/car_builder.py) (1,125 lines). GLBs are `79–97 KB` each (`~1,380–1,484` tris sampled).
- **Hard Budgets & Rules:**
  - `CAR-03`: body + 4 wheels **≤ 2,000 tris** (`badges + trunk_name` ≤ 1,400 tris).
  - `CAR-04`: 6 fictional makers, zero real logos/wordmarks, recognizable spirit with distinct lamps/grilles/proportions altered.
  - `KitMesh.MAX_TRIS`: **≤ 600 tris** per kit across all **207 kits** (69 × 3 levels).

---

## 1. Honest Visual Assessment (By Category)

### Car Bodies (69 models)
- **What looks good:** Real-world wheelbases, overhangs, and overall stance make almost every car recognizable at a glance. Real wheel-arch cutouts with recessed dark wells prevent the "floating box on cylinders" look. Distinct CAR-04 lamp rules keep the roster IP-safe.
- **What looks weak or outdated:**
  1. **100% flat shading on every polygon:** Rounded sedans, fastbacks, and sculpted hypercars read like origami paper crafts because `car_builder.py` sets `f.smooth = False` across the entire body.
  2. **Coarse 3-ring slab flanks:** Every side profile uses just `bottom / mid / beltline`, leaving zero rocker undercut, zero shoulder crease, and zero muscular haunch bulge over the rear wheels.
  3. **Material crushing in Godot (`CarGlb._merge`):** [car_glb.gd](file:///c:/Users/User/Desktop/DriftLine/scripts/cars/car_glb.gd#L55-L68) collapses glass, tires, alloy rims, grilles, carbon fiber, and headlamps into a single `REST` material (`roughness=0.45`, `metallic=0`). Paint has `roughness=0.4`, `metallic=0` (`metallic_specular=0.6`). As a result, glass looks like chalky grey plastic, rubber looks shiny grey, carbon lacks depth, and metallic paints never gleam.
  4. **Sticking-out brick diffusers & missing exhausts:** **20 car scripts** build rear diffusers using floating rectangular dark boxes protruding behind the bumper (most glaring on `64 Supremo`). Almost no cars have actual metallic exhaust tips.
  5. **Boxy `add_box` mirrors & flat lights:** Side mirrors are hard rectangular bricks, and lamps sit proud on dark flat plates without reflector buckets or DRL signatures.
  6. **Specific mesh/placement defects caught on the tier sheets & in-game `.webp` thumbnails:**
     - `14 Falke` (Tier D): Twin-kidney grille box pokes up above the sloping hood line.
     - `31 Kensei` (Tier B): Noticeable vertical/triangular sliver at the C-pillar / side-window seam.
     - `42 Rennwolf` (Tier B): Diagonal blue side stripes built as clunky protruding 3D rectangles.
     - `43 Seraph` (Tier B): Visible gap/hole between the curved roof panel and side window glass.
     - `64 Supremo` (Tier S): Thick rectangular dark brick sticking out behind the rear bumper + flat blocky side intake boxes.
     - `24 Condor` & `61 Carbonio`: `CarBadge` trunk placement lands on top of the rear wing blade.
- **What feels repetitive or inconsistent:**
  - `01 Tsubame` (929-line standalone script) actually has cleaner curved wipers, V-grille, and tapered mirrors than many higher-tier cars. **Tier S hypercars often look cruder than Tier F sedans.**
  - **32 of 69 cars** reuse the exact same `twin_round` headlamp layout.
  - **49 of 69 cars** are `pillarless`/`no_b_pillar`, softening structural silhouette contrast between coupes and sedans.

### Tires
- **What looks good:** Keeping tires inside the wheel's single vertex-color surface avoids extra draw calls.
- **What looks weak or outdated:**
  - Sharp 90° flat cylinder edges with flat shading show obvious polygon facets (`15–16` sides).
  - Crushed into `REST` at `roughness=0.45`, tires look like semi-gloss plastic instead of matte vulcanized rubber.
  - In [wheel_style.gd](file:///c:/Users/User/Desktop/DriftLine/scripts/cars/wheel_style.gd#L20-L51):
    - **`sport` (`"slick"`) literally does nothing** — it returns early and looks identical to `street`.
    - **`drift` (`"wall"`)** pastes a flat `#2FB7C9` cyan hula-hoop ring (`r*0.76..r*0.90`) over the sidewall.
    - **`offroad` (`"chunky"`)** floats 14 rectangular paddles over only the outer `0.12 m` of the tread instead of wrapping across the tire width.

### Rims
- **What looks good:** 6 distinct custom rim concepts (`Five`, `Mesh`, `Split six`, `Steelie`, `Weave`, `Block`) × 5 colors at **0 extra draw calls**.
- **What looks weak or repetitive:**
  - **61 of 69 factory cars** reuse just two paper-flat 2D spoke styles (`multi_spoke`: 35, `5_spoke`: 26; vs. `6_spoke`: 4, `steel_hubcap`: 3, `disc`: 1).
  - No barrel depth, no spoke concavity, no lug hub detail, no visible brake rotors or calipers.
  - **`WheelStyle.apply` pastes flat 2D black + colored quads `8 mm` *outside* the existing factory wheel face** without hiding or replacing the original factory spokes.

### Body Kits (207 kits)
- **What looks good:** The auto-fitting `KitHull` / `KitMesh` / `KitCheck` system ([kit_mesh.gd](file:///c:/Users/User/Desktop/DriftLine/scripts/cars/kit_mesh.gd)) is genuinely impressive engineering: 207 unique named kits, no floating seams, Widebody track widening (`TRACK_OUT = 0.045 m`), shared car paint material, strict `≤ 600` tri cap.
- **What looks weak or repetitive:**
  - All kit trim shares one muddy flat `roughness=0.5` charcoal material — splitters, louvers, diffuser fins, and carbon wings blend into a flat grey mass.
  - Intakes are shallow dark boxes with zero horizontal louvers or splitter tie-rods.
  - Widebody flares are smooth featureless bands (no bolted drift-rivet or GT3-vent distinction).
  - Wing uprights are boxy rectangular slabs. Diffusers lack metallic exhaust tips or central F1 rain lights.
  - Minimal kits are subtle to the point of disappearing in shadow.

### Liveries & Decals
- **What looks good:** The **42 original logos** in [atlas.png](file:///c:/Users/User/Desktop/DriftLine/assets/decals/atlas.png) are genuinely charming and crisp, and `CarDecals` cleanly projects across 6 zones in 1 draw call with `35–60 m` culling.
- **What looks weak or repetitive:**
  - **All 12 earned King & Story "liveries"** in [paint.json](file:///c:/Users/User/Desktop/DriftLine/data/paint.json) (`king_F`–`king_S`, `story_F`–`story_S`) are **just flat single solid colors** (plus one plain center bar on King liveries). Huge missed progression reward!
  - Center stripes (`CarGlb._stripe_mesh`) float `1.2 cm` off the car body as an **extra child `MeshInstance3D` draw call**.
  - Decals (`decal.gdshader`) float `1.5 cm` off curved panels with flat matte roughness (`0.4`), faint emission (`0.06`), and hard `ALPHA_SCISSOR_THRESHOLD = 0.5` edges.

### Paint & Materials
- **What looks good:** Clean per-instance paint material overriding means recoloring one car never mutates another, and 10 swatches + 12 unlockable slots are well wired.
- **What looks weak or outdated:**
  - Swatches in `paint.json` are uncalibrated raw primaries that look like toy plastic under `roughness=0.4, metallic=0`.
  - No clearcoat specular roll-off, no metallic flake shimmer, no baked crevice/underbody AO.
  - Garage rooms use flat `BG_COLOR` with no sky/studio reflection band, which is why metallic paint was intentionally disabled in `CarGlb`.

---

## 2. Rework Proposal (Visual Upgrades + Mobile Budget Proof)

### Core Architecture Upgrade (Zero Extra Texture Samples on Cars)
Split the crushed PBR look into **two tiny Forward Mobile spatial shaders** plus an upgraded `decal.gdshader`:
1. **`car_paint.gdshader` (Surface `PAINT`):**
   - Procedural automotive clearcoat lobe + Fresnel rim reflection driven by a cheap **3-stop procedural studio/sky reflection gradient** (works even inside `BG_COLOR` garage rooms with **zero Cubemap/Environment overhead**!).
   - Subtle vertex-color **baked crevice/lower-body AO** (stored in `COLOR.r`, 0 texture cost).
   - **Object-space livery & stripe projection** (`NONE`, `TWIN_STRIPE`, `DIAGONAL_SLASH`, `GT_OFFSET`, `SPEED_LINES`, `TWO_TONE`) — **eliminates the extra floating `_stripe_mesh` draw call** (`-1` draw call per striped car!) and turns all 12 earned King & Story liveries into real multi-color motorsport graphics.
2. **`car_trim.gdshader` (Surface `REST` & `Wheels`):**
   - Encodes **material class ID in vertex `COLOR.a`** (exact integer/step bucket: `0` = matte rubber `r=0.90`, `1` = dark trim/grille `r=0.72`, `2` = satin carbon `r=0.34, m=0.18`, `3` = alloy/chrome `r=0.18, m=0.82`, `4` = glossy tinted glass `r=0.07` + procedural studio reflection, `5` = glowing headlamp/DRL/brake rotor).
   - Keeps **1 single draw call** for all non-paint body parts (and **1 draw call** per wheel node!), restoring distinct glass, rubber, chrome, carbon, and headlamp materials on Forward Mobile with **0 texture reads**.
3. **Upgraded `decal.gdshader`:**
   - Reduce `lift` from `0.015 m` → `0.004 m` (tighter hug on smooth normals).
   - Add glossy vinyl sheen (`ROUGHNESS = 0.18`, `SPECULAR = 0.72`) and metallic gold-foil support when `tint == gold` (`METALLIC = 0.85`).
   - Soften alpha cut with `fwidth`-aware anti-aliased edge smoothing while keeping opaque scissor/depth stability.

### Per-Category Changes
- **Car Bodies:** Upgrade [car_builder.py](file:///c:/Users/User/Desktop/DriftLine/tools/blender/cars/car_builder.py) to v2: **4-ring sculpted side contour** (rocker undercut → lower crease → muscular haunch bulge → tucked beltline), **Blender 5.2 safe smooth-by-crease normals** (`split_edges` at `31–38°` + smooth polygons), beveled recessed arch lips, **recessed lamp buckets with reflector rings & DRL strips**, tapered aerodynamic mirrors, **integrated sculpted diffusers + metallic dual/quad exhaust tips** (removing all 20 brick boxes), baked vertical/crevice **vertex AO**, and targeted fixes for `14 Falke`, `31 Kensei`, `42 Rennwolf`, `43 Seraph`, `24 Condor`, `61 Carbonio`, and `64 Supremo`.
- **Tires & Rims:** Replace `WheelStyle`'s flat 2D overlay with a **true 3D concave wheel swap** built directly into the wheel node (replacing factory spokes instead of pasting stickers on top). Every wheel gets: rounded beveled tire shoulder, deep stepped barrel, angled 3D concave spokes, center lug hub, metallic brake rotor, and colored caliper. Distinct 4 tire visuals: `Street` (clean matte profile), `Sport Slick` (wider profile + subtle white motorsport sidewall arcs), `Drift` (segmented cyan/white sidewall arcs), `Offroad` (full-width wrap-around chunky A/T tread blocks).
- **Body Kits (207 kits):** Upgrade `KitMesh` v2 to tag trim vertices with `car_trim.gdshader` material IDs (satin carbon vs. matte dark plastic vs. chrome tie-rods/exhaust tips vs. glowing red F1 rain light), add sculpted splitter blades with tie-rods & canards, horizontal intake louvers, tapered/swan-neck GT wing uprights, bolted/vented widebody overfenders, and integrated diffuser exhaust tips — keeping `KitMesh.MAX_TRIS = 600` and all existing `KitHull`/`KitCheck` contracts intact.
- **Paint & Liveries:** Recalibrate the 10 swatches in [paint.json](file:///c:/Users/User/Desktop/DriftLine/data/paint.json) to automotive metallic/pearl values, upgrade the 6 stripes to flush shader-projected twin/offset designs with pinstripes, and upgrade all 12 King/Story liveries to bespoke multi-color layouts.

### Mobile Performance Budget Comparison

| Metric | Current (Baseline) | Proposed Rework | Net Impact |
| :--- | :---: | :---: | :--- |
| **Car Body + 4 Wheels Tris** | ~1,380–1,484 | **1,738–1,858** (cap ≤ 2,000) | Within `CAR-03` hard budget |
| **Body Kit Tris (per kit)** | ≤ 600 | **28–552** (cap ≤ 600) | Within `KitMesh.MAX_TRIS` |
| **Car Body Draw Calls** | 1 Body (+1 if striped) | **1 Body** (stripes in shader) | **0 to -1 draw call / car** |
| **Wheel Draw Calls** | 3 (`FL`, `FR`, `R` pair) | **3** (1 vertex-PBR surface) | **Unchanged** |
| **Extra Texture Samples (Body/Wheels/Kits)** | 0 | **0** | **Zero bandwidth added** |
| **Far LOD (`CarFar`)** | 1 merged draw call > 60 m | **1 merged draw call > 60 m** | **Unchanged** |
| **Fragment ALU Cost** | Standard PBR | Lightweight procedural Fresnel + 3-stop sky ramp | Negligible on Forward Mobile |
| **Handling, Stats, Modes, Maps, UI** | — | **Untouched** | Visuals only |

---

## 3. Step-by-Step Execution Plan

1. **Phase 1 — Foundation Shaders & Runtime Material Pipeline**
   - Create `assets/shaders/car_paint.gdshader` and `assets/shaders/car_trim.gdshader` (plus subtle `decal.gdshader` vinyl/foil polish).
   - Update [car_glb.gd](file:///c:/Users/User/Desktop/DriftLine/scripts/cars/car_glb.gd), [car_far.gd](file:///c:/Users/User/Desktop/DriftLine/scripts/cars/car_far.gd), and [car_controller.gd](file:///c:/Users/User/Desktop/DriftLine/scripts/car_controller.gd) to wire `car_paint` / `car_trim` per instance, preserve `tail_mat` braking emission, `CarFar` 1-draw-call baking, and `edge_light` / hit-flash compatibility.
   - Update [tests/test_car_glb.gd](file:///c:/Users/User/Desktop/DriftLine/tests/test_car_glb.gd) material helper (currently casts `PAINT` override to `StandardMaterial3D`).
   - Run headless shader compile check on Forward Mobile.
2. **Phase 2 — `car_builder.py` v2 (Geometry, Smooth-by-Crease & Vertex AO)**
   - Implement 4-ring sculpted side contours, Blender 5.2 `split_edges` smooth-by-crease normals, recessed arch lip bevels, recessed lamp buckets with reflector/DRL strips, tapered mirrors, integrated diffuser/exhaust helper, and vertex `COLOR.a` material-ID + baked vertex AO export.
   - Pilot on `01 Tsubame`, `14 Falke`, `31 Kensei`, and `64 Supremo` first; inspect GLBs in Godot garage/track lighting.
3. **Phase 3 — Targeted Defect Fixes & Tier-by-Tier Rollout (All 69 Cars)**
   - Fix confirmed defects (`14 Falke` grille poke, `31 Kensei` C-pillar sliver, `42 Rennwolf` floating side-stripe bricks, `43 Seraph` roof gap, `24 Condor` / `61 Carbonio` badge-on-wing placement in `data/badge_fixes.json`, and all 20 brick diffusers).
   - Batch-rebuild & visually spot-check tier sheets in order: **Tier S (17)** → **Tier A (9)** → **Tier B (14)** → **Tier C (15)** → **Tier D (8)** → **Tier F (6)**, keeping each car recognizable and `≤ 2,000` tris.
   - Diversify headlamp/wheel defaults so Tier S/A cars feel genuinely bespoke rather than sharing `twin_round` + `multi_spoke`.
4. **Phase 4 — Concave 3D `WheelStyle` & 4 Distinct Tire Types**
   - Rewrite [wheel_style.gd](file:///c:/Users/User/Desktop/DriftLine/scripts/cars/wheel_style.gd) to replace the factory wheel face cleanly (zero 2D stickers over old spokes) with concave 3D barrels, lug hubs, rotors, and calipers across all 6 rims × 5 colors.
   - Keep custom rim/tire tris strictly inside each car's total `≤ 2,000` budget (12-sided outer tread optimization on `offroad` & `mesh` variants so every wheel stays `≤ 155` tris).
   - Add distinct visuals for `street`, `sport` (slick + white sidewall arcs), `drift` (refined segmented cyan arcs), and `offroad` (full-width wrap-around A/T blocks).
5. **Phase 5 — `KitMesh` v2 & Re-bake All 207 Body Kits**
   - Upgrade [kit_mesh.gd](file:///c:/Users/User/Desktop/DriftLine/scripts/cars/kit_mesh.gd) to emit `car_trim` material IDs (satin carbon, matte trim, chrome tie-rods/exhaust tips, glowing F1 rain light), tapered/swan-neck wing uprights, louver bars, and bolted/vented widebody flare distinction.
   - Run `tools/gen_kits.gd` to rebake and `KitCheck`-verify all **207 kits** under `≤ 600` tris.
6. **Phase 6 — Paint Swatches, Shader Liveries & Decal Polish**
   - Recalibrate the 10 swatches and upgrade all 6 stripes + 12 King/Story liveries in [paint.json](file:///c:/Users/User/Desktop/DriftLine/data/paint.json) to object-space shader presets.
   - Drop `decal.gdshader` lift to `0.004 m` and add glossy vinyl + gold-foil shading.
   - Verify all 42 `atlas.png` decals still project cleanly on smooth-shaded curved bodies and v2 kits.
7. **Phase 7 — Re-bake 69 UI Car Thumbnails**
   - Run `tools/bake_car_thumbs.gd` so all `assets/ui/cars/*.webp` icons match the upgraded models and materials.
8. **Phase 8 — Focused Verification**
   - Run targeted GUT tests only (`test_car_glb.gd`, `test_kits.gd`, `test_setup_and_wheels.gd`, `test_paint.gd`, `test_decals.gd`).
   - Run one short perf capture comparing draw calls, primitive count, and FPS against the `calls_low.log` baseline (**92–122 draw calls, 60 FPS**).

---

## 4. Mockup Preview (Rendered in Blender 5.2)

> [!NOTE]
> These mockups were rendered directly from standalone 3D prototypes matching our proposed Godot Forward Mobile budgets and material model — **not** AI-painted concepts. Triangle counts stamped on each card are exact measured loop-triangle counts.
>
> *Two prototype notes to keep in mind for production:* (1) Under Blender's AgX tone mapper, the overhead studio reflection band reads slightly stronger/wider on flat roofs than it will with Godot's tuned 3-stop procedural reflection ramp; (2) in the wheel close-ups, `mesh` (`156`), `split_six` (`160`), `steelie` (`158`), and `offroad` (`186`) sit slightly over 155 tris/wheel (still `≤ 2,000` on a `1,200`-tri body, and easily trimmed under `155` using a 12-sided tread ring during Phase 4), and `sport`/`drift` sidewall arcs will be thinner, cleaner stripes in the final vertex/shader layout.

### Board 1 — Car Bodies: Before vs. After (All ≤ 2,000 Tris Total)
![Car Bodies Before vs After](/C:/Users/User/.gemini/antigravity/brain/52b436bd-6ef7-4a99-afd2-19f000da043a/mockup_01_bodies.png)

### Board 2 — Concave 3D Rims (6 Designs, 5 Colors) & 4 Tire Types
![Concave 3D Rims and 4 Tire Types](/C:/Users/User/.gemini/antigravity/brain/52b436bd-6ef7-4a99-afd2-19f000da043a/mockup_02_wheels.png)

### Board 3 — Body Kits on 31 Kensei: Stock → Minimal → Sport → Widebody (All ≤ 600 Tris/Kit)
![Body Kits on 31 Kensei](/C:/Users/User/.gemini/antigravity/brain/52b436bd-6ef7-4a99-afd2-19f000da043a/mockup_03_bodykits.png)

### Board 4 — Calibrated Paint Finishes, Flush Stripes, Earned Liveries & Real Decals
![Paint Finishes, Flush Stripes, Earned Liveries & Decals](/C:/Users/User/.gemini/antigravity/brain/52b436bd-6ef7-4a99-afd2-19f000da043a/mockup_04_paint_liveries.png)

---

## 5. Extra Ideas (Out of Scope — Listed Separately)

These are **not** included in the rework above to keep the goal tightly scoped, but could be worthwhile later:
- **Garage room sky/reflection probe upgrade:** Give the 3 garage rooms and dealer floor a subtle baked reflection texture so metallic paints respond accurately to the actual room lights.
- **Dynamic brake-rotor heat glow:** Slowly tint the new visible brake rotors orange-red during hard braking at night.
- **Visual camber/stance tweaks:** Subtle negative camber (`-3°` to `-5°`) visually applied on Widebody kits or Drift setups without altering physics.
- **Wet-track rain sheen boost:** Dynamically lower car clearcoat roughness slightly when `weather.gd` activates rain.
- **Interior roll-cage silhouette:** Simple 4-bar dark-painted tube frame visible inside the tinted cabin glass on Widebody/track-focused cars.

---

### Approval Needed Before Starting Phase 1
1. Do the overall proportions, smooth-by-crease shading, and clearcoat material look hit the target style you want for DriftLine?
2. Should the **12 earned King & Story liveries** use the multi-color object-space style shown on Board 4 (`King D`, `King B`, `King S`, `Story F`)?
3. Are you happy with the **concave 3D rim + visible brake rotor/caliper** look and the **carbon/chrome/rain-light body kit** upgrades?
4. Ready to proceed with **Phase 1 (foundation shaders & runtime pipeline)**, or would you like any tweaks to the mockup first?
