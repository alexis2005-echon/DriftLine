# DRIFTLINE — Harsh Critique, QA & Mobile Performance Report

**Date:** 2026-12-28  
**Branch / state audited:** `car-feel` at `375a5ed` (dirty working tree with 13 uncommitted modifications and 2 untracked entries; untouched)  
**Engine:** Godot 4.8 stable, Mobile renderer, 60 Hz physics  
**Evidence basis:** Static code/data audit, repo inspection, and short headless bot runs on Windows laptop (`suburban:hilltop_loop`, `patchwork_ridge:forest_loop` rain, `suburban:pursuit`, plus earlier 6× `midnight_bayline:midnight_run` and `ironhook_port:night_shift` police=3 sprints). **Laptop headless results do NOT prove phone FPS, GPU fill-rate, touch feel, or visual readability.**

---

## 1. Verdict

DRIFTLINE is an ambitious, over-stuffed mobile drift racer whose biggest problem is not missing features—it is finishing, balancing, and optimizing the systems already crammed into it. The core economy has a glaring 111× drift-payout cliff and trap purchases that punish players for buying worse cars or identical Budget Drift tyres. On the visual/performance side, Low graphics still blows past its draw-call budget, the race view runs with zero anti-aliasing at 0.6×–0.9× resolution, and scenery pops and flickers with no hysteresis or fog sync on step-down. The tutorial teaches only basic steering, drifting, and loaner nitrous while hiding almost every progression, wear, health, and race-rule mechanic behind menus. Code health is strained by a 2,997-line `RaceDirector`, unexcluded mockup media sitting in the project, and recurring ObjectDB/resource leaks at exit.

**Ready for public testers? No.** It is only ready for closed external testing after fixing the Low/Medium phone frame rate and draw calls, enabling race anti-aliasing, fixing the `drift_dd_divisor` and trap-purchase economy bugs, fixing export exclusions, and validating controls/readability on real Android hardware.

---

## 2. Score Table

*(1–10; 5 = average released mobile racer. No score above 7 without direct device evidence.)*

| # | Criterion | Score | One-line reason |
| --- | --- | ---: | --- |
| 1 | Driving and drift feel | **5 / 10** | Solid data-driven ramps/gears/slopes, but manual feel is untested on phones and upgrades/tiers lack verified seat-of-the-pants feedback. |
| 2 | Controls and camera | **4 / 10** | Multiple input modes and 5 views exist, but none were manually playtested on phones; history notes prior accidental photo-mode triggers and camera-button gaps. |
| 3 | Rivals, police and traffic | **5 / 10** | Police patrols, hazards, and chopper run cheaply in physics, but AI relies on layered rubber-banding, catch-up, and extra patrol top speed/push. |
| 4 | Collisions and physics | **5 / 10** | Wall sweeping and invisible-object scans improved, but 6-point body sweeps can miss thin mid-side hits and potholes + walls frequently wreck rivals on Patchwork Ridge. |
| 5 | Tracks and maps | **4 / 10** | 12 maps add variety, but `patchwork_ridge:forest_loop` is sparse (6 box buildings, 0 landmarks, 0 water) and Low terrain/prop pop-in breaks sightlines. |
| 6 | Visuals and readability | **3 / 10** | Zero race AA at 0.6×–0.9× scale, abrupt step-down scenery cut without fog sync, missing LOD hysteresis on most meshes, and props/parked cars popping before fog ends. |
| 7 | HUD and menus | **5 / 10** | Landscape rework covers all ratios, but HUD uses too many unbatched draw calls, the tyre type name was dropped from the HUD, and online/feature sprawl adds menu noise. |
| 8 | Onboarding and clarity | **3 / 10** | Tutorial only covers steering, drifting, combo, corner, loaner nitrous, and finish—brakes, PR, parts, tyres, health, repairs, blind attack, and gutters are unexplained. |
| 9 | Progression, economy and balance | **2 / 10** | Massive `drift_dd_divisor` cliff (F: 2000 → D: 18 → S: 0.6), trap cars more expensive than faster rivals, and Budget Drift tyres identical to Stock. |
| 10 | Modes, story and replay value | **5 / 10** | Lots of modes (race, pursuit, touge, tandem, cargo, taxi, gymkhana, daily, time trial), but several feel thin/bot-tuned and risk diluting focus. |
| 11 | Audio and feedback | **4 / 10** | Good bus/loop structure, but SFX files load lazily via `load()` on first play (possible mid-race hitch); sound mix/quality is untested on phone speakers. |
| 12 | Performance | **3 / 10** | Low hit 156 draw calls (budget 100), High exceeded 150/400k limits, mid-race emitter/node creation remains, and 53 non-game media files (51 MB) lack export exclusions. |
| 13 | Stability, saves and fairness | **5 / 10** | Atomic signed saves and free-patch prevent soft-locks, but 5–15 ObjectDB leaks + 4 resource leaks occur on exit, `rear_wheels` errors spam loads, and forward clock jumps farm dailies. |
| 14 | Code and project health | **3 / 10** | `race_director.gd` is 2,997 lines, 5 other scripts exceed 1,070 lines, ~291 MB of APKs sit in the repo, and `docs/`/`Claude outputs/`/`_to_delete/` carry backups and mockups. |
| 15 | Originality | **4 / 10** | Fictional names hide directly traced real-world car references (AE86, RX-7, R34, Miata, M3 E46, etc.) and standard street-racer tropes. |

