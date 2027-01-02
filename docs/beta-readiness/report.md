# DriftLine Android Beta Readiness Report

**Date:** 2026-12-31  
**Version audited:** `0.9.5` (Android `version/code=3`, Godot `4.8-stable`)  
**Target test devices:** Nubia Neo 5 5G, Tecno Spark 20 (target: 60 FPS on Low and Medium)  
**Test environment:** Windows 11 desktop (AMD Radeon 610M), Godot `v4.8.stable.official.6b1d9928d` headless + Forward Mobile Vulkan renderer. No physical Android phone was connected, so real-device frame rate, thermals, touch/tilt ergonomics, and OS call interruption could not be executed and are marked accordingly.

---

## 1. Verdict

**Verdict: Ready after fixes**

DriftLine is structurally impressive for a solo/indie mobile racer: the core physics, 74-car roster, 12-map pack, economy loop, roulette odds/pity math, replay director, UI accessibility audit, and offline/coming-soon gating are all remarkably solid.

However, **it should not be distributed to Android beta testers today** because of two hard blockers and several major issues verified during testing:

1. **Release APK export fails (Blocker):** `godot --headless --export-release "Android"` exits with code 1 (`Could not find release keystore, unable to export`), and the existing `apk/DRIFTLINE-0.9.5.apk` is signed with the `Android Debug` certificate (and is also stale—missing the uncommitted commentary, replay cameras, `42_gtr_widebody` kit, and motion blur shader). Shipping a debug-signed APK to beta testers forces an uninstall and **save-data wipe** when you later ship a release-signed build.
2. **Paid body kit lost on save reload (Blocker):** The newly added kit `42_gtr_widebody` ("Wolfpack GT" for car 42, Rennwolf) fails `Profile._is_kit_id()` (`get_slice_count("_") == 2`) on every save load, silently deleting the purchased kit from `owned_kits` and unequipping it from `equipped` when the app restarts.
3. **Vibration permission disabled (Major):** `export_presets.cfg` has `permissions/vibrate=false` on both Android presets while `Haptics` calls `Input.vibrate_handheld()` throughout racing, UI, and Settings ("Test vibration").
4. **Low-quality performance budget exceeded (Major):** `tools/perf_low.tscn` on **Low** quality failed the game's own `PERF_FAIL` guard on `city:downtown_loop` (**158 draw calls, 121,844 tris** vs. Low budget **100 draw calls / 120,000 tris** and hard limit **150**), and hit **124–126 draw calls** on `maple_switchbacks:full_mountain`. Low and Medium also default to **MSAA 2x** (`antialiasing: true`, `msaa: 2`, untouched by `StepDown`) and use a 295-line `cull_disabled` car paint shader, creating high risk on the Tecno Spark 20 (Helio G85 / Mali-G52 MC2).
5. **Rival camera-fade regression (Major):** Switching car bodies to `ShaderMaterial` (`car_paint.gdshader`) broke `CarController.set_camera_fade()`, which still casts materials to `BaseMaterial3D`. Rival cars no longer dither/fade when passing between the chase camera and the player (`test_chase_camera.gd` failed).

---

## 2. Results by Area

