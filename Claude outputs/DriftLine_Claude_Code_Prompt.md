# DriftLine: lag, speed, opponents, shop and story rework

You are working in the DriftLine project (Godot 4.8, Mobile renderer, landscape Android game). Do the 8 parts below in order. Do only what is listed; put other ideas at the end of the progress file and do not build them.

## Working rules
- Sessions are limited, so keep cost low: no Playwright or browser automation, no subagent reviews, search before opening big files, and trim long command output.
- Keep progress in `docs/REWORK_PROGRESS.md`: one checkbox per part, then 2-4 lines on the cause, what changed and what is still open. If this file exists, resume at the first unticked part.
- Before part 1, make one git commit of the current state as a checkpoint (there are many uncommitted changes). Do not add APK or .idsig files. Commit after each part. Do not push.
- Tests: add small GUT tests for new logic and run only the related test files per part. Known before this work: `test_props` fails on `city_apartment_05f`, and `test_ui_audit` can fail in a full run but pass alone.
- Tunable numbers go in `data/*.json`, not in code.
- Never say something is measured, fixed or smooth unless you checked it. Headless runs measure calculation time only, not drawing.
- Test phones: Nubia Neo 5 5G and Tecno Spark 20. Target 60 fps on Low and Medium.

## Part 1. Calculation fixes
Baseline from headless bot races on a laptop (Ryzen 5 7520U), ms per physics tick: Ironhook `harbour_circuit` with 6 cars about 6.0, Bayline about 4.5, other circuits about 3.3-3.9. Measure these again before and after with a temporary script, then delete the script.

1. `RoadWear.config()` loads `data/hazards.json` on every call, per car per tick (about 1 ms of 6 on the port). Cache it. Check for other file reads during a race and cache those too.
2. `VehicleSim._wall_pass` costs 0.9-1.5 ms. Skip the body sweep when the car is clearly clear of the edges, for example `abs(road_lateral) + half_length + 0.5 < road_width / 2` and not on a raised road. Check that this cannot skip buildings, closures or props near the road. Body-vs-fence behaviour must stay the same.
3. Opponents decide at 20 Hz instead of 60, staggered between cars. Far cars use a one-piece model; unseen cars skip smoke, body lean and lights. Compare lap times before and after; they must stay close.
4. Pursuit freezes: `AIDriver.set_route()` calls `route.build_line()` when the suspect changes direction (38-58 ms hitch). Build or cache the lines during loading, or spread the work over frames. Spike strips and roadblocks (`RoadHazard.setup`, about 12 ms) are built hidden at load and only shown.
The same applies when police chase the player in Circuit and Sprint races (`PoliceChase`, `scripts/race/police_chase.gd`), not only in Police Pursuit:
   - Patrol cars get the item 3 savings too (20 Hz decisions, simple model when far, no effects when unseen).
   - Make sure a patrol's first spawn never builds a racing line mid-race; `_spawn()` calls `set_route()`, so build that line during loading.
   - `PoliceChase.lay()` uses the same prebuilt strips and roadblocks.
   - Measure a police sprint before and after, including the longest single tick at heat 2 and 3.
5. Lower the maximum physics catch-up steps per frame so one late frame does not cause the next.

## Part 2. Rendering policy
Put the budgets in the quality presets in `data/settings.json` and apply them through `Prefs.apply_config`. They are starting values.

| | Low | Medium | High |
|---|---|---|---|
| 3D resolution scale | 60% | 75% | 90% |
| Draw calls, at most | 100 | 150 | 200 |
| Triangles, at most | 120k | 250k | 400k |
| Scenery distance | 220 m | 350 m | 500 m |
| Detailed containers | 40 m | 70 m | 120 m |
| Detailed opponents | 40 m | 60 m | 90 m |
| Smoke puffs, all cars together | 40 | 90 | 160 |
| Shadows | blob | blob | real, within 60 m |
| Grass | off | half | full |
| Real headlights | yours, one beam | yours | yours and 1 rival |

- The HUD and text stay at full resolution.
- Fix: `grass_density` never reaches `Config.physics.perf`, so Low still places grass.
- Port objects ignore quality (about 10,800 containers, many under roads, plus cranes, ships, about 740 parked cars). Give them view distances per preset, merge far stacks into blocks, group identical meshes, and drop objects that can never be seen.
- Helicopter at night, in Police Pursuit and when police chase the player: Low and Medium use a painted light circle on the road; only High keeps the real SpotLight3D and beam.
- Automatic step-down during races: check frame time twice a second. When late, apply one step at a time: (1) lower 3D scale gradually, never below 50%; (2) halve smoke, sparks, dust; (3) shorter far scenery; (4) grass, glow, extra lights off. Restore a step after 10 smooth seconds. Never hide opponents, signs, fences or anything solid, and never change handling.
- 30 fps: if every step is applied and the game still cannot hold near 60, offer the player a steady 30 fps option (setting `fps_cap`). Never switch without asking, and keep it changeable in Settings.
- The existing dev overlay must show FPS, frame ms, draw calls, triangles, 3D scale and the current step-down level.
- Rules for all content, including later parts: no file reads and no building during a race; every object has a view distance per preset; effects share one limit per race.

**STOP after Part 2.** Build nothing further. Tell me how to make the APK and turn on the overlay, and ask me to report numbers from both phones for: Ironhook port, a night pursuit with the helicopter, a night race where police chase me, and a 6-car race. Continue only after I reply.

