# DriftLine Game Review and Fix Plan

**Reviewer role:** independent lead game reviewer, senior QA for mobile racing. No stake in the work, and no points for effort.

**Build reviewed:** branch `fix-phases`, commit `cbd1c6d` (29 December 2026) · **Judged with:** `DRIFTLINE_Critique_Criteria.md` · **Game files changed:** none

## 1. Verdict

**Not ready for the public. Provisional score: 51 out of 100, with 84 of 179 checks tested.**

DriftLine is built well and tuned badly. The race rules are correct, the menus look like one game, and the night races look good. But the races are not a contest: rivals are far too slow, and they get *worse* as the tiers go up. The other big problems are of the same kind. Systems exist and work, but their numbers no longer agree with each other.

**The most useful result:** I found why the rivals are slow and tested a fix on a copy of the game. Three small changes to the rival driver took them from 11-55% slower than the test driver to about 3-13% slower on most routes, in Tiers F, B and S.

**My advice:** add no new features until phases 1 to 3 below are done. Every new mode now adds more numbers to balance on top of a base that is still moving.

### What is good. Protect it.

1. **Race rules.** Laps, checkpoints, respawns, clean-race bonus and wrecks all behave as designed. All 55 routes were finished with nobody stuck.
2. **Look and menus.** One style across 16 screens, one clear main button on each, and a believable night road.
3. **Story writing.** Short, funny and with real characters. Nita and Ada are better written than in most mobile racers.

### How far this review can be trusted

- I ran the real game in a software renderer, recorded a circuit, the tutorial and a night police race, and looked at 16 screens. The pictures are in the HTML version.
- Two test drivers raced all 55 routes. The **test driver** below is the game's own scripted player, which uses only the arrows and the handbrake. It is steady, so an average person will be slower.
- The footage came from the commit just before `cbd1c6d`. That commit did not touch the HUD, maps or menus. Race pace was measured again after it.
- **I did not test on a phone and no new player took part.** Driving feel, sound, touch comfort and frame rate are unproven. Those 95 checks are listed as not tested, not as passed.

## 2. Scores

Meeting every standard gives 67. "Provisional" means under 70% of the area was tested. Areas with fewer than 3 tested checks get no score; I added that rule so one check cannot decide a whole area.

| Area | Weight | Tested | Score | Reading |
| --- | ---: | ---: | ---: | --- |
| First ten minutes and tutorial | 6 | 5 of 10 | 60 | Usable, provisional |
| Driving and drifting | 11 | 1 of 12 | - | Not scored |
| Controls and camera | 6 | 3 of 9 | 56 | Usable, provisional |
| Race rules and logic | 8 | 10 of 12 | 67 | On standard |
| Rivals and difficulty | 7 | 5 of 10 | 47 | Weak, provisional |
| Contact, damage and road hazards | 5 | 4 of 11 | 58 | Usable, provisional |
| Race HUD and feedback | 6 | 5 of 10 | 53 | Usable, provisional |
| Menus, garage and shop screens | 6 | 7 of 12 | 62 | Usable, provisional |
| Maps and tracks | 6 | 4 of 10 | 42 | Weak, provisional |
| Special modes and quests | 4 | 4 of 11 | 42 | Weak, provisional |
| Story, events and long-term goals | 4 | 5 of 9 | 47 | Weak, provisional |
| Economy, upgrades and balance | 5 | 7 of 10 | 30 | Weak, held at 30 by a ★ check |
| Graphics, cars and weather | 5 | 4 of 10 | 55 | Usable, provisional, held at 55 by a ★ check |
| Sound, music and vibration | 2 | 0 of 7 | - | Not scored |
| Speed, heat and loading | 7 | 3 of 10 | 44 | Weak, provisional |
| Stability, saves and fair play | 5 | 7 of 9 | 52 | Usable |
| Accessibility and settings | 3 | 4 of 8 | 67 | On standard, provisional |
| Identity and release readiness | 4 | 6 of 9 | 33 | Weak, provisional |
| **Whole game** | **100** | **84 of 179** | **51** | **Provisional** |

**Release gate: failed on all three rules.**