| # | Area | Result | Summary / Evidence |
|---|---|---|---|
| 1 | **Build and stability** | **Fail** | `--export-debug "Android"` succeeded (97.6 MB, 0 errors), but `--export-release "Android"` failed (exit 1: missing release keystore). 105 GUT test files executed (63 in full sweep + 42 in targeted beta batch): 6 test files failed (`test_badges`, `test_car_rating`, `test_chase_camera`, `test_save_seal`, `test_splash`, `test_ui_theme`), plus `validate_roster.gd` had 8 balance failures. Note: `tests/soak/ai_soak.gd` (10-lap soak across all routes) was **Not tested** due to time budget. |
| 2 | **New player experience** | **Pass (with caveats)** | `test_onboarding.gd`, `test_shop_tour.gd`, `test_tips.gd`, `test_story_card.gd`, `test_lessons.gd` all passed. Tutorial, 3 driving lessons, and 49-step Workshop/Garage tour have timeout/resume guards so they cannot softlock. Minor UX risk: the 49-step `ShopTour` has no Skip button and blocks Back, and step 33 text ("SPORT at level 8, PRO at level 18") omits the story gates in `data/unlocks.json`. Full interactive first-launch playthrough on phone: **Not tested**. |
| 3 | **Game modes** | **Pass (automated)** | `test_campaign.gd`, `test_king_touge.gd`, `test_police.gd`, `test_pursuit_ai_payout.gd`, `test_quests.gd`, `test_quest_balance.gd`, `test_time_trial.gd`, `test_tandem.gd`, `test_touge_highway.gd`, `test_daily_challenge.gd`, `test_replay_cameras.gd` (all 55 routes), `test_replay_play.gd`, `test_results.gd`, `test_event_select.gd` all passed. Manual end-to-end play of every mode/route on device: **Not tested**. |
| 4 | **Progression and economy** | **Fail** | `economy_sim.gd` (100 players, 69 cars, 12–20 races/car target) and `roulette_sim.gd` (100k spins, 10k packages, 10k 10-spins) passed. However, `test_car_rating.gd` failed (`Picador` costs more and has higher PR than `Vanguard` despite strictly worse stats), `validate_roster.gd` failed 8 category-identity checks, and `Roulette._apply()` does not stack `xp_boost_races` when rolled multiple times (e.g., in a 10-spin). |
| 5 | **Cars and customization** | **Fail** | All 74 car GLBs, 223 kit `.res` files, `car_models.json`, `cockpits.json`, decals, liveries, and `test_kits.gd` / `test_paint.gd` / `test_parts.gd` / `test_setup_and_wheels.gd` / `test_car_meshes.gd` passed. **Failed** because `42_gtr_widebody` is silently dropped on save reload, `test_chase_camera.gd` showed rival car camera-fade is broken on `ShaderMaterial`, and `test_badges.gd` failed on `4 Precinct minimal trunk on the plate`. |
| 6 | **Saves** | **Fail** | `test_save_roster.gd`, `test_six_slots_save.gd`, atomic `.tmp` + `.bak` fallback, HMAC seal, and v0→v16 migrations passed. **Failed** because `Profile._is_kit_id()` drops `42_gtr_widebody` on every reload, `Unlocks.owned_keys()` slices `42_gtr_widebody` incorrectly, `SaveSystem.clean()` does not guard non-Dictionary entries in `p.installed`, and `NOTIFICATION_APPLICATION_PAUSED` does not flush unsaved slider/tip state or pause active replays. Real Android OS kill / incoming call interruption: **Not tested** (no Android device). |
| 7 | **Controls, UI, and audio** | **Fail** | `test_ui_audit.gd` (16:9, 19.5:9, 21:9, tap targets, contrast, min font size), `test_landscape_screens.gd`, `test_hud_layout.gd`, `test_control_types.gd`, `test_settings_screen.gd`, `test_audio_preload.gd`, `test_music.gd`, `test_police_radio.gd`, `test_commentary.gd` all passed, and all 269 commentary + 113 police radio + 11 music files exist. **Failed** because `permissions/vibrate=false` breaks Android haptics, `test_ui_theme.gd` failed on 4 hard-coded Speedbreaker colors in `touch_controls.gd`, and `AudioManager._enable_loop()` discards its duplicated `AudioStreamWAV`. Physical touch/tilt feel and speaker loudness: **Not tested**. |
| 8 | **Performance** | **Fail (risks) / Not tested (on phones)** | `perf_low.tscn` on Low failed `PERF_FAIL` on `city:downtown_loop` (158 draw calls, 121.8k tris vs 100 / 120k Low budget) and exceeded draw-call budget on `maple_switchbacks:full_mountain` (126 calls). Map builds took 5.4–12.7 s on desktop CPU. MSAA 2x is on by default on Low/Medium, `car_paint.gdshader` uses `cull_disabled`, and `Prefs` auto-detect measures on the lightweight Hub instead of a 3D race. Fresh debug APK is 97.6 MB (release ~95.7 MB). Real FPS, memory, heat, and load times on Nubia Neo 5 5G and Tecno Spark 20: **Not tested**. |
| 9 | **Unfinished content** | **Pass** | Online mode (`OnlineScreen`, `RoomEvents`) is clearly labeled `COMING SOON` with all network actions disabled (`_soon_button`). Debug overlay, tuning panel, and `cmdline_user_args` are strictly gated behind `OS.is_debug_build()`. `UnlockAll` is isolated to the separate `Android Unlocked` preset (`com.alekchi.driftline.unlocked`). Only minor placeholder art remains (`add_marker` glowing cylinders for quest zones). |
| 10 | **Release readiness** | **Fail** | App icons, adaptive foreground/background/monochrome, splash, version (`0.9.5`, `version/code=3`), package ID (`com.alekchi.driftline`), `arm64-v8a`, and zero unnecessary permissions (`internet=false`) are clean. **Failed** due to missing release keystore (debug-signed APK), `permissions/vibrate=false`, and incomplete license/credits documentation (missing Kokoro-82M `bm_fable` commentary entry and unverified provenance/license for the 11 music `.ogg` tracks). |

