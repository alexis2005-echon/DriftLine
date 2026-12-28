# Police Lag, Anti-Aliasing & Render Distance Investigation (Step 1)

**Date:** 2026-12-28  
**Branch audited:** `car-feel` (`375a5ed`, after REWORK Parts 1 & 2)  
**Engine:** Godot 4.8 stable (Mobile renderer, 60 Hz physics)  
**Test targets:** Nubia Neo 5 5G, Tecno Spark 20  
**Goal priority:** **A** (stable 60 FPS) → **C** (no render-distance popping/flicker) → **B** (normal anti-aliasing)

> **Note:** All timing numbers below come from **headless laptop runs** (no GPU rendering). They measure physics/CPU tick cost only and do not verify visual lag, jagged edges, or popping on phones.

---

## Summary

Our tests show that the large 40–130 ms freezes seen in headless logs are **not** caused by deterministic police chase events: patrol spawning, spike strips, roadblocks, and the helicopter are all cheap (under 0.15 ms on average), and the big spikes appeared at different times across runs while spiking every subsystem at once, pointing to background CPU/GC stalls on the laptop. What *is* real is that police chases add steady per-tick CPU work (patrol AI, traffic, and rivals), several crash/gutter effects are still constructed mid-race instead of during loading, and Low graphics exceeds its 100 draw-call budget largely due to unbatched HUD elements and high `prop_multimeshes` counts (~207–209). For visuals, most scenery lacks hysteresis margins, props and parked cars cull before fog reaches them, and automatic step-down shrinks view distance in one jump without pulling fog in to match. Finally, the race viewport currently has no anti-aliasing at all; on Godot 4.8's Mobile renderer, **MSAA 2×** (with an On/Off toggle in Settings) at the current 3D resolution scales is the safest option to smooth jagged edges without blurring the road or heavily hurting FPS.

---

## 1. Headless Police Sprint Measurements

Command run (3× per route, sequential):

```powershell
Godot_v4.8-stable_win64.exe --headless --path . --fixed-fps 60 -- mode=sprint track=<map:route> police=3 bot=1 quality=low
```

### Tick Totals

| Route | Run | Mean (ms) | p95 (ms) | p99 (ms) | Max (ms) | Worst tick |
| --- | ---: | ---: | ---: | ---: | ---: | --- |
| `midnight_bayline:midnight_run` | 1 | 4.13 | 7.36 | 11.16 | 87.05 | `t=8.25` (heat 0) |
| `midnight_bayline:midnight_run` | 2 | 3.30 | 4.67 | 6.53 | 17.48 | `t=0.02` (heat 0) |
| `midnight_bayline:midnight_run` | 3 | 4.06 | 8.17 | 11.99 | 71.11 | `t=132.78` (heat 3) |
| `ironhook_port:night_shift` | 1 | 4.89 | 8.02 | 11.22 | 25.36 | `t=115.13` (heat 3) |
| `ironhook_port:night_shift` | 2 | 6.55 | 13.43 | 27.55 | 73.91 | `t=95.32` (heat 3) |
| `ironhook_port:night_shift` | 3 | 5.05 | 9.24 | 14.32 | 129.68 | `t=68.32` (heat 2) |

### Mean Per-Tick Breakdown

| Section | Bayline (Runs 1–3) | Ironhook Port (Runs 1–3) | Notes |
| --- | ---: | ---: | --- |
| `guests` (total) | 1.45 – 1.78 ms | 2.08 – 2.85 ms | Largest share (~44% of tick) |
| └ `p_patrol` | 0.79 – 1.00 ms | 0.96 – 1.37 ms | Patrol car AI & steering |
| └ `p_hazard` | 0.01 – 0.02 ms | 0.02 – 0.03 ms | Spike strips / roadblocks |
| └ `p_air` | 0.05 – 0.06 ms | 0.09 – 0.13 ms | Helicopter fly/pose |
| `rivals` (3 cars) | 0.94 – 1.21 ms | 1.27 – 1.75 ms | ~29% of tick |
| `player` | 0.42 – 0.53 ms | 0.68 – 0.85 ms | ~13% of tick |
| `coll` (`_car_collisions`) | 0.06 – 0.07 ms | 0.08 – 0.11 ms | Car-to-car contacts |
| `hud` | 0.01 ms | 0.01 – 0.02 ms | HUD update |

### Key Observations