---

## 3. Top 10 Problems (Ranked by Harm to the Player)

1. **[ECO-01] 111× drift-payout cliff & S-tier money explosion** (`S2`) — F tier pays near zero for drifting while S tier pays 4×–10× the purse from drift points alone.
2. **[PERF-01] Draw calls exceed preset budgets on Low & High** (`S2`, KNOWN) — Low measured 156 vs 100 budget on Ironhook; 178–230 `prop_multimeshes` per map plus unbatched HUD/labels strain entry-level phones.
3. **[VIS-01] Zero anti-aliasing in race view on all presets** (`S2`, KNOWN) — Jagged, crawling edges at `0.6 / 0.75 / 0.9` 3D resolution scale.
4. **[VIS-02] Abrupt step-down pop-in, missing fog sync & missing LOD hysteresis** (`S2`, partial KNOWN) — `StepEffects` cuts scenery by `0.7×` in one jump without pulling fog in; props/trees/houses/containers lack hysteresis margins.
5. **[ONB-01] Tutorial omits core survival and progression mechanics** (`S2`) — New players are never taught brakes/reverse, PR, parts, tyres/wear, health/repairs, blind attack, or gutter runs.
6. **[ECO-02] Trap purchases: overpriced weaker cars & identical Budget Drift tyres** (`S2`) — `Komrad` (4,000 DD) is slower than free starter `Tsubame`; Budget Drift tyres offer zero grip or life gain over Stock.
7. **[PERF-02] Mid-race object, emitter & SFX loading** (`S2`, partial KNOWN) — `_bumper`, `_hurt_smoke`, and `_scrape` build mid-race; `AudioManager.sfx()` calls `load()` lazily on first play.
8. **[PERF-03] 51 MB of non-game media outside `assets/` not excluded from APK export** (`S2`) — `export_presets.cfg` omits `docs/`, `Claude outputs/`, `Proposed-Cutscenes-NIS/`, and `_to_delete/`.
9. **[STAB-01] Recurring ObjectDB/resource leaks on exit & `rear_wheels` load errors** (`S3`) — 5–15 leaked ObjectDB instances per run (4 resources on pursuit) and 6× `rear_wheels` meta errors on traffic cars.
10. **[CODE-01] Oversized god scripts & repo bloat** (`S3`) — `race_director.gd` at 2,997 lines slows every fix and increases regression risk; 291 MB of APKs and backup folders bloat the repo.

---

## 4. All Findings by Criterion

### 1. Driving and drift feel

- **[DRV-01] Manual driving feel, tier contrast, and upgrade impact unverified on device** | S3 | LIKELY | KNOWN  
  - Where: `docs/HANDLING_FIX_PROGRESS.md:16,24`, `docs/BIG_REWORK_PROGRESS.md:19,21`  
  - What happens: Handbrake ramps, slopes, braking, gear ratios, and car PR were tuned and checked via headless bots only.  
  - Why it hurts the player: Automated bots cannot detect twitchy exits, floaty landings, or upgrades that feel invisible.  
  - Fix direction: Run structured manual feel passes on both target phones across F/C/S tiers, stock vs upgraded, and uphill/downhill/jump routes.

### 2. Controls and camera

- **[CTL-01] Touch ergonomics, tilt/wheel responsiveness, and all 5 camera views untested by hand** | S3 | LIKELY | KNOWN  
  - Where: `docs/BIG_REWORK_PROGRESS.md:9,19`, `docs/HANDLING_FIX_PROGRESS.md:14,18`  
  - What happens: Tap, wheel, tilt, multi-touch conflicts, and clipping across Chase/Close/Hood/Bumper/Cockpit could not be verified headless; a prior saved setting equal to an old default is treated as unchanged.  
  - Why it hurts the player: Uncomfortable thumb reach, accidental pauses, or view-blocking geometry immediately frustrates mobile players.  
  - Fix direction: Manually test all 3 control schemes and all 5 camera views on both 19.5:9/20:9 phones in tight city and raised port corners.

### 3. Rivals, police and traffic