## Part 3. Speed
- Each car's real top speed = its old top speed x 1.3. "Old" means commit `86518e1`: take `data/cars.json`, `data/stat_mapping.json` and the car stats code from that commit and compute the effective top speed with no upgrades. Expected tier ranges in km/h: F 129-153, D 148-183, C 168-200, B 168-209, A 195-225, S 192-239. If your results differ, show me why before applying.
- Torque: `accel.scale` 0.6 becomes 0.45. Keep the gears and the per-gear torque curve.
- The speedometer shows the real speed.
- Recheck AI braking distances, police and catch-up distances, curve arrow timing, nitrous and slipstream caps, and speed effects against the new speeds.

## Part 4. Opponents
Goal: an average player wins a normal race about half the time, and opponents do it without cheating.
- `_rival_stats()` copies only brakes and nitrous. Give rivals engine, transmission, suspension, turbo and tyre upgrades close to the player's.
- All tiers use full top speed on straights (F and D currently use 93% and 98%). Skill differs in corners.
- Catch-up: at most about 8% in every tier when far behind, fading to zero near the player.
- Mistakes: about half as often (F about once per 60 s), rarer in higher tiers.
- Difficulty rises by chapter; Kings stay hardest; the help after three King losses stays.
- Check with a small batch of bot races per tier (about 10) with average upgrades. The bot is only a stand-in for a player, so report the win counts and say it needs checking by hand.

## Part 5. Shop unlocks by level

| Item | Level |
|---|---|
| Engine, brakes, tyres: Budget / Sport / Pro | 1 / 8 / 18 |
| Suspension, transmission: Budget / Sport / Pro | 3 / 10 / 21 |
| Turbo, nitrous: Budget / Sport / Pro | 5 / 13 / 25 |
| Body kits: Minimal / Sport / Widebody | 4 / 12 / 22 |
| Rims: Five+Mesh / Split six+Steelie / Weave+Block | 2 / 9 / 16 |
| Decals: first / second / third group | 6 / 14 / 20 |

- Car level rules stay as now. Gold still skips the level for cars, but never for parts or kits.
- A part or kit won before its level goes into the inventory and can be fitted when the level is reached.
- Everything already owned or fitted stays usable.
- Drift Wizard parts remain roulette only.
- Locked items stay visible, greyed out, with "Unlocks at level N". The shop names the next unlock and has an "available now" filter. The results screen lists what a level-up unlocked, with a button to the shop.

## Part 6. Cargo run and Kart Drift (story and Quest Board)
**Cargo run:** routes of 2-2.5 km through two-way traffic with up to 12 vehicles near the player (cars, buses, slow trucks) using cheap driving code that obeys the Part 2 rules. A light touch loses 1 box, a hard hit 2; sharp turns still slide boxes. 4 / 5 / 6 boxes delivered = 1 / 2 / 3 stars. Set the timer to suit the longer route.

**Kart Drift replaces Gymkhana:** 2 laps, every drift on the track scores, long drifts build a combo, hitting a wall ends it. Three score targets give the stars and show during the race. Remove cones and circles. Make a proper go-kart model (open frame, exposed wheels, engine, visible driver) to replace the generated `kart` body of vehicle `pipsqueak`. Taxi stays as it is.

## Part 7. Story: 18 new events (3 per chapter)
Existing events stay; the current gymkhana event becomes Kart Drift. Follow the patterns in `data/campaign.json`. Titles are working names. If a route id differs from the name here, use the matching real route and note it.

| Ch | Title | Type | Map and route |
|---|---|---|---|
| 1 | County Line | race | Prairie Junction, County Loop |
| 1 | Feed Store Run | cargo | Prairie Junction, Harvest Run |
| 1 | First Karts | kart drift | Prairie Junction, Main Street Loop |
| 2 | Half and Half | race | Patchwork Ridge, pass_descent |
| 2 | Uphill Argument | duel | Patchwork Ridge, stream_climb |
| 2 | Porch Lights | night sprint | Prairie Junction, county_road_run |
| 3 | Dock Rules | race | Ironhook Port, container_loop |
| 3 | Last Ferry | cargo | Ironhook Port, ferry_loop |
| 3 | Forest Clock | time | Patchwork Ridge, forest_loop |
| 4 | Night Shift | night sprint | Ironhook Port, night_shift |
| 4 | Express Lane | cargo | Midnight Bayline, capital_loop |
| 4 | Pier Judges | drift zones | Midnight Bayline, pier_loop |
| 5 | Two Runs Down | touge duel | Patchwork Ridge, full_pass |
| 5 | The Whole Mountain | race | Maple Switchbacks, full_mountain |
| 5 | Ridge Runners | pursuit | Patchwork Ridge, ridge_loop |
| 6 | Harbour Grand Prix | race | Ironhook Port, harbour_circuit |
| 6 | Pine Judges | drift zones | Pinewood, north_loop |
| 6 | Kart Final | kart drift | closed circuit, neck_circuit |

- King requirements: `king_cleared` 7 and `king_stars` 14. Kings already beaten stay beaten.
- The six Rematch Night events do not change.
- Check the story map screen fits 11 events per chapter in landscape on wide and narrow phones.

## Part 8. One final measuring pass
- Re-measure car performance ratings, event and King ratings, medal times and ghosts. Run long scripts in the background and read only the summary.
- Bump the save version; reset best times and ghosts once with a short notice. Keep money, level, cars, parts and story progress.
- Check every map's busiest spot against the Part 2 budgets on all three presets and list any that exceed them.
- Run the full GUT suite once.
- Finish with a short list of what I must check by hand on the phones.