- Critical checks: 14 of 35 are not tested, and 5 more scored below standard (RIVAL-1, HUD-2, MONEY-2, LOOK-2, SHIP-1).
- Areas under 50: Rivals and difficulty, Maps and tracks, Special modes and quests, Story, Economy, Speed, heat and loading, Identity and release readiness.
- Open serious (S2) problems: 6.

## 3. Problems, worst first

Severity: **S2** hurts most players or most races. **S3** is noticeable. **S4** is polish. I found no S1 (crash, lost progress or a race that cannot finish).

### Serious (S2)

**1. Rivals are far too slow, and higher tiers are worse.** `RIVAL-1, RIVAL-9` · fix in phase 1

| Rival's lap compared with the test driver in the same car | Tier F | Tier B | Tier S |
| --- | ---: | ---: | ---: |
| Now, average of 6 routes | 20% slower | 34% slower | 43% slower |
| The project's own target (SYS-03, tier F) | 2-8% slower | - | - |

In full 3-lap races on Closed Circuit, the *winning* rival finished about 35 s behind the test driver's pace in Tier F and about 60 s behind in Tier S. Three causes:

- **They corner by the wrong rule.** Rivals plan corners with a plain grip formula. A sliding car in this game can turn much faster than that, so the player's main skill is one the rivals barely use.
- **They brake for walls that are not in the way.** The wall check looks 0.8 s straight ahead, so on any bend at speed it sees the outside barrier and cuts their speed by 30%.
- **They brake hard to enter gutters.** I logged a Tier S rival going from 164 to 60 km/h to collect a 15% gutter boost. Tier S takes 95% of gutters and Tier F takes 20%, which is why the best rivals do worst.

**2. Medals and time limits no longer match the game.** `MODE-8, MODE-9` · fix in phase 1

The speed change made every lap longer, but the medal times are still the old ones. On 52 of 54 routes the test driver in the stock starter car misses even bronze. Time-medal stars in the story are affected too. The test driver also runs out of time in two quests, Night Fares and Cone Clusters. Your speed plan already lists this step, so finish it before anyone tests the build.

**3. The Pro transmission makes a car slower.** `MONEY-2` · fix in phase 1

Since the speed change, the game's own test measures it at 0.9% *slower* than the stock part over 3 cars on Closed Circuit. Cars rarely reach the extra top speed they paid for. Pro nitrous now gives 9.5%, almost double the 5% the test allows for any part, so one part is a trap and another is the only sensible buy.

**4. Drift targets in the story go up and down at random.** `STORY-3` · fix in phase 1

Event 6-1 asks for 43% of the test driver's score. Event 7-2 asks for 255%. Even inside chapter 7 the range is 156% to 255%. The full table is in phase 1.

**5. The corner warning is covered by name tags.** `HUD-2, HUD-5` · fix in phase 2

The corner arrow, its text, rival names, the rival card and the "Sees you" tag all use the same spot: the road ahead. In my night race, "Medium left, 70 m" was unreadable just before the corner. The player needs that spot more than any other.

**6. Low quality is over its own limit.** `PERF-3, PERF-4` · fix in phase 3

| Race on Low, single moment 6 s after the start | Draw calls (limit 100) | Triangles (limit 120,000) |
| --- | ---: | ---: |
| Midnight Bayline, night | 140 | 105,000 |
| Closed Circuit | 146 | **178,000** |
| City Downtown | 145 | **172,000** |
| Mountain Ridge, night | 133 | 85,000 |

Medium and High were inside their limits. Low is the setting for the weakest phones, and it is the only one that fails. This does not prove a low frame rate; only your phones can show that.

### Noticeable (S3)