- **Worst-tick spikes are non-deterministic:** Across runs, peaks occurred at unrelated timestamps (heat 0, heat 2, heat 3). During bursts (e.g., Bayline run 3 `t=132.77–132.80`), every timed subsystem jumped 4–10× simultaneously. On Ironhook run 3 (`tot=129.68 ms`), timed code only accounted for `3.51 ms`.
- **Police events themselves are cheap:** `p_hazard` averages 0.01–0.03 ms and `p_air` averages 0.05–0.13 ms. Neither `spikes`, `block`, nor `chopper.arrive` caused repeatable hitches.
- **No mid-race `load()` calls** in `_physics_process`, `_patrol`, `_lay`, or `chopper.arrive`. Siren and chopper WAVs are loaded during setup/`_ready()`.
- **Mid-race object creation still present in `scripts/car_controller.gd`:**
  - `_bumper` (`MeshInstance3D` + `BoxMesh` + `StandardMaterial3D`) built on first hit at damage `level >= 2` (lines 169–179).
  - `_hurt_smoke` (`CPUParticles3D`) built on first hit at damage `level >= 3` (lines 182–185).
  - `_scrape` (`CPUParticles3D`) built on first gutter touch (lines 215–220).
- **Load-time error observed (6× per run):**  
  `ERROR: The object does not have any 'meta' values with the key 'rear_wheels'.`  
  Trace: `scripts/race/road_traffic.gd:77` → `scripts/car_controller.gd:612` (`_build_visual`).

---

## 2. Draw Calls on Low During a Chase

Known sample from `docs/REWORK_PROGRESS.md`: **156 draw calls** on Ironhook Low (budget: **100**).

Main contributors found by code/build audit:

- **Chunked prop MultiMeshes (`scripts/maps/map_builder.gd:998-1054`):**
  - `midnight_bayline:midnight_run`: **207** `prop_multimeshes` (`prop_count: 640`, `prop_kits: 8`)
  - `ironhook_port:night_shift`: **209** `prop_multimeshes` (`prop_count: 780`, `prop_kits: 15`)
- **Road and port `Label3D` nodes:**
  - Every closed exit creates its own `Label3D` (`scripts/maps/road_surface.gd:305-316`).
  - Port signs use `Label3D` (`scripts/maps/port_builder.gd:266, 488`).
  - Each car uses a `Label3D` name tag.
- **Port MultiMeshes (`scripts/maps/port_builder.gd:356, 366-367`):** `Containers`, `ContainersFar`, `CarPark`, `TruckPark`.
- **Cars during a chase (`scripts/car_controller.gd:865-866`):** body + wheels + decals/badges/trunk name (within `opponent_detail_m = 40`) + 2 unshaded light meshes (`headlight` + `beam`) + name tag.
- **Chopper (`scripts/race/chopper.gd`):** `_body`, `_rotor`, `_tail`, and at night `_pool` (`_beam` is High only).
- **HUD (`scripts/ui/`):** unbatched draws across `mini_map.gd`, `touch_controls.gd` (nitro ring arcs), `race_hud.gd` dividers, and `speed_gauge.gd` text/rect order.

---

## 3. Anti-Aliasing (Godot 4.8 Mobile Renderer)

- **Supported on Mobile:** MSAA 3D (`2×`, `4×`, `8×`), MSAA 2D, FXAA, Bilinear / FSR 1 3D scaling.
- **Not supported on Mobile (Forward+ only):** FSR 2, TAA, alpha-to-coverage.

### Comparison

| Option | Edge quality | Road sharpness | Mobile GPU cost | Recommendation |
| --- | --- | --- | --- | --- |
| Current (none, `render_scale` 0.6 / 0.75 / 0.9) | Jagged / crawling | Low on Low/Med | Baseline | Replace |
| FXAA only | Softens edges, weak vs shimmering | Slightly blurry | Low | Avoid as primary |
| **MSAA 2× at current `render_scale` (0.6 / 0.75 / 0.9)** | Clean geometry edges | Sharp | Low–Med (tile memory) | **Recommended start** |
| MSAA 2× at higher scale (0.7 / 0.85 / 1.0) | Cleaner | Sharper | Higher (+28–36% pixels) | Test on phones only if 60 FPS holds |

Per requirements: store `msaa` per preset in `data/settings.json`, apply in `Prefs.apply_config()`, add `Anti-aliasing: Off / On` in Settings, and ensure `StepDown` never toggles AA mid-race.

---

## 4. Render Distance & Popping/Flickering Audit

Current presets (`data/settings.json`):
- `scenery_m`: **220 / 350 / 500**
- `camera_far`: **260 / 390 / 540**
- `parked_m`: **150 / 220 / 260**
- `container_detail_m`: **40 / 70 / 120**
- `opponent_detail_m`: **40 / 60 / 90**