---

## 3. Issues

### Blockers (must be fixed before beta)

#### B1. Android release APK export fails — no release keystore configured
- **Severity:** Blocker
- **Location:** `export_presets.cfg` (`preset.0`, `preset.1`), `apk/DRIFTLINE-0.9.5.apk`
- **Steps to reproduce:**
  1. Run `Godot_v4.8-stable_win64.exe --headless --path . --export-release "Android" "<out>/test_release.apk"`.
  2. Inspect `META-INF/ANDROIDD.RSA` inside `apk/DRIFTLINE-0.9.5.apk`.
- **Evidence:**
  - Export exited with code `1`:
    ```
    WARNING: Code Signing: Could not find release keystore, unable to export.
    ERROR: Project export for preset "Android" failed.
    ```
  - `apk/DRIFTLINE-0.9.5.apk` contains `META-INF/ANDROIDD.SF` and `META-INF/ANDROIDD.RSA` with certificate subject `CN=Android Debug`, and is stale (built before `commentary.json`, `replay_cameras.json`, `42_gtr_widebody.res`, and `motion_blur.gdshader` were added).
- **Suggested fix:** Generate a dedicated release/upload `.keystore` (stored outside the repo, backed up securely), configure `keystore/release`, `keystore/release_user`, and `keystore/release_password` (via Editor Settings or CI secrets), and export a fresh release APK with `--export-release "Android"`. Never distribute a debug-signed APK to beta testers if you want their saves to survive updates.

#### B2. Body kit `42_gtr_widebody` ("Wolfpack GT") is permanently deleted on every save reload
- **Severity:** Blocker
- **Location:** `scripts/logic/profile.gd:149-151`, `scripts/logic/profile.gd:289-291`, `scripts/logic/unlocks.gd:156`, `data/kits.json:226`
- **Steps to reproduce:**
  1. Own car 42 (`Rennwolf`) and buy/equip kit `42_gtr_widebody` ("Wolfpack GT") in Workshop > Body kits.
  2. Save and restart the game (`SaveSystem.load_profile()` -> `Profile.from_dict()`).
- **Evidence:**
  - `Profile._is_kit_id(id)` returns `id.get_slice("_", 0).is_valid_int() and id.get_slice_count("_") == 2`.
  - `"42_gtr_widebody".get_slice_count("_")` is `3`, so `_is_kit_id("42_gtr_widebody")` returns `false`.
  - `Profile.from_dict()` skips appending it to `p.owned_kits`, and lines 209–212 (`if eq[id] is String and p.owned_kits.has(eq[id])`) then also drop `p.equipped["42"]`.
  - In addition, `Unlocks.owned_keys()` (`scripts/logic/unlocks.gd:156`) uses `str(kit).get_slice("_", 1)`, yielding `"gtr"` instead of `"widebody"`.
- **Suggested fix:** Either validate kit IDs against `Config.kits_by_id` / allow `get_slice_count("_") >= 2` in `Profile._is_kit_id()` (and look up `Config.kits_by_id[kit].level` or `get_slice("_", get_slice_count("_") - 1)` in `Unlocks.owned_keys()`), OR rename the kit ID and `.res` file to a two-part ID (e.g. `42_gtrwidebody`) if two-part IDs are an invariant. Add a unit test saving and reloading `42_gtr_widebody`.

---

### Major (should be fixed before beta)

#### M1. Android `VIBRATE` permission is disabled, breaking all haptics on phones
- **Severity:** Major
- **Location:** `export_presets.cfg:184` (`preset.0`), `export_presets.cfg:448` (`preset.1`), `scripts/logic/haptics.gd:35,60`
- **Steps to reproduce:**
  1. Export Android APK with current `export_presets.cfg`.
  2. Install on Android, enable Vibration in Settings > Sound, and tap **Test vibration** or drift/crash in a race.
- **Evidence:**
  - `export_presets.cfg` sets `permissions/vibrate=false` on both presets.
  - `AndroidManifest.xml` inside `apk/DRIFTLINE-0.9.5.apk` does not declare `android.permission.VIBRATE`.
  - `Haptics` calls `Input.vibrate_handheld(s.ms, s.amp)` for button taps, drifts, bumps, and Settings > Sound > Test vibration.
