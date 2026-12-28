# DRIFTLINE Fix Plan

**Date:** 2026-12-28
**Sources:** `docs/CRITIQUE_REPORT.md`, `docs/POLICE_LAG_INVESTIGATION.md`, `docs/REWORK_PROGRESS.md`
**Target phones:** Nubia Neo 5 5G, Tecno Spark 20

## How to read this plan

- Finding IDs, severity (`S2` / `S3` / `S4`), `CONFIRMED` / `LIKELY` / `OPINION` and `KNOWN` / `NEW` come from the critique report unchanged.
- **The sources describe different code states.** The critique and the investigation audited `car-feel` at `375a5ed`. `REWORK_PROGRESS.md` records later commits on branch `police-lag` (not pushed, not merged).
- Where `REWORK_PROGRESS.md` records later work on a finding, it is marked **REPORTED ON `police-lag`, UNVERIFIED**. This plan has not checked it, and none of it has been confirmed on a phone after those commits. Treat the finding as open until its acceptance criteria pass.
- Effort (S/M/L), risk, acceptance targets, the ordering inside each phase and the recommendations under Decisions are this plan's estimates, not report findings.

---

## 1. Executive summary

**Verdict:** DRIFTLINE is an ambitious, over-stuffed mobile drift racer. Its biggest problem is finishing, balancing and optimizing the systems it already has, not missing features.

**Ready for public testers: No.** It is ready for closed external testing only after all of these:

1. Low and Medium phone frame rate and draw calls are fixed.
2. Race anti-aliasing is enabled.
3. The `drift_dd_divisor` and trap-purchase economy bugs are fixed.
4. Export exclusions are fixed.
5. Controls and readability are validated on real Android hardware.

**Score overview:** average **4.0 / 10** over 15 criteria (5 = average released mobile racer). No score above 7 is allowed without device evidence.

| # | Criterion | Score |
| --- | --- | ---: |
| 1 | Driving and drift feel | 5 |
| 2 | Controls and camera | 4 |
| 3 | Rivals, police and traffic | 5 |
| 4 | Collisions and physics | 5 |
| 5 | Tracks and maps | 4 |
| 6 | Visuals and readability | 3 |
| 7 | HUD and menus | 5 |
| 8 | Onboarding and clarity | 3 |
| 9 | Progression, economy and balance | 2 |
| 10 | Modes, story and replay value | 5 |
| 11 | Audio and feedback | 4 |
| 12 | Performance | 3 |
| 13 | Stability, saves and fairness | 5 |
| 14 | Code and project health | 3 |
| 15 | Originality | 4 |

**Findings:** 9 × `S2`, 18 × `S3`, 7 × `S4`, plus `ECO-04` (soft-lock check, clean).

**Top priorities**

| Rank | ID | Sev | Problem |
| ---: | --- | --- | --- |
| 1 | ECO-01 | S2 | 111× drift-payout cliff and S-tier money explosion |
| 2 | PERF-01 | S2 | Draw calls over budget (Low 156 vs 100) |
| 3 | VIS-01 | S2 | No anti-aliasing in race view |
| 4 | VIS-02 | S2 | Step-down pop-in, no fog sync, no LOD hysteresis |
| 5 | ONB-01 | S2 | Tutorial omits core mechanics |
| 6 | ECO-02 | S2 | Trap purchases |
| 7 | PERF-02 | S2 | Mid-race object, emitter and SFX loading |
| 8 | PERF-03 | S2 | 51 MB of non-game media not excluded from the APK |
| 9 | STAB-01 | S3 | ObjectDB/resource leaks and `rear_wheels` errors |
| 10 | CODE-01 | S3 | Oversized scripts and repo bloat |

---

## 2. Phased roadmap

Order: Economy/Export → Hitches & Errors → Performance & Draw Calls → Render Distance/LOD → Anti-Aliasing → Onboarding/Polish → Optional Refactor/Cleanup.

### Before Phase 1