- **[AI-01] Heavy reliance on hidden speed/catch-up modifiers** | S3 | CONFIRMED | NEW  
  - Where: `data/ai.json:55-61`, `scripts/race/police_chase.gd:194-195`  
  - What happens: `rubber_band.enabled = true` (`±8%` speed cheat), `catch_up` (`±6%` F tier to `±2.5%` S tier), `flee` (`+8%` speed + free nitro every 45 s), and police patrol cars add extra top speed/push whenever >12 m behind.  
  - Why it hurts the player: Clean driving and upgrades can feel undermined when opponents or cops visibly speed up behind you.  
  - Fix direction: Dial back or make catch-up bonuses transparent/tightly bounded after real-player playtests.

- **[AI-02] Race pursuit difficulty tuned with bot taking 0–1 of 4 suspects** | S3 | LIKELY | KNOWN  
  - Where: `docs/BIG_REWORK_PROGRESS.md:50`  
  - What happens: Story race pursuits (4-4, 5-5, 6-5) are only bot-checked; the bot captured 0–1 of 4 suspects.  
  - Why it hurts the player: 3-star goals (`bust: 4`) may be unfairly punishing or impossible without perfect runs.  
  - Fix direction: Playtest 4-4, 5-5, and 6-5 manually and adjust suspect health/timer if needed.

- **[AI-03] Pursuit traffic capped at 5 instead of planned 12** | S4 | LIKELY | KNOWN  
  - Where: `docs/BIG_REWORK_PROGRESS.md:47`  
  - What happens: Traffic density in pursuit was cut to 5 cars due to draw-call pressure.  
  - Why it hurts the player: Pursuit streets can feel emptier than intended.  
  - Fix direction: Keep traffic low on Low/Medium until draw-call batching creates headroom.

### 4. Collisions and physics

- **[PHY-01] 6-point body wall sweep can miss thin obstacles against mid-side** | S3 | LIKELY | KNOWN  
  - Where: `docs/HANDLING_FIX_PROGRESS.md:8`  
  - What happens: Body sweep uses 6 sample points, leaving gaps along the middle flank of the car.  
  - Why it hurts the player: Thin posts or barrier ends can briefly clip into the door side during deep slides.  
  - Fix direction: Add side-midpoint sweep points or a swept capsule/segment check if clipping reproduces on track.

- **[PHY-02] Potholes plus walls wreck rivals/bot repeatedly on Patchwork Ridge & Ironhook Port** | S3 | CONFIRMED | KNOWN  
  - Where: `docs/THREE_MAPS_PROGRESS.md:38,46`, `docs/POLICE_LAG_INVESTIGATION.md` (`ironhook_port:night_shift` 3/3 runs ended `WRECKED`)  
  - What happens: Fast potholes deal 2 HP each; combined with wall hits, our 3/3 headless police sprint runs on Ironhook Port all ended in `WRECKED: out of the race`.  
  - Why it hurts the player: Aggressive police shunts plus harsh environmental wear punish normal racing with sudden race failure.  
  - Fix direction: Review combined damage rates (police bumps/blocks + potholes) against race length in real playtests.

### 5. Tracks and maps

- **[MAP-01] Weakest map: `patchwork_ridge:forest_loop` feels empty compared to other maps** | S3 | CONFIRMED | NEW  
  - Where: Headless build log (`patchwork_ridge:forest_loop`)  
  - What happens: `building_count: 6` (120 tris), `water_tris: 0`, `house_count: 0`, `landmark_count: 0`, `tree_count: 1,583`, `prop_multimeshes: 178`.  
  - Why it hurts the player: Driving 2.86 km of trees with almost no buildings, landmarks, or water makes corners blur together and reduces sense of place.  
  - Fix direction: Add 1–2 distinct landmarks or sightline structures along the loop if kept in rotation.

- **[MAP-02] Low terrain coarsening can poke through roads** | S3 | LIKELY | KNOWN  
  - Where: `data/settings.json:94` (`terrain_step: 2`), `scripts/maps/map_builder.gd:217`  
  - What happens: `car-feel` uses `terrain_step = 2` uniformly on Low, unlike `perf-flicker` commit `5a771da` which keeps step 1 under road chunks with skirts.  
  - Why it hurts the player: Ground triangles can intersect road asphalt on slopes and crests on Low.  
  - Fix direction: Port `road_chunk_keys` + skirts from `perf-flicker` `5a771da`.

### 6. Visuals and readability

- **[VIS-01] No anti-aliasing in race view on any quality preset** | S2 | CONFIRMED | KNOWN  
  - Where: `scripts/prefs.gd:82-83`, `data/settings.json:106,130,154`  
  - What happens: `Prefs.apply_config()` sets `scaling_3d_scale` (`0.6 / 0.75 / 0.9`) but never sets `msaa_3d` or `screen_space_aa`. Only menus, cutscenes, and photo mode use MSAA.  
  - Why it hurts the player: Cars, road markings, fences, and buildings shimmer and crawl with jagged edges on every preset.  
  - Fix direction: Store `msaa` per preset in `data/settings.json` (MSAA 2×), apply in `Prefs.apply_config()`, add an Off/On toggle in Settings, and keep `StepDown` from toggling it.