- **Suggested fix:** Set `permissions/vibrate=true` in both Android presets in `export_presets.cfg`.

#### M2. Low quality exceeds draw-call and triangle budgets on `city:downtown_loop` and `maple_switchbacks`
- **Severity:** Major
- **Location:** `data/settings.json:103-130`, `scripts/maps/map_builder.gd:1215-1266`, `assets/shaders/car_paint.gdshader:4`, `scripts/prefs.gd:85-100`
- **Steps to reproduce:**
  1. Run `Godot_v4.8-stable_win64.exe --path . --fixed-fps 60 res://tools/perf_low.tscn -- tracks=city:downtown_loop,maple_switchbacks:full_mountain split=0 quality=low`.
- **Evidence:**
  - `city:downtown_loop` on **Low** triggered the engine's own `PERF_FAIL` error:
    ```
    PERF: 154 draw calls, 120563 primitives, 273 objects; caps smoke 14 skid 0 flame 10 spark 0, quality low, fps 60
    ERROR: PERF_FAIL city:downtown_loop: 154 draw calls, 120563 primitives (limits 150 / 400000)
    PERFLOW city:downtown_loop: max 158 draw calls, 121844 triangles (157/121k 158/121k 149/98k 140/119k)
    ```
    (Low budget in `data/settings.json` is `max_draw_calls: 100`, `max_tris: 120000`.)
  - `maple_switchbacks:full_mountain` on **Low** hit **126 draw calls** (`PERFLOW max 124 draw calls, 82,302 tris`).
  - Root contributors observed in logs and config:
    - Fragmented prop batching: `city:downtown_loop` created **389 `prop_multimeshes` for 767 props** on Low (and up to **772 `prop_multimeshes` for 1,307 props** on Medium/High), averaging < 2 instances per MultiMesh.
    - **MSAA 2x enabled by default on Low and Medium** (`"msaa": 2`, `"antialiasing": true`, and `Prefs.apply_config()` notes `# step-down never touches it`), which is expensive on the Tecno Spark 20's Mali-G52 MC2.
    - `assets/shaders/car_paint.gdshader` uses `cull_disabled` (2× fragment overdraw on every car) with a 295-line branching livery shader.
    - Map build times on desktop CPU reached **6.5–7.4 s on Low** and **10.0–12.7 s on Medium/High** (`city:bridge_run`, `maple_switchbacks:full_mountain`, `prairie_junction:county_road_run`), implying long loads on budget mobile CPUs.
    - `Prefs._process()` first-run auto-detect measures frame time on the lightweight Hub menu rather than a 3D race, so weak phones may stay on Medium until `StepDown` reacts mid-race.
- **Suggested fix:**
  1. Set `"msaa": 0` on the `"low"` preset in `data/settings.json` (and consider `"render_scale": 0.85` on Low), or allow `StepDown` to disable MSAA before offering 30 FPS.
  2. Coalesce `prop_multimeshes` by larger chunks/materials in `map_builder.gd` to bring `city:downtown_loop` under 100 draw calls on Low.
  3. Re-run `tools/perf_low.tscn` with `split=1` to pinpoint the top draw-call contributors and verify `PERF_FAIL` clears across all 12 maps.

#### M3. Rival cars no longer fade near the chase camera (`ShaderMaterial` regression)
- **Severity:** Major
- **Location:** `scripts/car_controller.gd:802-804`, `scripts/car_controller.gd:950-959`, `assets/shaders/car_paint.gdshader`, `assets/shaders/car_trim.gdshader`
- **Steps to reproduce:**
  1. Run `test_chase_camera.gd` (`test_rival_cars_fade_near_the_camera_and_the_player_does_not`).
  2. Or drive in Chase view while a rival car passes directly behind the player car / in front of the camera.
- **Evidence:**
  - `test_chase_camera.gd` failed:
    ```
    [Failed]: [-1] expected to equal [0]: at line 109
    [Failed]: [0] expected to equal [2]: at line 110
    ```
  - `CarGlb.make_paint_material()` and `make_trim_material()` return `ShaderMaterial`, not `BaseMaterial3D`, so `mi.get_active_material(s) as BaseMaterial3D` in `CarController.set_camera_fade()` is always `null` for all 74 roster cars.
  - Additionally, `CarFar.fit()` is appended to `_body_meshes` on line 804 *after* `set_camera_fade(true)` is called on line 802.