- Answer decision **D1** (branch and uncommitted changes). Phases 1, 5 and 6 touch files that currently have uncommitted edits.
- If you can, record a baseline on both phones with the checklist in section 4.

### Running targeted GUT tests

```powershell
$godot = "C:\Users\User\Desktop\Godot_v4.8-stable_win64.exe"
& $godot --headless --path . --script addons/gut/gut_cmdln.gd "-gtest=res://tests/test_economy.gd" -gexit
```

GUT always prints one harmless `SCRIPT ERROR` from its own `gut_loader.gd` at startup. `test_props` fails on `city_apartment_05f` until `CODE-03` is handled.

---

### Phase 1: Economy and Export

**Goal:** Drift pays a sensible share of the purse in every tier, no purchase is a trap, and the APK ships only game files.

| ID | Sev | Labels | Finding |
| --- | --- | --- | --- |
| ECO-01 | S2 | CONFIRMED, NEW | 111× drift-payout cliff (F→D) and S-tier money explosion |
| ECO-02 | S2 | CONFIRMED, NEW | Overpriced weaker cars; Budget Drift tyres identical to Stock |
| PERF-03 | S2 | CONFIRMED, NEW | 53 media files (51.07 MB) outside `assets/` not excluded from export |
| ECO-03 | S3 | CONFIRMED, NEW | Drift Wizard relies on 50-spin pity |
| MOD-02 | S3 | CONFIRMED, NEW | Drift goals jump widely within S tier |
| STAB-02 | S3 | CONFIRMED, NEW | Forward clock jump farms daily rewards |

`ECO-04` (repair and tyre soft-lock) was checked clean. Keep it that way while changing `data/tyres.json`.

**Files:** `data/economy.json`, `scripts/logic/economy.gd`, `scripts/race/race_director.gd` (drift payout, about line 1790), `data/cars.json`, `data/tyres.json`, `data/roulette.json`, `data/campaign.json`, `export_presets.cfg`, `scripts/game_state.gd`, `scripts/logic/daily_challenge.gd`. The reports do not name the roulette screen file.

**Tasks**

*ECO-01*
1. Agree the target drift share of the purse per tier (**D5**).
2. Add a failing test to `tests/test_economy.gd`: for each tier, a typical drift score pays inside the agreed band, and no score pays above the cap.
3. Smooth `drift_dd_divisor` in `data/economy.json` (now `F 2000, D 18, C 6.2, B 3.3, A 2.0, S 0.6`).
4. Add a tunable cap on drift DD as a share of the tier purse, applied where `drift_dd = roundi(points / divisor)` is computed.
5. Recheck the report's cases: F 3,000 pts, D 7,000 pts, S 50,000 pts, S Encore 115,000 pts.

*ECO-02*
1. Decide whether to move prices or stats (**D9**).
2. Fix `Komrad` (4,000 DD, PR 115) against `Tsubame` and `Kitsune`, `Baronet` against `Tenjin`, and `Condor` against `Hokuto`.
3. Give Budget Drift tyres a measurable gain over Stock in life or grip.
4. Add tests for both rules.
5. Recheck PR gates in the campaign after any PR change.

*ECO-03*
1. Apply **D7**: raise `natural_wizard` (now 0.001, published 2%) with a softer pity, or show the pity counter on the roulette screen.

*MOD-02*
1. Measure drift scores on each Encore route (bot and by hand).
2. Recheck goals `7-2` (80,000), `7-3` (9,000) and `7-6` (115,000), then the other chapter drift goals.

*STAB-02*
1. Apply **D6**. The report's direction is to accept this for offline play and document it before any leaderboard.

*PERF-03*
1. Search `scripts/`, `data/` and scenes for references into the folders to be excluded.
2. Add `docs/*`, `Claude outputs/*`, `Proposed-Cutscenes-NIS/*`, `_to_delete/*`, `tools/*`, `tests/*`, `specs/*` to `exclude_filter` (or add `.gdignore`).
3. Export a debug APK. List its contents and compare the size with the previous build.

