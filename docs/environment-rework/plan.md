# DriftLine — Environment Rework Implementation Plan (ROI-Ordered)

> **Status:** Implemented 2026-12-30 (all four phases). The horizon, tutorial corn, trash bags and coastal cypress were corrected after the first pass. Do not run this plan again.
> Ordered from **highest visual improvement per performance & production cost** to lowest.

---

## Phase 1 — Zero-Cost Material, Palette & Bug Fixes
*Visual impact: Very High | Draw call delta: `0` | Triangle delta: `0` | Risk: Minimal*

1. **Separate copy-pasted environment presets** ([data/environments.json](file:///c:/Users/User/Desktop/DriftLine/data/environments.json))
   - Give `city`, `midnight_bayline`, and `ironhook_port` distinct day/dusk sky, fog, sun, and water palettes.
   - Replace `prairie_junction`'s tropical cyan creek water (`#52D6D2`/`#137C9F`) with rural Midwestern earthy teal-olive (`#5B8C7A`/`#294E4F`) and deepen its golden late-afternoon sun.
   - Differentiate base grass/turf between `suburban`, `coastal`, and `closed_circuit`.
2. **Fix guardrail normal lighting bug** ([road_surface.gd](file:///c:/Users/User/Desktop/DriftLine/scripts/maps/road_surface.gd#L331), [track.gd](file:///c:/Users/User/Desktop/DriftLine/scripts/track.gd#L541))
   - Replace `st.set_normal(Vector3.UP)` on vertical guardrail faces with outward horizontal normals.
   - Add alternating post/reflector vertex shading directly inside the existing ribbon mesh (`0` extra draw calls).
3. **Fix `maple_switchbacks` Tea House landmark mismatch** ([data/landmarks.json](file:///c:/Users/User/Desktop/DriftLine/data/landmarks.json#L23))
   - Switch `kit` from `summit_lookout` (Alpine stone) to `pass_teahouse` / `tea_house`.
4. **Expand `EnvMaterials.FAMILY` to all 147 prop kits** ([env_materials.gd](file:///c:/Users/User/Desktop/DriftLine/scripts/logic/env_materials.gd))
   - Map all remaining wood, straw, stone/masonry, metal/banded, and foliage kits (currently only 24 of 147 are mapped; 123 get `family = 0` with zero texture detail).
5. **Terrain vertex shading & rock color diversity** ([map_builder.gd](file:///c:/Users/User/Desktop/DriftLine/scripts/maps/map_builder.gd#L132-L195))
   - Replace hardcoded rock color `(0.46, 0.43, 0.41)` with per-map cliff palettes (limestone, sandstone, slate-granite, mossy grey).
   - Replace rigid north-south world-X barcode stripes (`stripe_m`) with subtle angled/patchwork field shading + low-frequency vertex mottling so even Low quality (`StandardMaterial3D`) avoids flat colored triangles.
6. **House tinting & biome-tinted grass** ([map_builder.gd](file:///c:/Users/User/Desktop/DriftLine/scripts/maps/map_builder.gd#L748), [map_builder.gd](file:///c:/Users/User/Desktop/DriftLine/scripts/maps/map_builder.gd#L1048))
   - Enable subtle instance color variation on `house_suburban` and tint `grass_tuft`/`fern_leaves` by map ground palette + season.
7. **Shader-enabled trees (Medium/High)** ([map_builder.gd](file:///c:/Users/User/Desktop/DriftLine/scripts/maps/map_builder.gd#L978-L985))
   - Move tree MultiMeshes from `_flat_material()` to `EnvMaterials.prop()` (or a lean `tree.gdshader`) for gradient shading, world variation, and upward-facing winter snow. Keep `_flat_material()` fallback on Low.

---

## Phase 2 — High-Impact Silhouette Upgrades (Horizon, Cornfields, Bushes & Roadside)
*Visual impact: Massive | Draw call delta: `+2` total | Triangle delta: `+6k to +12k` visible (Low stays well under `120k`)*

8. **360° Stylized Horizon Rings & Cloud Band** (new `scripts/maps/horizon_builder.gd` + [world_env.gd](file:///c:/Users/User/Desktop/DriftLine/scripts/race/world_env.gd))
   - Wire customized 2-layer horizon rings (`220–320 tris`, `1` draw call per map) starting from the unused pack GLBs (`BG_Hills_Layered_200m`, `BG_Mountains_Snow_200m`, `BG_Skyline_City_200m`) and simple custom rings for `prairie_junction`, `coastal`, `ironhook_port`, `dirt_rally`, `closed_circuit`.
   - Add 1 shared low-poly cloud ring (`~80–120 tris`, `1` draw call) dynamically tinted by `EnvPreset` sky/sun/dusk/night/weather uniforms.
   - Include sparse distant horizon window specks (`COLOR.a < 1.0`) for `city` and `midnight_bayline` at night.
9. **Tutorial Map Cornfields & Crop Rows** ([prop_kits.json](file:///c:/Users/User/Desktop/DriftLine/data/prop_kits.json), [set_builder.gd](file:///c:/Users/User/Desktop/DriftLine/scripts/maps/set_builder.gd))
   - Replace `corn_row` (`22 tris` wall+pyramids) with **clustered staggered corn stalks** (`~44 tris`, angled drooping leaf blades, darker furrow base AO, golden tassels).
   - Upgrade `wheat_row` (`~28 tris` undulating golden sheaf ridge) and `soy_row` (`~28 tris` faceted leafy mounds).
   - Align rows to **cardinal/field-edge axes** in `SetBuilder.rows()` instead of curving road tangents; add `1.5 m` grassy headland margin beside road ditches.
   - Enable `mm.use_colors = true` for row-to-row hue/value variation; add matching furrow striping on underlying crop-polygon terrain vertices so the `23 m` cutoff blends seamlessly.
   - Verify all 4 seasonal appearances (`spring` lime, `summer` emerald + gold tassels, `autumn` dry ochre, `winter` frosted stubble + snow mask).
10. **Faceted Bushes, Hedges, Flower Beds & Dune Tufts** ([prop_kits.json](file:///c:/Users/User/Desktop/DriftLine/data/prop_kits.json))
    - Replace box `hedge`/`verge_hedge` and flat-top cylinder `round_bush`/`scrub_bush`/`verge_*` with multi-lobe faceted cluster meshes (`~42–60 tris`).
    - Upgrade `flower_bed` (chamfered border + clustered diamond blossoms, `~64 tris`) and `dune_tuft` (arched sea-oats blades, `~32 tris`).
11. **Guardrail Styles, Chamfered Barriers, Brake Boards & Signs** ([road_surface.gd](file:///c:/Users/User/Desktop/DriftLine/scripts/maps/road_surface.gd), [road_dressing.gd](file:///c:/Users/User/Desktop/DriftLine/scripts/maps/road_dressing.gd), [map_builder.gd](file:///c:/Users/User/Desktop/DriftLine/scripts/maps/map_builder.gd))
    - Add map-themed guardrail profiles (Armco steel, concrete parapet, coastal/ridge timber post-and-rail).
    - Replace rectangle `barrier_mesh` with chamfered Jersey profile (`~24 tris`).
    - Replace red-cube `brake_post` with striped distance marker boards (`~22 tris`).
    - Scallop `closed_circuit` tyre walls in `RoadDressing._tyre_walls()` (alternating red/white recessed rims).
    - Add geometric raised glyphs to `warning_sign`, `road_sign`, `sign_arrow`, `billboard`, and `neon_sign` (100% original graphics, zero real brands).
    - Rework older boxy breakables (`hay_bale` → rounded strapped bale, `crate_stack` → braced crates, `tyre_stack` → hollow octagonal tyres, `concrete_barrier` → Jersey profile).

---

## Phase 3 — Regional Architecture, Landmarks & Lamp Families
*Visual impact: High | Draw call delta: `+0 to +3` per chunk on suburban/prairie/coastal | Triangle delta: `+4k to +10k` visible*

12. **Regional House Kits & Main Street Storefronts**
    - Add Midwestern Clapboard House (`prairie_junction`, `~240 tris`), Whitewashed Coastal Villa (`coastal`, `~220 tris`), Suburban Craftsman + Ranch variants (`suburban`, `~210–240 tris`), and Timber Ridge Chalet (`patchwork_ridge`, `~190 tris`). Preserve exact `solid` collision footprints!
    - Wire `Garage_Single.glb` (`114 tris`) into `suburban` yard scatter where space allows.
    - Give `storefront_a/b/c` three distinct roofline silhouettes (stepped brick parapet, peaked false-front, chamfered corner awning).
13. **Hero Landmark Rework** (`<= 250 tris` each, same `solid` AABBs)
    - `prairie_junction` & `dirt_rally`: true gambrel-roof `barn` with cupola (`~140 tris`), wrap-porch `farmhouse` (`~160 tris`), ribbed `grain_elevator` (`~190 tris`), pediment + clock cupola `courthouse` (`~240 tris`), octagonal-spire `white_church` (`~160 tris`), streamline retro `diner` (`~150 tris`).
    - `maple_switchbacks` & `patchwork_ridge`: upturned-eave `pass_teahouse` / `tea_house` with shoji glow (`~180 tris`); wire `Tunnel_Mouth.glb` (`200 tris`) into `mountain_pass`.
    - `closed_circuit` & `pinewood_ring`: wire `Control_Tower.glb` (`144 tris`), `Pit_Garage_6bay.glb` (`300 tris`), and rebuild cantilevered `grandstand` (`~190 tris`, lighter than the `2812-tri` pack GLB).
    - `ironhook_port`: replace raw `_box_mesh()` 1–4F `buildings_px` with sawtooth warehouse/office shed kits (`~110–140 tris`).
14. **Regional Street Lamps** ([lamp_builder.gd](file:///c:/Users/User/Desktop/DriftLine/scripts/maps/lamp_builder.gd), [data/street_lamps.json](file:///c:/Users/User/Desktop/DriftLine/data/street_lamps.json))
    - Split `street_lamp` into 5 themed kits (`64–80 tris` each): Urban Cobra, Heritage Coach Lantern, Coastal Arc Lamp, Mountain Timber Hooded Lamp, and Industrial Twin Flood Mast.
    - Keep identical pole height/reach metadata, light pool shaders, and `SmackIndex` post hitboxes.

---

## Phase 4 — Trees, Bridges, Port Set Pieces & Secondary Polish
*Visual impact: Medium-High | Draw call delta: `0` | Triangle delta: net neutral to `+3k`*

15. **Biome Tree Diversity & Silhouette-Matched Far LODs**
    - Add Cottonwood windbreak tree (`prairie_junction`), layered asymmetric Maple (`maple_switchbacks`, `patchwork_ridge`), and Coastal Cypress accent (`coastal`).
    - Replace `_tree_mesh()` stacked hex cones with low-tri silhouette-matched crowns (`24–40 tris`) so the `150 m` LOD swap is seamless.
    - Upgrade winter `bare_tree()` from flat 2D quads to tapered 3D branch prisms (`~68 tris`).
16. **Bridge, Viaduct & Port Shell Detailing** ([bridge_builder.gd](file:///c:/Users/User/Desktop/DriftLine/scripts/maps/bridge_builder.gd), [deck_builder.gd](file:///c:/Users/User/Desktop/DriftLine/scripts/maps/deck_builder.gd), [port_builder.gd](file:///c:/Users/User/Desktop/DriftLine/scripts/maps/port_builder.gd))
    - Add voussoirs, coping caps, keystones, and pier cutwaters to stone arches.
    - Add tapered H-pylons, cross-bracing, and haunches to arch/cable bridges; chamfered capitals to viaduct piers.
    - Add pitched truss ribs, angled ship prows, radar masts, and funnels to `PortBuilder._shell()` and `_ships()` (preserving `opening_m: [17, 8.5]`).
17. **Secondary World Polish** ([set_train.gd](file:///c:/Users/User/Desktop/DriftLine/scripts/race/set_train.gd), [map_life.gd](file:///c:/Users/User/Desktop/DriftLine/scripts/maps/map_life.gd), [ridge_builder.gd](file:///c:/Users/User/Desktop/DriftLine/scripts/maps/ridge_builder.gd))
    - Chamfered locomotive nose, octagonal wheels, crossbuck crossing sign & round red lenses on `SetTrain`.
    - Sleeker single-mesh low-poly shells for `PortBuilder` export lot cars/trucks (`~44–60 tris`).
    - Dihedral `bird`, sculpted `dog`, beveled `duck`, tapered `crowd_blob`, and lattice `windmill` blades.
    - Irregular wet/dry broken rim shading on `Potholes`.

---

## Estimated Budget Verification (Low / Entry-Level Android Target)

Target limits from [data/settings.json](file:///c:/Users/User/Desktop/DriftLine/data/settings.json): **`<= 100` draw calls, `<= 120,000` triangles** (`scenery_m: 200 m`, `grass_density: 0`, `shadows: false`).

| Representative Map | Est. Draw Calls (Current → Rework) | Est. Visible Tris on Low (Current → Rework) | Headroom vs. `120k / 100 DC` |
| :--- | :---: | :---: | :---: |
| **`prairie_junction`** (Tutorial) | `~54 → ~58` (`+2` horizon/cloud, `+2` storefronts/houses) | `~42k → ~58k` (`+5k` crops, `+6k` houses/landmarks, `+0.4k` horizon) | Comfortable (`~42% DC`, `~52% tris`) |
| **`midnight_bayline`** (Heaviest urban) | `~74 → ~76` (`+2` horizon/cloud) | `~72k → ~80k` (matched far LODs offset viaduct detail) | Safe (`~24% DC`, `~33% tris`) |
| **`ironhook_port`** (Heaviest industrial) | `~68 → ~71` (`+2` horizon/cloud, `+1` shed kit) | `~64k → ~73k` (`container.gdshader` unchanged) | Safe (`~29% DC`, `~39% tris`) |
| **`maple_switchbacks`** (Dense foliage) | `~62 → ~64` (`+2` horizon/cloud) | `~56k → ~64k` (lighter far tree LODs offset maple tiers) | Safe (`~36% DC`, `~47% tris`) |

*(All phases should be verified with the existing `tools/perf_low.tscn` and `tools/invisible_scan.tscn` harnesses after each phase is approved and built.)*

---

## Extra Ideas (Out of Core Scope — Optional)
- **GPU vertex wind sway** (Medium/High only, single `TIME` uniform) for corn clumps, grass, and broadleaf canopies.
- **Seasonal crop growth stages** on `prairie_junction` (short spring shoots, tall summer corn, dry autumn harvest, winter stubble).
- **Harbor navigation buoy blinkers** (`COLOR.a < 1.0` pulse) on `ironhook_port` and `coastal`.
- **Sweeping lighthouse light cone** (1 unshaded additive draw call on `coastal` at dusk/night).
- **Locomotive exhaust puff emitter** on `SetTrain` (capped `CPUParticles3D`, Medium/High).
- **Rain/storm roughness lift** on building roofs and stone walls (High only).