- **Suggested fix:** Add an `instance uniform vec2 fade = vec2(0.0);` distance-dither discard (matching `_extras` shaders) to `car_paint.gdshader` and `car_trim.gdshader`, update `set_camera_fade()` to set the `fade` instance shader parameter on `_body_meshes` (and call `set_camera_fade(true)` *after* appending `CarFar`), then update and re-run `test_chase_camera.gd`.

#### M4. App backgrounding / call interruption does not pause replays, flush pending saves, or pause menu music on focus loss
- **Severity:** Major
- **Location:** `scripts/main.gd:183-187`, `scripts/race/race_director.gd:2340-2342`, `scripts/audio_manager.gd`
- **Steps to reproduce:**
  1. Watch a race replay (`state == State.FINISHED`, `_replay != null`) and trigger `NOTIFICATION_APPLICATION_FOCUS_OUT` or `NOTIFICATION_APPLICATION_PAUSED` (e.g., incoming call overlay or switching apps).
  2. Or view a new tip (`Tips.dirty == true`) or drag a Settings slider (`_unsaved == true`) and background/kill the app on Android.
- **Evidence:**
  - `RaceDirector.pause_for_focus_loss()` returns early if `state == State.FINISHED`, so an active `ReplayPlayer` and `CommentaryPlayer` keep running in the background.
  - `main.gd` does not flush `Tips.dirty` or `SettingsScreen._flush()` on `NOTIFICATION_APPLICATION_PAUSED` (Android can terminate backgrounded processes without sending `NOTIFICATION_WM_CLOSE_REQUEST`).
  - `AudioManager` has no `_notification` handler for `NOTIFICATION_APPLICATION_FOCUS_OUT` / `NOTIFICATION_APPLICATION_PAUSED`, so menu music continues playing if Android sends focus-loss (e.g., call/overlay) before audio focus is revoked.
- **Suggested fix:** In `RaceDirector.pause_for_focus_loss()`, also pause `_replay` (`_replay.set_playing(false)`) when `_replay != null`. In `main.gd`'s `NOTIFICATION_APPLICATION_PAUSED` handler, flush `Tips.dirty` and save if dirty, and pause/resume `AudioManager` streams on focus loss/gain.

#### M5. `Picador` costs more and has higher PR than `Vanguard` despite strictly worse stats
- **Severity:** Major
- **Location:** `data/cars.json` (car `51` Picador vs car `73` Vanguard)
- **Steps to reproduce:**
  1. Run `test_car_rating.gd` (`test_no_car_is_a_worse_buy_than_a_cheaper_car_of_its_tier`).
- **Evidence:**
  - `test_car_rating.gd` failed: `Picador is no better than the cheaper Vanguard`.
  - `Picador` (Tier A): 394,000 DD / 1,970 Gold, PR **560**, accel `52`, top_speed `88` (309 km/h), handling `55`, grip `54`, boost `53`.
  - `Vanguard` (Tier A): 392,000 DD / 1,960 Gold, PR **558**, accel `54`, top_speed `92` (322 km/h), handling `55`, grip `54`, boost `53`.
- **Suggested fix:** Adjust `Picador` or `Vanguard` stats/pricing and re-run `tools/rate_cars.py` and `test_car_rating.gd` so no more-expensive car in a tier is strictly dominated by a cheaper one.

#### M6. Incomplete music & commentary license/attribution documentation
- **Severity:** Major
- **Location:** `assets/LICENSES.md`, `data/credits.json`, `assets/audio/music/*.ogg`, `assets/audio/commentary/*.ogg`
- **Steps to reproduce:**
  1. Inspect `assets/LICENSES.md`, `data/credits.json`, and Vorbis tags on all 11 files in `assets/audio/music/*.ogg`.
- **Evidence:**
  - `assets/audio/music/*.ogg` (11 tracks, ~25 MB total) contain only `encoder=Lavc... libvorbis` tags and no documented author, source, or license in `assets/LICENSES.md` or `data/credits.json`. (If these were generated via an AI music service or downloaded from a stock library, you must confirm commercial/beta distribution rights and any required attribution.)
  - `assets/audio/commentary/` (269 `.ogg` files generated with Kokoro-82M v1.0 voice `bm_fable`, Apache 2.0) is missing from `assets/LICENSES.md`, and neither police radio nor commentary Kokoro-82M Apache 2.0 attribution appears in `data/credits.json`.
- **Suggested fix:** Document the exact origin and license for all 11 music tracks in `assets/LICENSES.md` (and verify you hold commercial/beta rights), add Kokoro-82M `bm_fable` to `assets/LICENSES.md`, and add Kokoro-82M (Apache 2.0) attribution to `data/credits.json`.