**Acceptance criteria**

- Every tier's drift pay is inside the agreed band. F at 3,000 pts pays more than today's 2 DD. No S-tier score, including 115,000, exceeds the cap.
- Within a car category, a dearer car is never strictly worse than a cheaper one.
- Budget Drift differs from Stock Drift in at least one stat.
- The free patch to 40 HP still works.
- The APK contains nothing from the excluded folders, and the game starts and runs a race from that APK.

**Tests:** `test_economy.gd`, `test_car_rating.gd`, `test_tyre_grip.gd`, `test_parts.gd`, `test_shop.gd`, `test_campaign.gd`, `test_matchmaking.gd`, `test_car_health.gd`, `test_daily_challenge.gd`. `tests/sim/economy_sim.gd` and `tests/sim/roulette_sim.gd` are useful extra checks. No GUT test covers `exclude_filter`; verify by export.

**Dependencies:** D1, D5, D6, D7, D9. **Effort:** M. **Risk:** Med (PR changes move gates and matchmaking; export filter can drop a needed file).

---

### Phase 2: Hitches and Errors

**Goal:** No first-time stutter in a race, a clean log on load and exit.

| ID | Sev | Labels | Finding | Later status |
| --- | --- | --- | --- | --- |
| AUD-01 | S2 | CONFIRMED, NEW | `AudioManager.sfx()` calls `load()` lazily mid-race | No later work recorded |
| PERF-02 | S2 | CONFIRMED, PARTIAL KNOWN | Bumper, damage smoke and gutter sparks built mid-race | REPORTED ON `police-lag`, UNVERIFIED |
| STAB-01 | S3 | CONFIRMED, PARTIAL KNOWN | Exit leaks and 6× `rear_wheels` errors | `rear_wheels` REPORTED ON `police-lag`, UNVERIFIED; leaks: none recorded |
| PERF-04 | S3 | CONFIRMED, PARTIAL KNOWN | Steady police-chase CPU cost and long load stalls | Suspect route rebuild still 7–17 ms on one tick |

**Files:** `scripts/audio_manager.gd` (lines 89–123), `scripts/car_controller.gd`, `scripts/race/road_traffic.gd`, `scripts/race/race_director.gd` (loading). The reports name `LoadPacer` but not its file.

**Tasks**

1. *AUD-01:* List the common race sounds (crash, boost, horn, siren). Preload them at startup or behind the race loading screen. Add a test that they are cached before the race starts.
2. *PERF-02:* Run `test_police_lag.gd`. On both phones, watch the first heavy hit and first gutter touch. If any effect is still built mid-race, pre-build it hidden at car setup and warm it up behind loading.
3. *STAB-01:* Run `suburban:hilltop_loop`, `patchwork_ridge:forest_loop` and `suburban:pursuit` with `--verbose`. Confirm no `rear_wheels` errors. Trace each leaked object and resource (report baseline: 6, 5, and 15 plus 4 resources) and free it.
4. *PERF-04:* Profile `guests` (`p_patrol` and traffic) on a phone. If pursuit stutters, spread the suspect route rebuild over more ticks. Break up heavy `LoadPacer` chunks.

**Acceptance criteria**

- No visible hitch on first crash, gutter touch, siren, horn or helicopter arrival on either phone.
- Zero `rear_wheels` errors. Zero ObjectDB or resource leak warnings at exit on the three routes.
- Longest load stretch without a frame is below the laptop baseline of 469–1,077 ms.

**Tests:** `test_police_lag.gd`, `test_car_health.gd`, `test_police.gd`, `test_race_loading.gd`, `test_engine_audio.gd`, `test_feedback.gd`, `test_traffic.gd`.

**Dependencies:** D1. **Effort:** M. **Risk:** Low to Med (leak fixes can free something still in use).

---

### Phase 3: Performance and Draw Calls