- **[VIS-02] Abrupt step-down scenery cut without fog sync, plus missing LOD hysteresis** | S2 | CONFIRMED | KNOWN  
  - Where: `scripts/race/step_effects.gd:14-22`, `scripts/maps/map_builder.gd:1023,1050-1051`, `data/props.json:9`, `scripts/maps/port_builder.gd:356`  
  - What happens: `StepEffects` cuts `far_scenery` by `far_mult = 0.7` in a single jump (e.g., `220 → 154 m`) without updating `fog_depth_begin/end`. Only terrain (`map_builder.gd:282`) and cars (`car_far.gd:22,68`) set hysteresis margins; `Props_*`/`PropsFar` lack `custom_aabb` and `visibility_parent`; `PropsFar` (`250 m`) and `parked_m` (`150/220/260 m`) cull out before fog ends (`220/350/500 m`).  
  - Why it hurts the player: Objects suddenly vanish in clear air, pop when step-down fires, and flicker when driving near LOD thresholds.  
  - Fix direction: Ramp scenery distance smoothly with matching fog end, add JSON-tunable hysteresis margins, port `5a771da` prop `custom_aabb` + `visibility_parent`, and align cull distances with fog.

- **[VIS-03] Night, rain, fog, and lights-off readability untested on phone screens** | S3 | LIKELY | KNOWN  
  - Where: `docs/THREE_MAPS_PROGRESS.md:54-56`, `docs/REWORK_PROGRESS.md:13`  
  - What happens: New distances, fog clamping, `morning_fog`, and Ironhook night lighting have not been checked visually on phone OLED/LCD panels.  
  - Why it hurts the player: Low-end phones in daylight can make dark tracks unplayable if contrast is too low.  
  - Fix direction: Check Ironhook night, Bayline night, and Patchwork `morning_fog` at 50% screen brightness on both phones.

### 7. HUD and menus

- **[UI-01] Tyre type name removed from race HUD** | S4 | CONFIRMED | KNOWN  
  - Where: `docs/HANDLING_FIX_PROGRESS.md:6`  
  - What happens: The HUD shows live `CAR %` and `TYRES %`, but no longer shows which tyre compound (Street/Sport/Off-road/Drift) is fitted.  
  - Why it hurts the player: Players entering mixed/loose routes cannot quickly verify they forgot to swap off Street/Drift tyres until they slide off.  
  - Fix direction: Show a short 1-word tyre tag next to `TYRES %` or on the pre-race ready screen.

- **[UI-02] HUD top bar and widgets generate excessive draw calls** | S3 | LIKELY | KNOWN  
  - Where: `docs/BIG_REWORK_PROGRESS.md:64`, `scripts/ui/mini_map.gd`, `scripts/ui/touch_controls.gd`, `scripts/ui/race_hud.gd`, `scripts/ui/speed_gauge.gd`  
  - What happens: The top bar alone costs ~27 pieces; nitro rings, mini-map lines, and dividers are unbatched compared to `perf-flicker`'s `HudMesh`.  
  - Why it hurts the player: Eats directly into the 100 draw-call Low budget during every race.  
  - Fix direction: Port `HudMesh` batching and draw-order grouping from `perf-flicker` commit `b4c4ab7`.

### 8. Onboarding and clarity

- **[ONB-01] Tutorial ignores most game systems** | S2 | CONFIRMED | NEW  
  - Where: `data/tutorial.json:6-25`  
  - What happens: The 6 tutorial steps teach only steering, handbrake drift, combo switching, corner drift, loaner nitrous, and finishing. Nothing teaches **braking/reverse**, **PR gates**, **6 part slots**, **tyre types & wear**, **car health, damage steps (`-5%/-10%/-15%`), paid repair & free patch to 40**, **blind attack (headlights off)**, or **gutter runs**.  
  - Why it hurts the player: A new player hits their first PR gate, worn tyre, or damaged car (`-10%` speed) with no idea why their car feels slower or what to buy.  
  - Fix direction: Add concise first-time contextual one-line tooltips (never blocking modals) when each system first becomes relevant, and consider cutting redundant systems.

### 9. Progression, economy and balance