| # | Problem | Proof | Fix |
| ---: | --- | --- | --- |
| 7 | **The AI route test gives a false pass.** One script fails to load in test mode, so rivals have been tested without building walls since 28 December. | `port_builder.gd` lines 357 and 366 use `Config`, which does not exist there. With it repaired, the test still passes. | Phase 1 |
| 8 | **Far power poles become thick brown slabs**, then snap back into poles. It is on the first road a new player sees. | A pole with no far shape is drawn as a solid box, 2.2 m wide and 9.5 m tall. The wind pump, swing set and paddock tent have the same fault. | Phase 4 |
| 9 | **The tutorial goes silent.** The counter said 2/6 for about 10 s with no instruction. When the hint does show, its bar covers the road ahead. | Tutorial recording | Phase 4 |
| 10 | **Four cars are bad buys.** Blackjack, Outlaw, Highball and Arachne cost more than a car of the same tier that is equal or better in every stat. | `cars.json`. More widely, 45 of 69 cars cost more than a same-tier car with a higher PR. | Phase 4 |
| 11 | **The money curve has a fast start and a long gap.** A new car every 9.4 races in Tier F (target 12-20), then 223 races before the first Tier S car. | The game's own economy simulation, which now fails | Phase 4 |
| 12 | **The story contradicts the game.** Ada says "two suspects" in 4-4, 5-5 and 6-5. All three have four. A loading tip still names the Takedown bar, which was removed. | `story.json`, `campaign.json`, `loading_screen.gd` | Phase 4 |
| 13 | **The early story repeats itself.** Hilltop Loop is used in 5 of 8 events in chapter 1, and Dirt Rally Loop in 6 of 8 in chapter 2. Prairie, Ironhook and Patchwork have no story event at all. | `campaign.json` | Phase 5 |
| 14 | **Coming back from a call drops you into a moving car.** Buttons are released, but the race does not pause itself. | `race_input.gd`. The exact behaviour still needs a phone. | Phase 4 |
| 15 | **Release basics are missing.** No version name, no credits screen, and the font licence files are left out by the export filter. | `export_presets.cfg`, `scripts/ui` | Phase 5 |
| 16 | **Real car names ship inside the APK.** Players never see them, but all 69 can be read in `cars.json`. Also, 6 of 10 music tracks have no written source. | `design_reference_dev_only` field, audio README | Phase 5 |
| 17 | **Players can switch on developer tools** in Settings, More. | `settings_screen.gd` line 290 | Phase 5 |

### Polish (S4)

- **Garage and Shop previews are crowded.** View buttons, room buttons and the car name sit on the car. "No Nitrous - no nitro" says the same thing twice.
- **Specs and data disagree.** Brake 12 or 15 m/s². Spikes 70-125 m or 100-180 m. Curve arrow up to 150 m or 350 m. Medium triangles 400,000 or 250,000.
- **Car types blur together.** The spec says Powerhouse cars have the highest top speed. In Tiers D, C, B and A they do not.
- **The roulette wheel looks more generous than it is.** All 8 slices are the same size, but the real chances run from 2% to 28%. The odds are published, so this is about honesty of the picture, not a wrong number.
- **Log noise.** One engine warning from `map_life.gd` line 339 repeated 23 times in 50 s and can hide real errors.

### Opinion

**The new launch may be too slow.** The starter now needs about 22 s to reach 100 km/h, by your own speed plan. The speedometer is honest now, which is right. But a slow launch also makes every mistake cost more, and new players make the most mistakes. Try the half cut from that plan on a phone before you rebalance anything.

## 4. The plan

The order matters. Rivals, medals and drift targets all depend on speed, so speed must be settled first. Effort: **S** small, **M** medium, **L** large.

### Phase 0: Settle the speed (S, needs you)

1. Build two APKs: the current one (`accel.scale` 0.15) and the half cut (0.3, with the matching values from section 5 of `DRIFTLINE_Speed_Match_Plan.md`).
2. Drive the starter and one Tier S car on both phones, 3 races each.
3. Pick one and do not change it again until phase 5 is done.

**Done when:** you have chosen one value. My recommendation is the half cut, if it feels better to you in the first corner after a crash.

### Phase 1: Make races a contest (M)

**1.1 Repair the AI test first (S).** In `scripts/maps/port_builder.gd`, replace the two `Config.physics` uses with the safe lookup that `map_builder.gd` already has in `_physics()`. Then make the test stop with an error if any script fails to load.

**1.2 Fix the rival driver (M).** All three changes are in the copy I tested:

| Change | Where | What to do |
| --- | --- | --- |
| Corner by what a slide can hold | `ai_driver.gd`, where `free_speed` is set | For each point ahead, use a speed between the grip speed and `drift_rate / curve x 0.85`. Then allow for the distance left to brake, instead of slowing at once for the tightest point in view. |
| Stop false wall braking | `walls.json`, `ai_lookahead.seconds` | 0.8 to 0.2 |
| Take a gutter only when it pays | `ai_driver.gd`, `_aim_gutter()` | Skip it when its safe speed is under 85% of the current speed |