---

### Minor (can wait until after beta starts)

#### m1. `Unlocks` pulls `Config` autoload into pure `scripts/logic/` dependency graph
- **Severity:** Minor
- **Location:** `scripts/logic/unlocks.gd:28`, `scripts/logic/decal_set.gd`, `scripts/logic/profile.gd`
- **Steps to reproduce:** Run `test_save_seal.gd` (`test_the_standalone_scripts_do_not_reach_an_autoload`) or run `tests/sim/economy_sim.gd` / `tests/sim/roulette_sim.gd` headless.
- **Evidence:** `test_save_seal.gd` failed on 7 logic scripts (`unlocks.gd`, `unlock_all.gd`, `campaign.gd`, `boards.gd`, `quests.gd`, `kit_shop.gd`, `stat_reader.gd`), and `economy_sim.gd` / `roulette_sim.gd` log `SCRIPT ERROR: Compile Error: Identifier not found: Config` in stderr before executing.
- **Suggested fix:** Pass `tiers` / `Config` data as parameters to `Unlocks` (or remove the `DecalSet.buy` -> `Unlocks` coupling from `Profile` loading) so `scripts/logic/` remains autoload-free.

#### m2. `4 Precinct` minimal body kit trunk badge position overlaps the license plate
- **Severity:** Minor
- **Location:** `assets/cars/Tier_F/04_Precinct.glb`, `assets/kits/4_minimal.res`, `data/badge_fixes.json`
- **Steps to reproduce:** Run `test_badges.gd` (`test_badges_sit_on_the_surface_of_every_car_and_kit`).
- **Evidence:** `test_badges.gd` failed: `ARRAY(["4 Precinct minimal trunk on the plate"]) != ARRAY([])`. (Maker badges are currently hidden via `badge_fixes.json` `"show": false`, so impact is limited to chrome `TrunkName` anchor placement on car 4 with the Minimal kit.)
- **Suggested fix:** Add a `trunk` offset for car `"4"` in `data/badge_fixes.json` (or adjust `4_minimal.res`) and re-run `test_badges.gd`.

#### m3. Roulette `xp_booster` does not stack when rolled multiple times
- **Severity:** Minor
- **Location:** `scripts/logic/roulette.gd:130-132`
- **Steps to reproduce:** Roll `xp_booster` twice during a 10-spin (or while `xp_boost_races > 0`).
- **Evidence:** `p.xp_boost_races = maxi(p.xp_boost_races, int(o.races))` grants 0 additional races on a second roll, wasting a paid Gold spin.
- **Suggested fix:** Change `maxi(p.xp_boost_races, int(o.races))` to `p.xp_boost_races += int(o.races)` (with a reasonable cap if desired).

#### m4. Speedbreaker button in `touch_controls.gd` hard-codes literal colors
- **Severity:** Minor
- **Location:** `scripts/ui/touch_controls.gd:162, 272, 274, 277`
- **Steps to reproduce:** Run `test_ui_theme.gd` (`test_no_screen_hard_codes_a_colour_or_font`).
- **Evidence:** `test_ui_theme.gd` failed with 4 literal colors (`Color("#6ef2ff")`, `Color(0.15, 0.72, 0.92, 0.55)`, `Color(0.25, 0.28, 0.34, 0.7)`, `Color("#4cebff")`, `Color("#7ce8ff")`), bypassing `UiTheme` and colorblind palettes.
- **Suggested fix:** Move those colors to `UiTheme` constants (with colorblind-safe variants).

#### m5. `AudioManager._enable_loop()` discards duplicated `AudioStreamWAV`
- **Severity:** Minor
- **Location:** `scripts/audio_manager.gd:147-153`
- **Steps to reproduce:** Call `AudioManager.load_sound()` on any `.wav` listed in `LOOPS` (currently all runtime race loops are `.ogg`, so this is latent, though `chopper_loop.wav` is also not in `LOOPS`).
- **Evidence:** Reassigning the parameter `s = w` inside `_enable_loop(s, sound)` does not modify the caller's local `s` in `load_sound()`, so the loop-enabled duplicate is discarded.
- **Suggested fix:** Have `_enable_loop()` return the `AudioStream` and assign `s = _enable_loop(s, sound)` in `load_sound()` and `load_rival_engine()`.