- **[ECO-01] 111× drift-payout cliff (F→D) and S-tier money explosion** | S2 | CONFIRMED | NEW  
  - Where: `data/economy.json:46-53`, `scripts/logic/economy.gd:132`, `scripts/race/race_director.gd:1790`  
  - What happens: `drift_dd_divisor` is `F: 2000`, `D: 18`, `C: 6.2`, `B: 3.3`, `A: 2.0`, `S: 0.6`. Code computes `drift_dd = roundi(points / divisor)` with no cap.  
    - F tier (3,000 pts): **2 DD** (0.45% of 440 DD purse). Confirmed in Bayline sprint log: 870 drift points paid `drift 0`.  
    - D tier (7,000 pts): **389 DD** (39% of 990 DD purse).  
    - S tier (50,000 pts): **83,333 DD** (**421%** of 19,800 DD purse). An Encore run hitting `115,000` pts (`data/campaign.json:80`) pays **191,667 DD** from drift alone (~9.7× purse).  
  - Why it hurts the player: F tier teaches players that drifting pays nothing, while S tier completely breaks car/part pricing and lets players farm unlimited cash in minutes.  
  - Fix direction: Smooth `drift_dd_divisor` across tiers and cap drift bonus DD to a sensible share of the tier purse.

- **[ECO-02] Trap purchases: overpriced weaker Touring cars & identical Budget Drift tyres** | S2 | CONFIRMED | NEW  
  - Where: `data/cars.json:53-181, 311-352, 547-611`, `data/tyres.json:9`  
  - What happens:  
    - `Komrad` (Touring, **4,000 DD**) has PR **115** and **150 km/h** — slower than the free starter `Tsubame` (PR 115, 170 km/h) and far worse than `Kitsune` (**2,600 DD**, PR **145**, 200 km/h).  
    - `Baronet` (**19,000 DD**, PR 223, 185 km/h) loses to `Tenjin` (**12,000 DD**, PR 235, 210 km/h).  
    - `Condor` (**45,000 DD**, PR 320) loses to `Hokuto` (**37,000 DD**, PR 346).  
    - Drift tyres (`data/tyres.json:9`) have `grip_bonus: [0.0, 0.0, 0.0, 0.0, 0.0]` and `life: [12, 12, 16, 21, 28]` — **Budget Drift is literally identical to Stock Drift**, and Pro Drift (5× price) only buys extra durability.  
  - Why it hurts the player: Players who spend hard-earned DD on a higher-priced Touring car or Budget Drift tyres get scammed into zero or negative upgrades.  
  - Fix direction: Re-align category price multipliers with actual PR/utility and give Budget Drift tyres a measurable advantage (life or feel) over Stock.

- **[ECO-03] Roulette Drift Wizard relies on 50-spin pity (0.1% natural odds)** | S3 | CONFIRMED | NEW  
  - Where: `data/roulette.json:3-6, 16`  
  - What happens: Published Wizard rate is `2%`, but `natural_wizard` is `0.001` (0.1%). Practically every Wizard part requires hitting spin 50 (`5 × 540 Gold = 2,700 Gold` at 10-spin discount).  
  - Why it hurts the player: Feels rigged to players spinning 10–40 times without ever seeing a Wizard drop.  
  - Fix direction: Either raise `natural_wizard` closer to the published rate (with a matching softer pity) or clearly show the pity counter on the roulette screen.

- **[ECO-04] Repair/tyre soft-lock check: clean** | — | CONFIRMED | —  
  - Checked `scripts/logic/car_health.gd:74-79` (`free_patch = 40` patches damaged cars to 40 HP for free) and `data/tyres.json:23` (`worn_grip = 0.75` remains drivable at 100% wear). No soft-lock found.

### 10. Modes, story and replay value

- **[MOD-01] Feature sprawl risks diluting polish and retention** | S3 | OPINION | NEW  
  - Where: `data/campaign.json`, `data/quests.json`, `docs/BIG_REWORK_PROGRESS.md`  
  - What happens: Game ships Circuit, Sprint, Police Pursuit (hunt + race), Touge, Tandem, Highway Run, Cargo Delivery, Taxi Rush, Cone Gymkhana, Drift King Zones, Truck Drift, Time Trial, Weekly, Daily Challenge, Seasons, Weather, Blind Attack, Gutter Runs, Grudges, Decals, Rims, Setup sliders, Photo Mode, Replays, and 18 cutscenes.  
  - Why it hurts the player: Too many half-tuned side modes (some tuned by bot only) dilute QA time; after 10 minutes players feel overwhelmed, after 1 day they hit repetitive grind/inconsistent economy, and after 1 week there is no real online competition ("Coming soon").  
  - Fix direction: Trim or postpone low-value modes (see Cut List) and polish the core loop first.

- **[MOD-02] Story campaign drift goals jump wildly within S tier** | S3 | CONFIRMED | NEW  
  - Where: `data/campaign.json:77-80`  
  - What happens: Encore `7-3` (`midnight_bayline:pier_loop`, S tier) asks for **9,000** drift points, while `7-2` asks for **80,000** and `7-6` asks for **115,000**.  
  - Why it hurts the player: Inconsistent goal scaling feels uncalibrated and accidental.  
  - Fix direction: Re-verify all Encore and chapter drift goals against measured human/bot scores on each route.