**Goal:** Stable 60 FPS on Low and Medium on both phones, within draw-call budgets.

| ID | Sev | Labels | Finding | Later status |
| --- | --- | --- | --- | --- |
| PERF-01 | S2 | CONFIRMED, KNOWN | Low 156 draw calls (budget 100); High 175–270 (budget 200) and up to 790k triangles (400k) | Laptop after fixes: Low 114–119, High 159–161. Low still over |
| UI-02 | S3 | LIKELY, KNOWN | Unbatched HUD draws | HUD batching REPORTED ON `police-lag`, UNVERIFIED |
| AI-03 | S4 | LIKELY, KNOWN | Pursuit traffic capped at 5 of 12 | Keep the cap until there is headroom |

**Files:** `scripts/maps/map_builder.gd` (998–1054), `scripts/maps/road_surface.gd` (305–316), `scripts/maps/port_builder.gd`, `scripts/car_controller.gd`, `scripts/race/chopper.gd`, `scripts/ui/race_hud.gd`, `scripts/ui/mini_map.gd`, `scripts/ui/touch_controls.gd`, `scripts/ui/speed_gauge.gd`, `hud_mesh.gd`, `data/settings.json`.

**Tasks**

1. Record phone numbers first (section 4). Laptop figures do not prove phone FPS.
2. Confirm the HUD batching and far-car part trimming are in the build you test.
3. Attribute the remaining Low draw calls (prop MultiMeshes, `Label3D`, cars, HUD) by switching each group off in turn.
4. Merge or cap `Label3D` closed-exit and port signs.
5. Reduce prop MultiMesh and kit fragmentation on Low (207 on Bayline, 209 on Ironhook). Bigger chunks pop more, so recheck Phase 4 afterwards.
6. Trim far-car details further if cars are still a large share.
7. Keep High-only extras off Low and Medium.
8. Raise pursuit traffic only if headroom remains after 1–7.

**Acceptance criteria**

- Low ≤ 100 draw calls in an Ironhook night police chase.
- High ≤ 200 draw calls and ≤ 400k triangles.
- Low and Medium hold 60 FPS on both phones through Heat 3, and the 30 FPS prompt does not appear.

**Tests:** `test_police_lag.gd`, `test_rework_part2.gd`, `test_step_down.gd`, `test_hud_layout.gd`, `test_race_hud.gd`, `test_road_surface.gd`.

**Dependencies:** Phone baseline; D4; cut-list item "High preset extras". **Effort:** L. **Risk:** Med.

---

### Phase 4: Render Distance and LOD

**Goal:** No sudden pop-in, no LOD flicker, no ground through roads.

| ID | Sev | Labels | Finding | Later status |
| --- | --- | --- | --- | --- |
| VIS-02 | S2 | CONFIRMED, KNOWN | Abrupt step-down, no fog sync, missing hysteresis, early cull | REPORTED ON `police-lag`, UNVERIFIED (5% steps with fog, hysteresis, parked cars 220/350/500 m) |
| MAP-02 | S3 | LIKELY, KNOWN | Low terrain coarsening can poke through roads | REPORTED ON `police-lag`, UNVERIFIED |

**Files:** `scripts/race/step_effects.gd`, `scripts/maps/map_builder.gd`, `scripts/maps/port_builder.gd`, `scripts/logic/env_preset.gd`, `data/props.json`, `data/settings.json`.

**Tasks**

1. Run the tests below on the branch you will ship.
2. Drive Ironhook, Bayline and Patchwork on Low, Medium and High on both phones. Watch LOD boundaries, parked cars, far props, step-down moments, and road crests and slopes.
3. For anything that fails, apply the investigation's fix: ramp `far_scenery` in small steps with matching `fog_depth_begin/end`; add JSON-tunable `begin_margin` / `end_margin`; give `Props_*` / `PropsFar` a `custom_aabb` and `visibility_parent`; align cull distances with fog; keep terrain fine under road chunks with skirts.
4. Do not copy `perf-flicker`'s `adaptive_scale.gd` or `camera_far: 600`; both conflict with `StepDown`.