#### m6. `SaveSystem.clean()` assumes `p.installed[id]` is always a Dictionary
- **Severity:** Minor
- **Location:** `scripts/logic/save_system.gd:76-80`
- **Steps to reproduce:** Load an unsealed or manually corrupted save where `"installed": {"1": "bad"}` (non-Dictionary value).
- **Evidence:** `Profile.from_dict()` copies `d.installed` directly; `SaveSystem.clean()` then executes `var fitted: Dictionary = p.installed[id]`, which throws a runtime type error if `p.installed[id]` is not a `Dictionary`.
- **Suggested fix:** Check `if not p.installed[id] is Dictionary: p.installed.erase(id); continue` in `SaveSystem.clean()`.

#### m7. Category stat-identity balance drift (`validate_roster.gd`)
- **Severity:** Minor
- **Location:** `data/cars.json`
- **Steps to reproduce:** Run `Godot_v4.8-stable_win64.exe --headless --path . --script res://tests/validate/validate_roster.gd`.
- **Evidence:** 8 of 725 checks failed: Powerhouse top speed is below Touring (Tiers D, C, B, A) and Import (Tier C); Electric 0–100 km/h is slower than Touring (Tiers B, S) and Powerhouse (Tier B).
- **Suggested fix:** Either retune Powerhouse/Electric stats to match the CAR-01 design rule or update `validate_roster.gd` if the current tier balance is intentional.

#### m8. `ShopTour` is 49 unskippable steps and slightly out of date on part unlock copy
- **Severity:** Minor
- **Location:** `data/shop_tour.json:35`, `scripts/onboarding/shop_tour.gd`
- **Steps to reproduce:** Complete the tutorial + 3 driving lessons on a fresh install and enter the Hub.
- **Evidence:** `ShopTour` forces 49 sequential taps with no Skip option and blocks Android Back. Step 33 says `"SPORT at level 8, then PRO at level 18"`, whereas `data/unlocks.json` also requires story event `1-5` for Sport and `king:D` for Pro.
- **Suggested fix:** Update step 33 text to mention story progress, and consider either shortening the tour or adding a "Skip tour" button (especially for returning testers).

#### m9. Stale test assertions (`test_splash.gd` & `test_chase_camera.gd` save isolation)
- **Severity:** Minor
- **Location:** `tests/test_splash.gd:111`, `tests/test_chase_camera.gd:166`
- **Steps to reproduce:** Run `test_splash.gd` (with 2 Android presets in `export_presets.cfg`) and `test_chase_camera.gd` when `user://save.json` has `quality: "high"`.
- **Evidence:** `test_splash.gd` expects 7 icon paths but finds 12 across `preset.0` and `preset.1`; `test_chase_camera.gd::test_blob_shadows_are_drawn_by_day_only` fails when the local `save.json` is set to `High` (where `shadows=true` intentionally disables blob shadows).
- **Suggested fix:** Deduplicate icon paths (or filter to `preset.0`) in `test_splash.gd`, and force `medium`/`low` quality in `test_chase_camera.gd` before testing blob shadows.

#### m10. Minor IP/naming note & quest placeholder markers
- **Severity:** Minor
- **Location:** `data/liveries.json:33` (`"name": "Lancer"` on car 29 `Lanze`), `scripts/race/race_director.gd:2137` (`add_marker`)
- **Evidence:** Car 29 (`Lanze`, Halvorsen) has a livery named `"Lancer"`—generic enough as a word, though close to Mitsubishi Lancer if you want zero trademark ambiguity. Quest drop/pickup zones still use flat glowing cylinder/beacon placeholder meshes (`# Placeholder art.`).
- **Suggested fix:** Optionally rename livery `"Lancer"` to `"Cavalier"` or `"Joust"`, and replace quest marker cylinders with styled props post-beta.

---

## 4. Fix Order (Blockers & Major Issues)

1. **B1 — Configure release keystore & export a fresh release-signed APK:** Unblocks clean beta distribution and ensures testers won't lose saves on future updates.
2. **B2 — Fix `Profile._is_kit_id()` and `Unlocks.owned_keys()` for `42_gtr_widebody`:** Prevents permanent loss of a paid body kit on app restart.
3. **M1 — Enable `permissions/vibrate=true` in `export_presets.cfg`:** 1-line fix that unbreaks all Android haptics before you cut the beta APK.
4. **M3 — Restore rival camera-fade on `car_paint.gdshader` / `car_trim.gdshader` and `CarController.set_camera_fade()`:** Fixes a visible gameplay regression where rivals obscure the player's car in Chase view.
5. **M2 — Bring Low quality under draw-call/tri budgets & disable MSAA 2x on Low:** Essential before testing 60 FPS on Tecno Spark 20 and Nubia Neo 5 5G.
6. **M4 — Handle Android backgrounding/focus loss for replays, unsaved tips/settings, and audio:** Prevents audio/replay leaks during incoming calls and data loss on Android process kill.
7. **M5 — Fix `Picador` vs `Vanguard` pricing/PR inversion:** Quick data fix in `data/cars.json` + re-run `test_car_rating.gd`.
8. **M6 — Audit and document music track licenses + Kokoro-82M commentary credits:** Protects you legally before public/external beta distribution.