### Issues Found

1. **Abrupt step-down (`scripts/race/step_effects.gd:14-22`):**  
   When `step.level` hits `SCENERY` (3), `far_scenery` is multiplied by `far_mult = 0.7` in **one jump** (e.g., `220 → 154 m`, `350 → 245 m`, `500 → 350 m`) without updating `fog_depth_begin` / `fog_depth_end`.
2. **Missing hysteresis margins:**  
   Only terrain chunks (`scripts/maps/map_builder.gd:282`, 20 m) and cars (`scripts/cars/car_far.gd:22, 68`, 4 m) set `visibility_range_*_margin`. Missing on houses (`150 m`), city buildings (`320 m`), trees (`150 m`), maples (`70 m`), props (`110 / 250 m`), grass (`70 m`), water, `Containers` / `ContainersFar`, `CarPark` / `TruckPark`, `lamp_builder.gd`, `road_surface.gd`, `set_builder.gd`, `ridge_builder.gd`, `bridge_builder.gd`, `deck_builder.gd`, `stream_builder.gd`, and `view_ranges.gd`.
3. **Mismatched prop LOD AABBs (`scripts/maps/map_builder.gd:1023, 1050-1051`):**  
   `Props_*` and `PropsFar` have no `custom_aabb` and no `visibility_parent`, causing gaps or flicker at the switch distance.
4. **Cull distances shorter than fog end:**  
   `EnvPreset.for_quality()` (`scripts/logic/env_preset.gd:192-195`) already clamps `fog.end` to `scenery_m` and `fog.start` to `min(start, scenery_m * 0.6)`. However:
   - `PropsFar` uses `cull_m = 250 m` (`data/props.json:9`) on every preset (exceeds Low `220 m`, pops in clear air on Medium `350 m` and High `500 m`).
   - `CarPark` / `TruckPark` use `parked_m = 150 / 220 / 260 m` (`scripts/maps/port_builder.gd:356`), popping before fog ends on every preset.
   - `grass` (`70 m`), `road_surface` / `port_builder` labels (`160–250 m`), and `set_builder` rail (`260 m`).

---

## 5. `perf-flicker` Branch Review

Read-only inspection of commits `5a771da`, `b4c4ab7`, and `7fd3dc0`.

### Worth Copying

- **`5a771da`:**
  - Prop LOD hysteresis (`lod_margin_m`, `custom_aabb`, `visibility_parent`) in `data/props.json` and `scripts/maps/map_builder.gd`.
  - Road-safe Low terrain (`road_chunk_keys` + skirts) in `scripts/maps/map_builder.gd`.
  - Separated ground layer offsets/priorities (`skid_marks.gd`, `blob_shadow.gd`, `lamp_builder.gd`).
  - `tail_lamp_drawn()` in `scripts/car_controller.gd` for light streaks.
- **`b4c4ab7`:**
  - `HudMesh` batching (`hud_mesh.gd`, `mini_map.gd`, `touch_controls.gd`, `race_hud.gd`, `speed_gauge.gd`).
  - `_trim_parts()` in `scripts/car_controller.gd` (hide decals/badges/trunk name past 35 m; disable wheel shadows).
  - Baked `NoiseTex` (`scripts/vfx/noise_tex.gd`) to replace procedural shader noise (verify shader compatibility before copying).
  - Single short `SHADOW_ORTHOGONAL` shadow map (45 m) in `scripts/race/world_env.gd`.
- **`7fd3dc0`:**
  - `warm_up()` particle emitters behind loading screen in `scripts/car_controller.gd`.
  - `Changed` helper (`scripts/logic/changed.gd`) to skip unchanged clock updates.
  - Reused streak buffers in `scripts/vfx/light_streaks.gd`.

### Conflicts With Part 2 (Skip or Adapt)

- **`5a771da`:** `data/settings.json` sets `msaa: 0` on Low (conflicts with Goal B) and raises `render_scale` to `0.70 / 0.85 / 1.00` (untested on target phones). `prefs.gd` `apply_viewport()` conflicts with Part 2's `apply_config()` + `StepDown`.
- **`b4c4ab7`:** `adaptive_scale.gd` and `camera_far: 600` directly conflict with Part 2's `StepDown` (`scripts/logic/step_down.gd`) and `camera_far: 260 / 390 / 540`.
- **`7fd3dc0`:** `debug_overlay.gd` conflicts with Part 2's overlay metrics (ms, calls, triangles, 3D scale, step).

---

## 6. Proposed Fix Measures (Order: A → C → B)