**Acceptance criteria**

- No visible scenery jump when step-down fires.
- No flicker when driving back and forth across an LOD threshold.
- Nothing solid disappears in clear air before the fog ends.
- No terrain through asphalt on Low.

**Tests:** `test_police_lag.gd`, `test_rework_part2.gd`, `test_step_down.gd`, `test_env_presets.gd`, `test_fog_and_loads.gd`.

**Dependencies:** D1; Phase 3 if prop chunks change. **Effort:** S to verify, M if rework is needed. **Risk:** Low.

---

### Phase 5: Anti-Aliasing

**Goal:** Clean edges on cars, road lines, fences and buildings without losing 60 FPS.

| ID | Sev | Labels | Finding | Later status |
| --- | --- | --- | --- | --- |
| VIS-01 | S2 | CONFIRMED, KNOWN | No anti-aliasing in race view on any preset | REPORTED ON `police-lag`, UNVERIFIED (MSAA 2× with a switch; 3D resolution now 100% on every preset) |

`REWORK_PROGRESS.md` says edges still looked pixelated with MSAA on the first phone test, so 3D resolution went back to 100% (from 60 / 75 / 90%). Step-down may lower it to 85%. That draws up to 2.8 times as many pixels on Low, and frame rate has not been checked on a phone.

**Files:** `scripts/prefs.gd`, `data/settings.json`, `scripts/ui/settings_screen.gd`, `scripts/logic/step_down.gd`.

**Tasks**

1. Run the tests below.
2. On both phones, compare `Anti-aliasing: On` and `Off` on Low and Medium. Record `FPS`, `ms` and `3D scale`.
3. Confirm the switch persists after an app restart and step-down never toggles it.
4. Decide **D4** from the numbers.
5. If MSAA is missing from the build: store `msaa` per preset, apply it in `Prefs.apply_config()`, and add the Off/On switch. Do not use FSR 2, TAA or alpha-to-coverage; the Mobile renderer does not support them.

**Acceptance criteria**

- Edges are visibly smoother with AA On.
- 60 FPS holds on Low and Medium at the chosen 3D scale.
- The switch persists, and step-down leaves it alone.

**Tests:** `test_police_lag.gd`, `test_settings.gd`, `test_settings_screen.gd`, `test_step_down.gd`.

**Dependencies:** D1, D4; phone numbers from Phase 3. **Effort:** S. **Risk:** Med (fill rate on entry phones).

---

### Phase 6: Onboarding and Polish

**Goal:** New players understand the systems; feel, fairness and readability are checked by hand.

#### 6A: Onboarding, HUD, readability, controls

| ID | Sev | Labels | Finding |
| --- | --- | --- | --- |
| ONB-01 | S2 | CONFIRMED, NEW | Tutorial ignores most game systems |
| VIS-03 | S3 | LIKELY, KNOWN | Night, rain, fog and lights-off readability untested on phones |
| CTL-01 | S3 | LIKELY, KNOWN | Touch, tilt, wheel and 5 camera views untested by hand |
| UI-01 | S4 | CONFIRMED, KNOWN | Tyre type name missing from race HUD |

**Files:** `data/tutorial.json`, `scripts/ui/race_hud.gd`.

**Tasks**

1. *ONB-01:* Write one-line, non-blocking tips shown the first time each becomes relevant: brakes/reverse, PR gates, 6 part slots, tyre types and wear, health and damage steps (−5% / −10% / −15%), paid repair and free patch to 40, blind attack, gutter runs. Skip tips for anything removed by the cut list.
2. *UI-01:* Show a one-word tyre tag next to `TYRES %` or on the ready screen.
3. *VIS-03:* Check Ironhook night, Bayline night and Patchwork `morning_fog` at 50% brightness.
4. *CTL-01:* Play all 3 control schemes and all 5 camera views on both phones, including tight corners and raised port roads. Log each problem before changing anything.