### 11. Audio and feedback

- **[AUD-01] Lazy `load()` inside `AudioManager.sfx()` can hitch mid-race** | S2 | CONFIRMED | NEW  
  - Where: `scripts/audio_manager.gd:89-96, 113-123`  
  - What happens: `sfx()` calls `load_sound()`, which executes `load(DIR + sound + ext)` synchronously the first time any sound effect plays.  
  - Why it hurts the player: First crash, boost, horn, or siren impact in a session can cause a micro-freeze on slow Android flash storage.  
  - Fix direction: Preload common race SFX during app startup or the race loading screen.

- **[AUD-02] Engine, gear shifts, music mix, and haptics untested on phone speakers** | S4 | LIKELY | NEW  
  - Where: `scripts/audio_manager.gd`  
  - What happens: Audio balance and harshness were not evaluated on real hardware speakers/earbuds.  
  - Why it hurts the player: Generated/placeholder sounds can sound harsh or clip at phone volume.  
  - Fix direction: Listen through both target phones' speakers during a full police chase and adjust `data/feedback.json` levels.

### 12. Performance

- **[PERF-01] Draw calls exceed Low/High preset budgets** | S2 | CONFIRMED | KNOWN  
  - Where: `docs/REWORK_PROGRESS.md:14`, `docs/THREE_MAPS_PROGRESS.md:45,49`, `docs/BIG_REWORK_PROGRESS.md:42`, `scripts/maps/map_builder.gd:998-1054`, `scripts/maps/road_surface.gd:305-316`  
  - What happens: Ironhook Low used **156 draw calls** (budget **100**); High hit **175–270** (budget **200**, older cap **150**) and up to **790k triangles** (budget **400k**). Build stats show `prop_multimeshes`: **178** (`patchwork_ridge`), **207** (`midnight_bayline`), **209** (`ironhook_port`), **230** (`suburban`). Every closed exit spawns its own `Label3D`.  
  - Why it hurts the player: Over-budget draw calls stall mobile CPU/driver submission, causing dropped frames on Tecno Spark 20 and Nubia Neo 5 5G.  
  - Fix direction: Batch HUD via `HudMesh`, trim far car details, reduce prop MultiMesh chunk/kit fragmentation on Low, and merge/cap `Label3D` signs.

- **[PERF-02] Mid-race node/material/emitter construction** | S2 | CONFIRMED | PARTIAL KNOWN  
  - Where: `scripts/car_controller.gd:169-188` (`_bumper`, `_hurt_smoke`), `scripts/car_controller.gd:215-220` (`_scrape`)  
  - What happens: Damage bumper mesh/material, damage smoke emitter (`_hurt_smoke`, already KNOWN), and gutter scrape emitter (`_scrape`, NEW) are still instantiated mid-race on first trigger.  
  - Why it hurts the player: Causes first-hit and first-gutter hitches during intense chases.  
  - Fix direction: Pre-build all three hidden at car setup and warm them up behind the loading screen.

- **[PERF-03] 53 media files (51.07 MB) outside `assets/` not excluded from APK export** | S2 | CONFIRMED | NEW  
  - Where: `export_presets.cfg:13`, `docs/`, `Claude outputs/`, `Proposed-Cutscenes-NIS/`, `_to_delete/`  
  - What happens: `export_filter="all_resources"` does not exclude `docs/*`, `Claude outputs/*`, `Proposed-Cutscenes-NIS/*`, or `_to_delete/*`. Godot imports mockup PNG/JPG files directly into `.godot/imported/*.ctex` (e.g., `DRIFTLINE_Garage_Weather_Results_Mockup.png` 3.29 MB `.ctex`, `DRIFTLINE_Unified_Maps_Mockup.png` 2.66 MB `.ctex`, `DRIFTLINE_New_Maps_Mockup.png` 1.97 MB `.ctex`).  
  - Why it hurts the player: Inflates APK download/install size and wastes storage on budget phones.  
  - Fix direction: Add `docs/*`, `Claude outputs/*`, `Proposed-Cutscenes-NIS/*`, `_to_delete/*`, `tools/*`, `tests/*`, and `specs/*` to `export_presets.cfg` `exclude_filter` (or add `.gdignore`).