Results on 6 routes, rival compared with the test driver in the same car (minus means faster):

| Version | Tier F | Tier B | Tier S | Rival wall hits |
| --- | ---: | ---: | ---: | ---: |
| Now | +11 to +25% | +17 to +42% | +25 to +55% | 0 |
| All three, half drift skill | **+5 to +8%** | **+3 to +13%** | **-9 to +12%** | 4 |
| All three, full drift skill | +3 to +6% | +2 to +9% | -11 to +11% | 11 |

Start with **half drift skill for every tier** and use that one number as the difficulty setting. One route, City Downtown, needs a check in Tier S, where rivals became 9% faster than the test driver.

**1.3 Rebalance the parts, then the ratings (M).** Retune the gears in `physics.json` and the nitrous push until `test_car_rating.gd` passes: every Pro part gives 0.5% to 5%. Then run `car_pace.gd` and `rate_cars.py`, and check the event PR limits.

**1.4 Rebuild all medal times, ghosts and time limits (S)** with `gen_medal_times`, and raise the taxi, gymkhana and other quest clocks until `test_quest_balance.gd` passes. Also add a test that fails if the reference time is slower than the weakest stock car. That was already true on 11 of 327 boards before the speed change.

**1.5 Reset the drift targets by rule (S).** Give each chapter a share of the test driver's score, and add 10 points for a King. Suggested shares: 35, 50, 60, 70, 80, 90 and 100%.

| Event | Target now | Test driver scores | Target is | Suggested target |
| --- | ---: | ---: | ---: | ---: |
| 1-1 | 4,000 | 19,687 | 20% | 7,000 |
| 1-3 | 2,500 | 5,262 | 48% | 2,000 |
| 1-K | 9,000 | 19,687 | 46% | 9,000 |
| 2-1 | 25,000 | 34,048 | 73% | 17,000 |
| 2-5 | 30,000 | 34,048 | 88% | 17,000 |
| 2-K | 45,000 | 52,658 | 85% | 32,000 |
| 3-1 | 8,000 | 9,784 | 82% | 6,000 |
| 3-6 | 5,000 | 5,149 | 97% | 3,000 |
| 3-K | 10,000 | 9,784 | 102% | 7,000 |
| 4-1 | 18,000 | 28,356 | 63% | 20,000 |
| 4-K | 12,000 | 5,948 | 202% | 5,000 |
| 5-1 | 14,000 | 13,190 | 106% | 10,500 |
| 5-K | 85,000 | 68,190 | 125% | 61,000 |
| 6-1 | 32,000 | 74,726 | 43% | 67,000 |
| 6-4 | 28,000 | 54,490 | 51% | 49,000 |
| 6-K | 45,000 | 82,428 | 55% | 82,000 |
| 7-1 | 68,000 | 43,631 | 156% | 44,000 |
| 7-2 | 80,000 | 31,341 | 255% | 31,000 |
| 7-3 | 9,000 | 4,217 | 213% | 4,000 |
| 7-4 | 12,000 | 6,068 | 198% | 6,000 |
| 7-5 | 80,000 | 48,621 | 165% | 49,000 |
| 7-6 | 115,000 | 49,302 | 233% | 49,000 |

These numbers are for today's speed. Work them out again after phase 0.

**Done when:** in all six tiers the rival gap is 2-12%, the test driver can win gold in the middle car of a tier, the full test suite passes, no drift target is out of order, and you win about half of 10 normal races on your phone.

### Phase 2: Clear the road ahead (S to M)

1. **Reserve the spot.** Nothing may be drawn over the corner arrow and its text. If a name tag, rival card or "Sees you" tag would touch it, hide that label.
2. **One label per rival, two at most on screen:** the nearest rival ahead, plus the one that sees you. Put "Sees you" inside the rival card instead of above it.
3. **Warn less.** Do not show the arrow for "Easy" corners, and lower the longest warning from 350 m toward the 150 m in the spec.
4. Add a layout test that places three rivals ahead during a corner and fails if any label overlaps the warning.

Files: `race_hud.gd`, `curve_arrow.gd`, `car_controller.gd` (tags), `feedback.json`.