**Acceptance:** A new player can say why their car is slower after damage or tyre wear. Each tip appears once. Road edges and hazards are readable in the four dark or foggy cases. No accidental taps or blocked views remain unlogged.

**Tests:** `test_onboarding.gd`, `test_tutorial_prairie.gd`, `test_race_hud.gd`, `test_hud_layout.gd`, `test_control_types.gd`, `test_chase_camera.gd`, `test_camera_maps.gd`.

**Dependencies:** D2; `race_hud.gd` has uncommitted edits (D1). **Effort:** M. **Risk:** Low.

#### 6B: Feel, AI, physics, content

| ID | Sev | Labels | Finding |
| --- | --- | --- | --- |
| DRV-01 | S3 | LIKELY, KNOWN | Feel, tier contrast and upgrade impact unverified on device |
| AI-01 | S3 | CONFIRMED, NEW | Heavy reliance on hidden speed and catch-up modifiers |
| AI-02 | S3 | LIKELY, KNOWN | Race pursuit tuned with a bot taking 0–1 of 4 suspects |
| PHY-01 | S3 | LIKELY, KNOWN | 6-point sweep can miss thin obstacles mid-side |
| PHY-02 | S3 | CONFIRMED, KNOWN | Potholes plus walls wreck cars on Patchwork and Ironhook |
| MAP-01 | S3 | CONFIRMED, NEW | `patchwork_ridge:forest_loop` feels empty |
| MOD-01 | S3 | OPINION, NEW | Feature sprawl dilutes polish |
| AUD-02 | S4 | LIKELY, NEW | Audio and haptics untested on phone speakers |
| ORI-01 | S4 | CONFIRMED, NEW | Car roster closely mirrors real models |

**Files:** `data/ai.json` (55–61), `scripts/race/police_chase.gd` (194–195), `data/feedback.json`, `data/cars.json`, `data/campaign.json`, `data/quests.json`. The reports do not name the files for the body sweep or the forest loop layout.

**Tasks**

1. *DRV-01:* Manual passes across F, C and S tiers, stock and upgraded, uphill, downhill and jumps.
2. *AI-02:* Play `4-4`, `5-5` and `6-5`; tune suspect health or timer if `bust: 4` is unfair.
3. *AI-01:* After playtests, tighten `rubber_band`, `catch_up`, `flee` and patrol push (**D8**).
4. *PHY-02:* Compare pothole (2 HP), police bump and wall damage against race length.
5. *PHY-01:* Only if clipping reproduces, add side-midpoint sweep points or a segment check.
6. *MAP-01:* Add 1–2 landmarks if the loop stays in rotation, then recheck draw calls.
7. *AUD-02:* Listen to a full police chase on both phones; adjust `data/feedback.json`.
8. *MOD-01:* Apply the cut list (**D2**).
9. *ORI-01:* Keep dev reference fields out of UI and marketing; silhouette changes are optional (**D10**).

**Acceptance:** Each item above is either fixed or recorded as "played, acceptable". Race pursuits are winnable by hand. Normal driving does not end in `WRECKED` without repeated mistakes.

**Tests:** `test_drift_feel.gd`, `test_police.gd`, `test_pursuit_ai_payout.gd`, `test_rival_ai.gd`, `test_body_walls.gd`, `test_walls.gd`, `test_car_health.gd`, `test_landmarks.gd`, `test_new_maps.gd`.

**Dependencies:** Phases 1 to 5, so tuning happens on final frame rate and economy. **Effort:** L. **Risk:** Med.

---

### Phase 7: Optional Refactor and Cleanup

**Goal:** Smaller, safer codebase and repo. None of this blocks testers.