- **[PERF-04] Steady police chase CPU cost & long load stalls** | S3 | CONFIRMED | PARTIAL KNOWN  
  - Where: `docs/POLICE_LAG_INVESTIGATION.md` (headless runs), `suburban:hilltop_loop` & `ironhook_port:night_shift` logs  
  - What happens: Mean physics tick on Ironhook police=3 sprint is **4.89–6.55 ms** (`guests` = 2.08–2.85 ms, `rivals` = 1.27–1.75 ms). Load time `longest stretch without a frame` reached **469–1,077 ms** on Bayline/Ironhook. (`suburban:pursuit` spawns **121 lamps** vs 29 in circuit.) Headless laptop runs cannot verify phone GPU frame times.  
  - Why it hurts the player: On weaker mobile CPUs, 6+ ms physics leaves little margin for rendering, and 1-second main-thread blocks during loading look like hangs.  
  - Fix direction: Keep Part 1 optimizations, profile `guests` (`road_traffic` + `p_patrol`) on phone, and break up heavy `LoadPacer` chunks.

### 13. Stability, saves and fairness

- **[STAB-01] ObjectDB/resource leaks on exit & 6× `rear_wheels` meta errors per load** | S3 | CONFIRMED | PARTIAL KNOWN  
  - Where: `scripts/race/road_traffic.gd:77` → `scripts/car_controller.gd:612` (`rear_wheels`, KNOWN); exit logs from `suburban:hilltop_loop` (6 ObjectDB leaked), `patchwork_ridge:forest_loop` (5 ObjectDB leaked), `suburban:pursuit` (15 ObjectDB leaked, 4 resources still in use).  
  - What happens: Every traffic car logs a missing `rear_wheels` meta error on load, and every race leaves leaked objects/resources behind at exit.  
  - Why it hurts the player: Repeated races/restarts can slowly leak memory on 4 GB RAM budget phones; error logs mask real bugs.  
  - Fix direction: Guard `get_meta("rear_wheels", [])` and audit freed race nodes/materials/tweens with `--verbose` to eliminate the leaks.

- **[STAB-02] Forward system-clock jump farms daily login & daily challenge rewards** | S3 | CONFIRMED | NEW  
  - Where: `scripts/game_state.gd:38-39`, `scripts/logic/economy.gd:104-107`, `scripts/logic/daily_challenge.gd:74-77`  
  - What happens: Both daily systems block setting the clock **back** (`day <= last_login_day`), but do nothing against setting the phone date **forward** by +1 day repeatedly.  
  - Why it hurts the player: Anyone can trivially farm infinite daily DD, Gold, and roulette tickets offline.  
  - Fix direction: Accept as inherent to offline-only play until online server time exists, and document clearly before launching any leaderboards.

- **[STAB-03] `SaveSeal` uses a hardcoded salt** | S4 | CONFIRMED | NEW  
  - Where: `scripts/logic/save_seal.gd:6` (`SALT := "driftline/six-plates/1"`)  
  - What happens: HMAC key can be extracted from the APK (explicitly noted in file comment).  
  - Why it hurts the player: Fine for offline saves, unsafe if any future online feature trusts local save totals.  
  - Fix direction: Never trust local save signatures for future online leaderboards or PvP.

- **[STAB-04] `SaveSystem.migrate()` steps ordered backwards for v1–v5** | S4 | LIKELY | NEW  
  - Where: `scripts/logic/save_system.gd:108-137`  
  - What happens: Steps check `< 5`, `< 4`, `< 3`, `< 2`, `< 1` before `< 6`..`< 14`. Works today because v2–v5 only backfill missing keys, but fragile for future edits.  
  - Why it hurts the player: Risk of subtle migration bugs if old saves are touched later.  
  - Fix direction: Sort migration blocks strictly ascending when next touching `SaveSystem`.

### 14. Code and project health

- **[CODE-01] Oversized god scripts** | S3 | CONFIRMED | NEW  
  - Where: `scripts/race/race_director.gd` (**2,997 lines**), `scripts/ui/race_hud.gd` (**1,238**), `scripts/maps/map_builder.gd` (**1,156**), `scripts/car_controller.gd` (**1,136**), `scripts/cars/kit_mesh.gd` (**1,114**), `scripts/cutscenes/cutscene_player.gd` (**1,077**), `scripts/ui/shop_screen.gd` (**904**).  
  - What happens: Core race orchestration, HUD, map generation, and car logic live in giant monolithic files.  
  - Why it hurts the player: Slows debugging, causes frequent merge conflicts (e.g., `car-feel` vs `perf-flicker`), and increases regression risk.  
  - Fix direction: Split `race_director.gd` into focused helpers (setup/loading, traffic/police, HUD sync, finish/results) during future maintenance.

- **[CODE-02] ~291 MB of APKs and backup archives clutter the repository** | S3 | CONFIRMED | NEW  
  - Where: `apk/DRIFTLINE.apk` (149.05 MB), `DRIFTLINE_DEV-1.apk` (84.00 MB), `DRIFTLINE.apk` (57.88 MB), `Claude outputs/backup_before_11.1`, `backup_before_11.2`, `backup_before_online`, `_to_delete/`, `.godot/dl_copy.tgz`, `.godot/dl_src.tgz`, `docs/*.zip`, `docs/*.html` mockups.  
  - What happens: Built APKs, source packs, and manual backups sit directly in the project tree.  
  - Why it hurts the player: Wastes disk space, slows searches/exports, and risks accidentally shipping dev artifacts.  
  - Fix direction: Move APKs/backups/archives out of the repo (or `.gitignore` + `.gdignore`).