**Done when:** the corner warning is readable in every frame of a night police race with a full grid.

### Phase 3: Bring Low inside its limits (M to L)

1. **Measure on both phones first.** Record frame rate, draw calls and triangles in Closed Circuit, City Downtown and an Ironhook night chase.
2. If Low already holds 60 FPS, raise the limit to match and stop here. Do not remove detail to satisfy a number.
3. If it does not, start with triangles on Closed Circuit and City, because they are the furthest over. Terrain is the largest single part of both maps.
4. Then lower draw calls: use larger prop groups on Low, and one shared mesh for far cars.

**Done when:** Low holds a steady 60 FPS on both phones, or a steady 30 where the phone cannot reach it.

### Phase 4: Fix what players trip over (M)

| Fix | How | Effort |
| --- | --- | --- |
| Slab poles | Add a thin "pole" far shape in `prop_kits.gd`. Use it for `power_pole` and `wind_pump`, and draw nothing far away for `swing_set` and `tent_paddock`. | S |
| Silent tutorial | Show a short "Nice! Next lesson ahead" line between steps, and move the hint bar to the message box at the left. Fold this into your new tutorial plan. | S |
| Bad buys | Price each car from its tier *and* PR, so a higher price always buys more PR in the same tier. Where a type is meant to be different, show its strength on the card. | M |
| Money curve | Lower the Tier F first prize from 440 to about 340 DD. For the Tier S gap, open the first S car at level 36, or add a Tier A goal that pays toward it. Run the economy simulation again. | S |
| Story mistakes | Change "two" to "four" in 4-4, 5-5 and 6-5 and fix their radio lines. Rewrite the Takedown tip. Add a test that compares suspect counts with the text. | S |
| Return from a call | Open the pause menu when the app loses focus during a race. | S |
| Garage and Shop | Move the view buttons under the preview, and keep only the name and PR on it. | S |

**Done when:** the economy simulation passes, no car is a worse buy than a cheaper one in its tier, and a new player finishes the tutorial without asking a question.

### Phase 5: Release basics and variety (M)

1. Set the version name, and show it in Settings with a **Credits** page: fonts, music, maps. Include the font licence texts in the APK.
2. Remove `design_reference_dev_only` from the exported `cars.json`. Write down the source of the 6 music tracks.
3. Show the developer switch only in debug builds.
4. Build your planned 18 story events, and put them first where the story repeats: chapters 1 and 2, on Prairie, Patchwork and Ironhook.
5. Make specs and data agree on the four numbers listed under Polish.

**Done when:** a stranger can install the APK, find the version and credits, and play chapter 1 without driving one loop five times.

### Phase 6: Prove it with people (you and 5 new players)

1. Do the 95 checks I could not do, starting with the 14 untested critical ones listed below.
2. Give 5 people the phone for 15 minutes. Say nothing, then ask the 10 questions in the criteria.
3. Score again with the same criteria and compare.

| Critical check still open | What to do |
| --- | --- |
| START-2 Learn by doing | A new player steers, drifts, holds a combo, drifts a corner and fires nitrous with no help from you (New player) |
| DRIVE-1 Drift start | Handbrake plus steering opens the slide smoothly: no sudden snap out (Phone) |
| DRIVE-2 Drift exit | On release the car is straight within 1 second and does not whip back or keep sliding (Phone) |
| CTRL-2 Thumb comfort | Three races in a row cause no cramp and no accidental press (Phone) |
| HUD-1 One-glance read | Place, laps or distance, speed and health are each read in about half a second (New player) |
| MAP-1 Route is clear | A first-time driver never wonders where the road goes, at any junction or closed exit (New player) |
| MODE-1 Clear goal | In every mode the player knows the goal, the clock and how to fail within 10 seconds (New player) |
| STORY-1 Always a next step | The player always sees what to do next and what it unlocks (New player) |
| LOOK-1 Road is readable | Road edge, cars and hazards are visible in night, rain, fog, storm and lights-off at half brightness (Phone) |
| SOUND-1 Clean playback | No clipping, stuck loop, gap or missing sound, on phone speaker and earphones (Phone) |
| PERF-1 Frame rate | Low and Medium average 60 FPS on both test phones; if a phone cannot, the 30 FPS option is steady (Phone) |
| PERF-2 Worst moment | A night police chase with the full grid has no freeze longer than 0.1 second (Phone) |
| SAFE-1 No crash | No crash or freeze in 20 mixed races and every menu, on both phones (Phone) |
| SHIP-2 Clean install | The APK installs, opens and reaches a race on a phone that never had it, in aeroplane mode (Phone) |