| ID | Sev | Labels | Finding |
| --- | --- | --- | --- |
| CODE-01 | S3 | CONFIRMED, NEW | Oversized scripts (`race_director.gd` 2,997 lines) |
| CODE-02 | S3 | CONFIRMED, NEW | ~291 MB of APKs and backups in the project |
| CODE-03 | S4 | LIKELY, KNOWN | `city_apartment_05f` is 320 triangles (cap 300) |
| STAB-03 | S4 | CONFIRMED, NEW | `SaveSeal` uses a hardcoded salt |
| STAB-04 | S4 | LIKELY, NEW | Migration steps ordered backwards for v1–v5 |

**Files:** `scripts/race/race_director.gd`, `scripts/ui/race_hud.gd`, `scripts/maps/map_builder.gd`, `scripts/car_controller.gd`, `scripts/cars/kit_mesh.gd`, `scripts/cutscenes/cutscene_player.gd`, `scripts/ui/shop_screen.gd`, `scripts/logic/save_seal.gd`, `scripts/logic/save_system.gd`, `apk/`, `Claude outputs/`, `_to_delete/`, `.godot/*.tgz`, `docs/`.

**Tasks**

1. *CODE-03:* Remove 20 triangles from the mesh, or raise the cap on purpose.
2. *CODE-02:* Apply **D3**.
3. *CODE-01:* Split `race_director.gd` one helper at a time (setup/loading, traffic/police, HUD sync, finish/results), one commit each, with no behaviour change.
4. *STAB-04:* Sort migration blocks ascending when next touching `SaveSystem`, with an old-save test first.
5. *STAB-03:* No code change for offline play. Never trust the local signature for online features (**D6**).

**Acceptance:** Full GUT suite passes. Old saves load unchanged. Repo no longer holds APKs or backups.

**Tests:** `test_props.gd`, `test_save_seal.gd`, `test_save_roster.gd`, `test_six_slots_save.gd`, then the full suite after each refactor step (`-gdir=res://tests -ginclude_subdirs -gexit`).

**Dependencies:** D1, D3. **Effort:** L. **Risk:** Med (refactor), Low (rest).

---

## 3. Decisions needed from you

| ID | Question | Recommendation |
| --- | --- | --- |
| D1 | Which branch do fixes start from, and what happens to `police-lag` and the uncommitted changes? | Commit or set aside the current edits, test `police-lag` on phones, then merge it before new work. |
| D2 | Which cut-list items do you approve (section 5)? | Approve the Truck Drift, Taxi/Gymkhana and High-extras items first. |
| D3 | Delete or move the APKs, backups and archives (~291 MB)? Deletion cannot be undone for untracked files. | Move them outside the repo; delete later. |
| D4 | After testing MSAA 2× on phones, keep `render_scale` at 100% on Low or lower it? | Keep 100% only if Low holds 60 FPS; otherwise lower Low alone and compare edges. |
| D5 | What share of the purse should drifting pay in each tier, and what is the cap? | One similar share for all tiers, with a hard cap. |
| D6 | Online and clock-exploit policy (`STAB-02`, `STAB-03`)? | Accept for offline play, document it, and require server time and server checks before any leaderboard. |
| D7 | Roulette Wizard: raise natural odds or show the pity counter? | Show the counter first; it changes no economy numbers. |
| D8 | How much catch-up may rivals and police use? | Decide after real-player tests; bound it tightly. |
| D9 | Fix trap purchases by price or by stats? | Price first; it does not move PR gates. |
| D10 | Exaggerate car silhouettes for originality? | Postpone. |

---

## 4. Real-phone QA checklist

Use the debug overlay. Run Low and Medium with a night police chase. Write the values in the blank cells.

### Nubia Neo 5 5G

| Scenario | FPS | ms | draw calls | triangles | 3D scale | step |
| --- | --- | --- | --- | --- | --- | --- |
| Low, `ironhook_port:night_shift`, before Heat 2 | | | | | | |
| Low, `ironhook_port:night_shift`, Heat 2–3 | | | | | | |
| Low, `midnight_bayline:midnight_run`, Heat 2–3 | | | | | | |
| Medium, `ironhook_port:night_shift`, Heat 2–3 | | | | | | |
| Medium, `midnight_bayline:midnight_run`, Heat 2–3 | | | | | | |

