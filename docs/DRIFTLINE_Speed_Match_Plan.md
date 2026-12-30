# DRIFTLINE Speed Match Plan

**Date:** 2026-12-29 · **Branch scanned:** `fix-phases` · **Status:** plan only, no game file changed

**Goal:** the car speeds up at the same rate as the number on the speedometer.

**How "reduce by 100%" is read here:** a literal 100% cut leaves zero acceleration, so the car would never move. The target used is the one you named, *match the odometer*. Measured, that is a **75% cut: every car keeps 1/4 of today's acceleration.** Top speeds do not change.

---

## 1. Why the cars feel too fast

**The speedometer is slowed down and the car is not.** Commit `fc64c08` (28 Dec) made the number climb at 1/4 of the car's real gain (`climb_share: 0.25` in `data/feedback.json`). The car underneath kept its full acceleration, so you see one speed and feel another.

Full throttle from a standstill, stock cars (km/h):

| Car | After | Car really does | Speedometer shows | After this plan |
| --- | --- | ---: | ---: | ---: |
| Tsubame (F, starter) | 5 s | 91 | 27 | 34 |
| | 10 s | 134 | 52 | 59 |
| | 20 s | 167 | 101 | 95 |
| Wildhorse (C) | 5 s | 115 | 31 | 40 |
| | 10 s | 176 | 56 | 73 |
| | 20 s | 229 | 105 | 120 |
| Arachne (S) | 5 s | 157 | 41 | 53 |
| | 10 s | 242 | 67 | 98 |
| | 20 s | 322 | 115 | 164 |

The slowed number also hides the difference between cars: 0-100 *on the display* takes 17 to 20 s in every tier. After this plan a faster car visibly pulls harder, so S cars run ahead of what the old number showed.

## 2. Game speed and rate scan

| Checked | Found | Verdict |
| --- | --- | --- |
| Game clock (`Engine.time_scale`) | 1.0; only drops to 0.35 for 0.3 s on a x4 combo | Not the cause |
| Physics rate | Godot default, 60 ticks per second | Not the cause |
| World scale | 1 unit = 1 m, car models drawn at 1.15x | Not the cause |
| Speed conversion | m/s x 3.6, correct everywhere | Not the cause |
| **Acceleration** | 0-100 km/h in 6.0 s (F), 4.1 s (C), 2.7 s (S) | **Cause** |
| **Speedometer** | Climbs at 25% of the real gain, then creeps 5 km/h per second | **Cause of the mismatch** |
| View widening, speed lines, shake | Driven by real speed, not the shown one | Adds to it; calms down by itself |
| Results "Best speed" | Uses real speed, so it can show a figure the player never saw | Fixed by step 1 |

## 3. Proof that 1/4 is the match

Tested with the game's own headless simulator on a temporary copy. Starter car, rival driver, acceleration cut only:

| Route | Peak on today's speedometer | Real peak today | Real peak at 1/4 |
| --- | ---: | ---: | ---: |
| Closed Circuit lap | 122 | 155 | **127** |
| Downtown Loop | 128 | 163 | **130** |
| Ridge Loop | 113 | 149 | **120** |
| Coastal Run | 100 | 155 | **123** |

No wall hits and no respawns in these runs.

---

## 4. The changes

### Step 1: Match the car and the number (required)

| File | Key | Now | New |
| --- | --- | ---: | ---: |
| `data/stat_mapping.json` | `accel.scale` | 0.6 | **0.15** |
| `data/feedback.json` | `gauge.climb_share` | 0.25 | **1.0** |

`climb_share` must change in the same commit. Left at 0.25, the display would still trail the faster cars. At 1.0 the HUD and cockpit dash show the true speed.

This covers the player, rivals, police and suspects, because they all use the same car model. Traffic has its own cruise speeds and is not touched.

### Step 2: Keep drifting and boosts in proportion (required)

These are fixed pushes that were tuned against the old engine power. Left alone, they break.

| File | Key | Now | New | Why |
| --- | --- | ---: | ---: | --- |
| `data/physics.json` | `drift.drift_drag` | 7.0 | **2.8** | A held drift would bog the starter down to 29 km/h (46 today). At 2.8 it holds about 59. |
| `data/physics.json` | `nitrous.thrust_mps2` | 0, 5, 6, 7, 8 | **0, 2.5, 3, 3.5, 4** | Sport nitrous would jump 80 to 138 km/h in 2.5 s. Halved: 80 to 112. |
| `data/physics.json` | `slipstream.tow_push_mps2` | 1.0 | **0.4** | Same reason |
| `data/physics.json` | `slipstream.sling_push_mps2` | 4.0 | **1.6** | Same reason |
| `data/police.json` | `patrol.extra_push` | 2.0 | **0.8** | Police catch-up would be too strong |
| `scripts/logic/car_model.gd` | `_roll_back()` | uses `accel` | **`maxf(accel, 7.0)`** | A car knocked backwards would take about 4x longer to stop rolling. Put the 7.0 in `physics.json` as `accel.roll_back_mps2` |

### Step 3: Update the tests