## 5. What I need you to decide

| Decision | My recommendation |
| --- | --- |
| Current launch or half cut? | Half cut, unless the current one feels better on your phone |
| How strong should rivals be? | Half drift skill in every tier, then adjust after 10 races by hand |
| Pause new features until phase 3 is done? | Yes. This is a pause, not a cut. Everything you planned stays on the list. |

## 6. Every check I scored

0 broken or missing, 1 works but noticeable, 2 meets the standard. I gave no 3s: that needs a phone or a player. Where a check also asks for a phone or player test, only the part named under "Basis" was done, so treat a 2 as "no fault found so far".

| Check | Score | Basis | Evidence |
| --- | ---: | --- | --- |
| START-1 ★ Control choice | 2 | Code | The game asks once, and the steering, drift and combo hints change with the answer. |
| START-3 Length | 2 | Code | The step time limits add up to 176 s, so it always ends inside 3 minutes. |
| START-4 Hint wording | 1 | Footage | The hint bar covers the road ahead. After step 1 the counter said 2/6 for about 10 s with no instruction. |
| START-6 Skip and reward | 2 | Code | Skip asks first, the reward pays once, and the finished flag is saved. |
| START-7 Later lessons | 2 | Code | All 8 one-line tips exist and each shows once. |
| DRIVE-4 Grip driving | 2 | Code | Steering alone never starts a drift; the tests cover it. |
| CTRL-1 ★ No missed input | 2 | Code | Steering, handbrake and nitrous register together in the input tests. |
| CTRL-6 HUD editor | 2 | Code | The editor blocks overlaps and saves only a clean layout. |
| CTRL-9 Pause and focus | 1 | Code | Buttons are released, but the race does not open the pause menu, so it carries on at speed on return. |
| RULES-1 ★ Correct finish | 2 | Code | Place, laps and time are right in the tests and in every bot race. |
| RULES-2 ★ Checkpoints | 2 | Code | A skipped checkpoint or a cut does not count the lap. |
| RULES-3 ★ No dead race | 2 | Code | All 55 routes were finished by both test drivers with 0 stuck and 0 unfinished. |
| RULES-5 Missed checkpoint | 2 | Code | Respawn and the 3 s penalty are applied once. |
| RULES-6 Respawn | 2 | Code | Respawns return to the event road and avoid drops. |
| RULES-7 Wrong way | 2 | Code | The warning is set for 2 s. |
| RULES-9 Score and combo | 2 | Code | Angle, speed and combo rules match the spec, up to x5. |
| RULES-10 Clean race | 2 | Code | Bonus paid on a clean race only. |
| RULES-11 Wreck | 2 | Code | A wrecked car rolls out and is listed last; results open after 3 s. |
| RULES-12 Restart | 2 | Code | A restart keeps the track and weather and rebuilds the cars. |
| RIVAL-1 ★ Win rate | 1 | Bot runs | The best rival lost to the test driver by about 35 s (Tier F) and 60 s (Tier S) over 3 laps. |
| RIVAL-2 ★ No visible cheating | 2 | Code | Catch-up help is small: 6% at Tier F down to 2.5% at Tier S. |
| RIVAL-3 Matching | 2 | Code | Rivals are capped at 30 PR above the player, with a PR gate on events. |
| RIVAL-8 Same rules | 2 | Code | Rivals use the same car physics, slopes, gutters, weather and hits. |
| RIVAL-9 Difficulty curve | 0 | Bot runs | Backwards: rivals fall further behind as the tier rises (about 20% at F, 34% at B, 43% at S). |
| HIT-1 ★ Solid world | 2 | Code | Wall, fence and car contact tests pass. |
| HIT-2 ★ No invisible walls | 2 | Code | The invisible-wall scan passes. |
| HIT-6 Health | 2 | Code | Damage, steps and free patch match the rules. |
| HIT-10 Leaving the road | 1 | Code | Off the road, every map uses the same gravel grip. There is no slowdown by terrain yet (already on your list). |
| HUD-2 ★ Road stays clear | 1 | Footage | The corner arrow, name tags, rival card and "Sees you" tag all sit on the road ahead. |
| HUD-3 Layout | 2 | Code | Matches the current layout spec. |
| HUD-4 Message order | 2 | Code | The message box shows one message at a time, most urgent first. |
| HUD-5 Curve arrow | 1 | Footage | "Sees you" covered the words "Medium left, 70 m" just before the corner. |
| HUD-9 Hidden when unused | 2 | Code, footage | No nitrous button without the part. |
| MENU-1 ★ Fast to race | 2 | Code, footage | Story: 2 taps. Quick race: 3 taps or fewer. |
| MENU-2 ★ No dead end | 2 | Code | Every screen has back; Android back is handled. |
| MENU-3 One main action | 2 | Footage | One large orange action on each screen I saw. |
| MENU-4 Same style | 2 | Code, footage | Fonts, colours and buttons are consistent across 16 screens. |
| MENU-5 No clutter | 1 | Footage | In Garage and Shop, buttons and names sit on top of the car and the wall sign. |
| MENU-10 Prompts | 2 | Code | Prompts say what is lost, and the safe choice is the big one. |
| MENU-11 Results | 2 | Code, footage | The sums add up and there is a clear Continue. |
| MAP-2 ★ Clean road | 2 | Code | Road, barrier and grid checks pass on every route. |
| MAP-8 Scenery | 1 | Footage | Closed Circuit and Prairie have long empty grass stretches. |
| MAP-9 Landmarks | 1 | Code | City, Prairie and Ironhook have no landmark in the landmark data. |
| MAP-10 Length | 1 | Bot runs | 11 of 23 sprints are over in under a minute for the test driver. |
| MODE-4 Police in races | 2 | Code | Police hazards keep a 5 m gap and warn 150 to 250 m ahead. |
| MODE-7 Highway run | 2 | Code | Highway traffic always leaves a reachable free lane. |
| MODE-8 Time trial and ghost | 0 | Bot runs | Medal times are from before the speed change. On 52 of 54 routes the test driver in the stock starter misses even bronze. |
| MODE-9 Quests and cargo | 1 | Test suite | The test driver now runs out of time in Night Fares (taxi) and Cone Clusters. |
| STORY-2 ★ No hard stop | 2 | Code | Skip after 3 fails, help after 3 losses, and free loaners. |
| STORY-3 Goals make sense | 1 | Bot runs | Drift targets run from 20% to 255% of what the test driver scores. |
| STORY-4 Variety | 1 | Code | Chapter 1 uses Hilltop Loop 5 times in 8 events; chapter 2 uses Dirt Rally Loop 6 times in 8. |
| STORY-7 Writing | 1 | Code | Ada says "two suspects" in three events that have four. A loading tip names the removed Takedown bar. |
| STORY-9 Trophies and medals | 2 | Code | 53 trophies in several groups, each paid once. |
| MONEY-1 ★ Fair pay | 2 | Code | Drift pay is a quarter of the purse in every tier, capped at half. |
| MONEY-2 ★ No trap purchase | 0 | Code, test suite | A Pro transmission makes the car 0.9% slower. Also, 4 cars are equal or worse in every stat than a cheaper car of the same tier. |
| MONEY-3 Pace | 1 | Simulation | Tier F takes 9.4 races a car (target 12 to 20). Then 223 races pass before the first Tier S car. |
| MONEY-4 No grind wall | 2 | Code | An average repair costs 1% to 5% of a win. |
| MONEY-5 No broke player | 2 | Code | Free patch to 40 health, and worn tyres still drive. |
| MONEY-8 Level unlocks | 2 | Code, footage | Locks show the level or the PR that is needed. |
| MONEY-9 Roulette | 2 | Simulation | 100,000 spins matched the published odds, and the pity counter is shown. |
| LOOK-2 ★ No flicker | 1 | Footage | Far power poles turn into thick brown slabs, then snap back to poles. |
| LOOK-3 Car models | 2 | Footage | Cars read as real cars with clean decals and wheels. |
| LOOK-4 One art style | 2 | Footage | Cars, props and UI look like one game. |
| LOOK-8 Night | 2 | Footage | Headlights and lamps make a believable, readable night road. |
| PERF-3 Draw budget | 1 | Rendered run | Low used 133 to 146 draw calls in 4 races (limit 100). Medium (112, 148) and High (160) passed. |
| PERF-4 Triangle budget | 1 | Rendered run | Low drew 178,000 and 172,000 triangles on 2 of 4 races (limit 120,000). |
| PERF-10 Install size | 2 | Code | Docs, tools and tests are now left out of the APK. |
| SAFE-2 ★ Save is safe | 2 | Code | The save is written after every reward and purchase, with a backup. |
| SAFE-3 Old saves | 2 | Code | Old-save tests pass. |
| SAFE-4 Exactly once | 2 | Code | One-time rewards are tested as paid once. |
| SAFE-6 Clean log | 1 | Bot runs | No script errors in races, but the same engine warning repeated 23 times in 50 s. |
| SAFE-7 Tests | 1 | Code | 798 of 803 tests passed. Three of the failures are real (parts, taxi, gymkhana). The other two only needed docs files that I left out of my copy. But the AI route test has run without building walls since 28 December. |
| SAFE-8 Tampering | 2 | Code | Edited saves and a clock set back give nothing; the offline limits are written down. |
| SAFE-9 Spec matches game | 1 | Code | Brake, spike distance, curve arrow and triangle limits differ between specs and data. |
| ACCESS-1 ★ Text and touch size | 2 | Code | The screen check for contrast, touch size and text size passes. |
| ACCESS-2 Not colour alone | 2 | Code | Cues carry words or shapes in all three colour-blind modes. |
| ACCESS-3 Reduced motion | 2 | Code | Reduced motion turns off every listed effect. |
| ACCESS-5 Text size | 2 | Code | The layout checks pass at all three screen ratios. |
| SHIP-1 ★ Legal safety | 1 | Code | No real name is shown, but 69 real car names sit inside cars.json in the APK. 6 of 10 music tracks have no written source. |
| SHIP-3 ★ Consent | 2 | Code | Nothing is logged without consent, and there is no network code. |
| SHIP-5 Version | 0 | Code | The version name is empty and no screen shows a version. |
| SHIP-6 Nothing unfinished | 1 | Code | "Developer overlay" is a normal switch in Settings, More. |
| SHIP-7 Unready features | 2 | Footage | Online says "coming soon" and blocks nothing. |
| SHIP-8 Credits | 0 | Code | There is no credits screen, and the font licence files are not included in the APK. |