---

## 5. Phone Checklist (Nubia Neo 5 5G & Tecno Spark 20)

Test on **both** phones using a **fresh install** of the release-signed APK (after fixing B1, B2, M1–M4):

1. **Install & permissions:** Installs cleanly, shows correct name ("DriftLine") and adaptive/monochrome icon, asks for no unexpected permissions, and **Settings > Sound > Test vibration** actually vibrates.
2. **Fresh-install FTUE:** Play from cold boot through splash, prologue, control picker, tutorial, 3 driving lessons, ShopTour, first upgrade, and first race. Note if the 49-step ShopTour feels tedious or if any step gets stuck.
3. **60 FPS & thermals (Tecno Spark 20 priority):**
   - Run a 6-car race on `city:downtown_loop`, `city:bridge_run`, `maple_switchbacks:full_mountain`, and `midnight_bayline:bayline_loop` on **Low** and **Medium**.
   - Check frame smoothness (target 60 FPS), load times, and whether `StepDown` or the 30 FPS offer triggers.
   - Play continuously for 15–20 minutes and check for thermal throttling or excessive battery drain.
4. **Controls & HUD ergonomics:** Test **Arrows**, **Wheel** (normal + follow-thumb), and **Tilt** (including Pause > Set centre) in landscape, plus HUD layout editor, notch/punch-hole safe areas, and Small/Normal/Large text sizes.
5. **Audio balance:** Check engine vs. skid vs. music vs. police radio vs. Closed Circuit replay commentary at default volumes (speakers and headphones) for clipping or drowned-out voices.
6. **Interruptions & save persistence:**
   - Receive a real phone call (or lock screen + switch apps) during: (a) an active race, (b) a replay, and (c) the Workshop. Verify pause, audio mute/resume, and no stuck inputs on return.
   - Force-close the app from Recents after buying a car/part/kit (including `42_gtr_widebody` if unlocked) and verify everything persists on relaunch.
   - Install an updated APK with higher `version/code` over the existing install and confirm saves survive the update.
7. **Core modes spot-check:** Complete, lose, restart, and quit at least one Story race, one Tier King / Touge duel (plus Pink Slip screen), one Police Pursuit (arrest + escape), one Time Trial, one Daily Challenge, and one Closed Circuit replay with commentary.

---

## 6. Beta Tester Form (10 Questions)

1. **Device & graphics:** What phone model are you playing on, and which Graphics setting (Low / Medium / High) and Frame rate (30 / 60) did you use?
2. **Performance & heat:** Did the game feel smooth (close to 60 FPS), or did you notice stutters, slow loading screens, or your phone getting hot? If so, on which maps or modes?
3. **First 10 minutes:** How did the opening tutorial, driving lessons, and Workshop tour feel? Was anything confusing, too long, or frustrating?
4. **Controls & drifting:** Which steering mode did you use (Arrows, Wheel, or Tilt), and how did drifting, braking, and handbrake feel? Did any button feel too small, misplaced, or unresponsive?
5. **Visuals & readability:** Was all text readable on your screen, and did anything overlap with your camera notch/cutout or get cut off?
6. **Audio & vibration:** Were any sounds missing, annoying, too loud, or too quiet (engine, tyres, music, police radio, replay commentator), and did vibration feel right?
7. **Progression & difficulty:** Did earning Drift Dollars, upgrading parts, repairing damage, and unlocking new cars/tiers feel fair? Where did you feel stuck or hit a sudden difficulty spike?
8. **Modes & replays:** Which modes did you enjoy most and least (Story, Tier Kings, Police Pursuit, Time Trial, Daily Challenge, Side Quests, Replays)?
9. **Bugs & crashes:** Did you encounter any crashes, freezes, visual glitches, or lost progress (especially after switching apps, getting a call, or restarting the game)? Please describe what happened right before it.
10. **One thing to fix first:** If we could fix or improve just ONE thing before public launch, what should it be?