| Goal | Cause | Status | Evidence | Fix | Expected gain | FPS cost | Risk |
| --- | --- | --- | --- | --- | --- | --- | --- |
| **A** | `_bumper`, `_hurt_smoke`, `_scrape` built mid-race | Measured (code) | `car_controller.gd:169-188, 215-220` | Pre-build hidden at car setup; warm up behind loading (`7fd3dc0` pattern) | Removes first-hit & first-gutter hitch | None | Low |
| **A** | Missing `rear_wheels` meta error on traffic cars | Measured | 6× load error at `road_traffic.gd:77` → `car_controller.gd:612` | Guard `get_meta("rear_wheels", [])` in `_build_visual` | Clean load, no error spam | None | Low |
| **A** | Excess draw calls on Low (156 vs 100 budget) | Measured (`REWORK_PROGRESS.md`) / Suspected breakdown | `prop_multimeshes`: 207–209 (`map_builder.gd:998-1054`); per-exit `Label3D` (`road_surface.gd:305-316`); unbatched HUD | Copy `HudMesh` batching + `_trim_parts` (`b4c4ab7`); audit/reduce prop MultiMesh draw calls on Low | Moves Low closer to 100 draw-call budget | Positive | Low–Med |
| **A** | Steady CPU cost of `guests` (`p_patrol` + traffic) & `rivals` | Measured | `guests` 1.45–2.85 ms/tick (~44%) | Keep Part 1 optimizations; optional follow-up: split suspect route rebuild if pursuit stutters | Smoother tick headroom on weaker CPUs | Positive | Low |
| **A** | Procedural shader noise per fragment | Suspected (GPU) | `perf-flicker` `b4c4ab7` | Cherry-pick `NoiseTex` after verifying shader parity | Lower fragment cost | Positive | Low |
| **C** | Step-down cuts `far_scenery` by `0.7` in one jump without fog sync | Measured (code) | `step_effects.gd:14-22` | Ramp scenery distance gradually per step and pull `fog_depth_begin/end` to match | Eliminates sudden pop-in on step-down | None | Low |
| **C** | Props lack `custom_aabb`, `lod_margin_m`, and `visibility_parent` | Measured (code) | `map_builder.gd:1023, 1050-1051` | Copy `5a771da` prop LOD hysteresis setup | Stops prop gap & LOD flicker | None | Low |
| **C** | Missing LOD hysteresis on trees, houses, city kits, containers, water | Measured (code) | Only terrain (`map_builder.gd:282`) and cars (`car_far.gd:22, 68`) have margins | Add `begin_margin` / `end_margin` (tunable in JSON) to LOD pairs | Eliminates LOD edge flickering | None | Low |
| **C** | `PropsFar` (250 m) and `parked_m` (150/220/260 m) pop before fog ends | Measured (code) | `props.json:9`, `port_builder.gd:356` | Align cull distances with `scenery_m` / fog or add distance fade | Hides scenery & parked-car pop-in | Small (Med/High) | Low |
| **C** | Low `terrain_step = 2` can poke through roads | Suspected (visual) | `perf-flicker` `5a771da` | Copy `road_chunk_keys` + skirts | Prevents ground clipping into roads | Very small | Low |
| **B** | Race viewport sets no AA on `car-feel` / `master` | Measured (code) | `prefs.gd:82-83` only sets `scaling_3d_scale` | Add `msaa` per preset in `data/settings.json`, apply in `Prefs.apply_config()`, add `Anti-aliasing: Off / On` in Settings (untouched by `StepDown`) | Smooth edges on cars, lines, fences, buildings | Low–Med | Low |

---

## 7. Next Steps (Awaiting Approval)

Once approved, Step 2 will run on a new branch named `police-lag` (no push, no merge of `perf-flicker`), applying one fix per commit in order **A → C → B**, verified with targeted GUT tests.

### On-Phone Verification Checklist (After Step 2)

Test on both **Nubia Neo 5 5G** and **Tecno Spark 20** (Low and Medium, night Ironhook Port + Bayline police chase):
1. Record overlay numbers (`FPS`, `ms`, `draw calls`, `triangles`, `3D scale`, `step`) before and after Heat 2/3.
2. Confirm no hitch on first heavy crash, first gutter touch, helicopter arrival, spike strip, or roadblock.
3. Check edges on cars, road lines, fences, and buildings with `Anti-aliasing: On` vs `Off`.
4. Confirm no sudden scenery jump or pop-in when step-down activates, and no flickering between LOD levels.
5. Verify the 30 FPS prompt still appears only if a device cannot hold 60 FPS after all step-down stages.