**Not tested (95):** START-2, START-5, START-8, START-9, START-10, DRIVE-1, DRIVE-2, DRIVE-3, DRIVE-5, DRIVE-6, DRIVE-7, DRIVE-8, DRIVE-9, DRIVE-10, DRIVE-11, DRIVE-12, CTRL-2, CTRL-3, CTRL-4, CTRL-5, CTRL-7, CTRL-8, RULES-4, RULES-8, RIVAL-4, RIVAL-5, RIVAL-6, RIVAL-7, RIVAL-10, HIT-3, HIT-4, HIT-5, HIT-7, HIT-8, HIT-9, HIT-11, HUD-1, HUD-6, HUD-7, HUD-8, HUD-10, MENU-6, MENU-7, MENU-8, MENU-9, MENU-12, MAP-1, MAP-3, MAP-4, MAP-5, MAP-6, MAP-7, MODE-1, MODE-2, MODE-3, MODE-5, MODE-6, MODE-10, MODE-11, STORY-1, STORY-5, STORY-6, STORY-8, MONEY-6, MONEY-7, MONEY-10, LOOK-1, LOOK-5, LOOK-6, LOOK-7, LOOK-9, LOOK-10, SOUND-1, SOUND-2, SOUND-3, SOUND-4, SOUND-5, SOUND-6, SOUND-7, PERF-1, PERF-2, PERF-5, PERF-6, PERF-7, PERF-8, PERF-9, SAFE-1, SAFE-5, ACCESS-4, ACCESS-6, ACCESS-7, ACCESS-8, SHIP-2, SHIP-4, SHIP-9.