Eight tests in seven files fail with steps 1 and 2 applied, because they hold old numbers or run too short. With the changes below, all eight passed on the temporary copy.

| Test file | Test | Change |
| --- | --- | --- |
| `test_speed.gd` | `test_a_slow_and_a_fast_car_hit_their_times...` | 0-100: 20-25 s (175 car), 11-14 s (320 car). 90% of top: 50-59 s, 70-80 s. Run 150 s instead of 120 |
| `test_save_roster.gd` | `test_stat_mapping_makes_categories...` | `12.15 * 0.6` becomes `12.15 * 0.15` |
| `test_drive_hud.gd` | `test_the_gauge_climbs_at_a_quarter...` | Rename; expect 99-100 |
| `test_drive_hud.gd` | `test_the_cockpit_dash_lags...` | Rename; expect 99-100 |
| `test_surface.gd` | `test_a_long_straight_reaches_top_speed...` | Run 100 s instead of 40 |
| `test_corner_speed.gd` | `test_the_player_never_brakes_without_input` | Run 100 s instead of 20 |
| `test_driving_rules.gd` | `test_uphill_takes_speed...` | 6000 ticks instead of 3000 |
| `test_drift_feel.gd` | `test_a_hit_backwards_does_not_spin...` | Needs the `_roll_back()` change; speed after 2 s: above 2.0 instead of 3.0 |

### Step 4: Phone check, before step 5

Build an APK and drive the starter and one S car. Step 5 regenerates a lot of data, so settle the feel first. If it feels sluggish, change only the numbers in section 5.

### Step 5: Rebalance what depends on pace

Simulated with steps 1 and 2 (without the nitrous, slipstream, police and `_roll_back` lines), races take **18-30% longer** for rivals and **21-49% longer** for the player-style test driver. Drift points fall **27-69%**.

1. **Car ratings:** run `tests/sim/car_pace.gd` (both drivers), then `tools/rate_cars.py --write`. Check King and event PR limits in `campaign.json` against the new ratings.
2. **Time trials:** run `tools/gen_medal_times` to regenerate all boards and the 327 ghosts.
3. **Old best times:** they can no longer be beaten. Raise the save version from 14 to 15 and call the existing `_clear_times()`. Medals stay, and the existing one-time notice covers it once its text is reworded.
4. **Timed events:** start at 1.3x the current limits, then confirm with a bot run. Covers delivery, taxi (each fare too), gymkhana, drift zones, neon, fire truck, the daily cargo run and pursuit (150 s).
5. **Drift score targets:** start at 0.6x for zone, gymkhana, neon and weekly drift medals.
6. **Drift pay:** re-measure `sim.drift_points_per_race` and reset `drift_dd_divisor` in `economy.json`, or drift earnings drop with the points.
7. **Rival difficulty:** the gap between the test player and the rivals narrows, most in tier S. Re-check win rates before touching `ai.json`.

---

## 5. What to know before approving

**A full match is slower than real life.** The starter needs 22 s to reach 100 km/h; a real small sedan needs roughly 10 to 12. Launches and recovery after a crash will feel slow: getting back from 70 to 100 km/h goes from 2.9 s to 9.7 s in the starter.

A half cut is the fallback. The speedometer reads true in both cases, so both match the display.

| | Today | **Full match (this plan)** | Half cut (fallback) |
| --- | ---: | ---: | ---: |
| `accel.scale` | 0.6 | **0.15** | 0.3 |
| `drift_drag` | 7.0 | **2.8** | 4.2 |
| 0-100, starter (F) | 6.0 s | **22.3 s** | 11.5 s |
| 0-100, Wildhorse (C) | 4.1 s | **15.4 s** | 7.9 s |
| 0-100, Arachne (S) | 2.7 s | **10.3 s** | 5.2 s |

For the fallback, scale the nitrous, slipstream and police pushes to about 0.75, 0.6 and 0.6 of today's values. These are estimates, not simulated.

## 6. Done when

- [ ] The speedometer equals the car's real speed at every moment, in the HUD and the cockpit
- [ ] Starter: 0-100 in 20-25 s, and it still reaches 170 km/h on a long straight
- [ ] A held drift in the starter keeps at least 50 km/h
- [ ] The eight listed tests pass and no other test newly fails
- [ ] A bot finishes one route on each map with no stuck cars
- [ ] Every timed event can be finished; every medal can be won
- [ ] Old best times are cleared once, and medals are kept
- [ ] Feel confirmed on the Nubia Neo 5 5G and Tecno Spark 20

## 7. Extra ideas (not part of this plan)

- Lower the wall-hit speed loss (now 30%), since regaining speed takes longer
- A short launch boost off the start line
- Start the view widening at a lower speed, so slower cars still feel quick

## 8. Limits of this check

- Pace came from two scripted drivers on four routes with three stock cars, not from a person or a phone.
- The top speed, 0-100 and drift figures come from the game's own car model. Cars with parts, rain, dirt and police chases were not simulated.
- Test results come from the driving-related test files, not the full suite. The copy had no audio, which caused unrelated failures that were excluded.