- [ ] FPS and step-down numbers recorded
- [ ] 30 FPS prompt appears only after all step-down stages fail to hold 60 FPS
- [ ] Controls: Tap, Wheel, Tilt (cramping, accidental touches, camera button while steering)
- [ ] All 5 camera views on raised roads, ramps, tunnels, tight corners
- [ ] Readability: night, rain, `morning_fog`, lights-off blind attack at ~50% brightness
- [ ] Edges with AA On and Off
- [ ] No LOD flicker, no scenery jump on step-down, no terrain through roads
- [ ] No hitch: first crash, first gutter, siren, horn, helicopter, spike strip, roadblock
- [ ] Speaker mix and haptics
- [ ] Notch clearance, no truncated text, touch targets, Android back on every room and dialog
- [ ] Background or kill mid-race, mid-purchase, mid-roulette: save intact, no lost or double rewards
- [ ] Installed size of a fresh APK

### Tecno Spark 20

| Scenario | FPS | ms | draw calls | triangles | 3D scale | step |
| --- | --- | --- | --- | --- | --- | --- |
| Low, `ironhook_port:night_shift`, before Heat 2 | | | | | | |
| Low, `ironhook_port:night_shift`, Heat 2–3 | | | | | | |
| Low, `midnight_bayline:midnight_run`, Heat 2–3 | | | | | | |
| Medium, `ironhook_port:night_shift`, Heat 2–3 | | | | | | |
| Medium, `midnight_bayline:midnight_run`, Heat 2–3 | | | | | | |

- [ ] FPS and step-down numbers recorded
- [ ] 30 FPS prompt appears only after all step-down stages fail to hold 60 FPS
- [ ] Controls: Tap, Wheel, Tilt (cramping, accidental touches, camera button while steering)
- [ ] All 5 camera views on raised roads, ramps, tunnels, tight corners
- [ ] Readability: night, rain, `morning_fog`, lights-off blind attack at ~50% brightness
- [ ] Edges with AA On and Off
- [ ] No LOD flicker, no scenery jump on step-down, no terrain through roads
- [ ] No hitch: first crash, first gutter, siren, horn, helicopter, spike strip, roadblock
- [ ] Speaker mix and haptics
- [ ] Notch clearance, no truncated text, touch targets, Android back on every room and dialog
- [ ] Background or kill mid-race, mid-purchase, mid-roulette: save intact, no lost or double rewards
- [ ] Installed size of a fresh APK

---

## 5. Cut / postpone list

Feature, action and reason are copied from the critique report. The priority order is this plan's.

| Priority | Feature | Action | Reason |
| ---: | --- | --- | --- |
| 1 | **High preset extras (height fog, 3D LUT grade, chopper beam)** | **Postpone on Low/Med** | Keep strictly High-only; do not spend optimization time rescuing High before Low/Medium hold steady 60 FPS. |
| 2 | **Truck Drift** (`q_truck_1`, `q_truck_2`) | **Postpone / Cut** | Niche one-off gimmick outside the core drift-racing identity; adds tuning & balance cost. |
| 3 | **Taxi Rush & Cone Gymkhana** | **Postpone** | Side modes with separate rules/vehicles; keep only Cargo Delivery if story 2-2 needs a variety break. |
| 4 | **18 animated cutscenes** | **Trim / Merge** | High maintenance (must stay synced with route changes and landscape framing); short static story cards communicate faster on mobile. |
| 5 | **Separate Setup Sliders + Rims + Decals** | **Postpone Setup** | Good depth later, unnecessary complexity for new players before core driving/onboarding/balance are locked. |
| 6 | **Online "Coming soon" menu entry** | **Hide or Keep minimal** | Fine as placeholder, but avoid surfacing dead tabs on primary navigation until backend exists. |