- **[CODE-03] Known failing test `city_apartment_05f` triangle cap (320 vs 300)** | S4 | LIKELY | KNOWN  
  - Where: `docs/HANDLING_FIX_PROGRESS.md:23`, `docs/BIG_REWORK_PROGRESS.md:15`  
  - What happens: `test_props` consistently fails on `city_apartment_05f` (320 tris > 300 cap).  
  - Why it hurts the player: Minor triangle overhead, plus teaches contributors to ignore red test runs.  
  - Fix direction: Decimate the mesh by 20 triangles or adjust the cap if intentional.

### 15. Originality

- **[ORI-01] Car roster closely mirrors real-world iconic models** | S4 | CONFIRMED | NEW  
  - Where: `data/cars.json` (`design_reference_dev_only` is properly never referenced in `scripts/`, verified by search)  
  - What happens: Fictional names map 1:1 to well-known real cars (e.g., `Kitsune` = MX-5 NB, `Touge` = AE86, `Hokuto` = WRX STI 2004, `Senko` = RX-7 FD, `Kaminari` = Skyline R34, `Shinku` = S2000, `Falke` = BMW M3 E46, `Wildhorse` = Mustang GT 2005, `Hooligan` = Focus RS). Note: `Hooligan` and `Touge` are also widely recognized motorsport/brand terms.  
  - Why it hurts the player: Low visual originality relative to real cars; no `design_reference_dev_only` strings leak into gameplay.  
  - Fix direction: Keep dev reference fields stripped from marketing/UI and consider exaggerating silhouettes for stronger game identity.

---

## 5. Not Tested (Checklist for Real Phones)

Check on **both** **Nubia Neo 5 5G** and **Tecno Spark 20**:

- [ ] **FPS & Step-down:** Record overlay `FPS`, `ms`, `draw calls`, `triangles`, `3D scale`, `step` during Low & Medium police chases (`ironhook_port:night_shift`, `midnight_bayline:midnight_run`, Heat 2–3).
- [ ] **30 FPS fallback prompt:** Confirm it appears only after all step-down stages fail to hold 60 FPS.
- [ ] **Controls:** Manual play with Tap, Wheel, and Tilt (finger cramping, accidental touches, multi-touch camera button while steering).
- [ ] **Camera views:** All 5 views (Chase, Close, Hood, Bumper, Cockpit) on raised port roads, ramps, tunnels, and tight corners.
- [ ] **Visual readability:** Night (Ironhook, Bayline), rain, Patchwork `morning_fog`, and lights-off blind attack at ~50% screen brightness.
- [ ] **LOD & AA eye test:** Jagged edges with AA On/Off, prop/tree/building flicker, sudden scenery jump when step-down triggers, Low terrain poking through roads.
- [ ] **Hit/gutter/audio hitches:** First heavy crash, first gutter touch, first siren/horn/helicopter arrival, speaker mix and haptics.
- [ ] **UI & safe areas:** Notch/cutout clearance, text truncation, touch target sizes, Android back button on every room/dialog.
- [ ] **App lifecycle:** Background/kill app mid-race, mid-purchase, and mid-roulette; confirm save integrity and no lost/duplicated rewards.
- [ ] **APK size:** Export fresh Android APK and verify actual installed size on phone after fixing `exclude_filter`.

---

## 6. Cut List (Remove, Merge, or Postpone)

| Feature | Action | Reason |
| --- | --- | --- |
| **Truck Drift** (`q_truck_1`, `q_truck_2`) | **Postpone / Cut** | Niche one-off gimmick outside the core drift-racing identity; adds tuning & balance cost. |
| **Taxi Rush & Cone Gymkhana** | **Postpone** | Side modes with separate rules/vehicles; keep only Cargo Delivery if story 2-2 needs a variety break. |
| **18 animated cutscenes** | **Trim / Merge** | High maintenance (must stay synced with route changes and landscape framing); short static story cards communicate faster on mobile. |
| **Separate Setup Sliders + Rims + Decals** | **Postpone Setup** | Good depth later, unnecessary complexity for new players before core driving/onboarding/balance are locked. |
| **Online "Coming soon" menu entry** | **Hide or Keep minimal** | Fine as placeholder, but avoid surfacing dead tabs on primary navigation until backend exists. |
| **High preset extras (height fog, 3D LUT grade, chopper beam)** | **Postpone on Low/Med** | Keep strictly High-only; do not spend optimization time rescuing High before Low/Medium hold steady 60 FPS. |
