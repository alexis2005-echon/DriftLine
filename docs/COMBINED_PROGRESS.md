# Combined work: gameplay fixes, Expressway redesign, tests, APK

Branch `fix-phases`. No push, no merge. One commit per step.

| Step | Status | Commit | Key numbers | Open |
| --- | --- | --- | --- | --- |
| 0 Story card work | done | 852c0de | | |
| A1 AI route test | done | this commit | soak now builds walls; city:downtown_loop rival +24.1% before A2 |  |
| A2 Rivals | done | this commit | avg rival gap car 1 +6.8%, car 31 +8.3%, car 61 +6.0% (before +24% on city, car 1); 0 stuck, 0 DNF; wall hits 2+2 on coastal B/S | suburban hilltop_loop tier S rivals 9% faster than test driver (test driver is slow there: 40.6 s vs 38.4 s in tier B) |
| A3 Parts and cars | done | this commit | Pro parts before: engine 5.6%, transmission -0.9%, nitrous 9.5%; after: 4.6, 1.7, 4.3% (all qualities ordered); Pro bonus 13 to 12; stats raised on Blackjack, Outlaw, Highball, Arachne, Nordlys; King PR bars 128/235/340/455/547/668 | validate_roster has 34 CAR-01/triangle FAIL lines, identical before this work |
| A4 Targets | done | 88bb272 + this commit | drift goals = 35-100% of scripted score; economy F 10.7 to 12.0, S 6.0 to 19.3, first S car wait 559 to 71 races (F purse 440 to 340, S unlock 40 to 32); 327 boards and ghosts rebuilt once, every reference within stock time (test_time_trial 9/9) | economy tier A still 3.5 races per car (target 12-20): money saved while waiting for level 30 buys A cars at once; A rewards alone cannot fix it. Phone: medal times feel |
| A5 Non-visual fixes | done | this commit | far poles thin; suspect text fixed; focus loss pauses; tutorial never silent; real names moved to tools/; developer overlay debug-only; specs GDM-03/32, ENV-08 match data | music with no written source: menu_03, pursuit_01, race_03 to race_06; race_director PERF_FAIL still compares with 400k |
| B1 Foundation | done | this commit | test_ui_theme 12/12, screen smoke 0 script errors; 90 icons; Overpass from google/fonts | old colour names kept as aliases and Lilita One/Rubik still on disk until B8 |
| B2 First start and shell | done | this commit | screen smoke 15/15 screens 0 script errors; hub, story card and large-text room checks pass | UI audit still fails on Online (contrast) and Time trial (8 px tall at large text): redrawn in B6 |
| B3 Race HUD | done | this commit | HUD draw calls on Low: before 43/44/49 (avg 45.3), after 46/39/49 (avg 44.7); HUD, control, curve and police tests pass; bot circuit 0 script errors | phone: button places, label size, countdown sign |
| B4 Cars | done | this commit | garage and car shop on one screen; car details rebuilt; still picture rendered over 3 frames (fixes a torn car, old bug); makers 5/5, touch scroll 10/10, small fixes 4/4, shop 14/14, hub 10/10, tips and onboarding 8/8, screen smoke 0 script errors | 3 UI audit failures are from before B4 (Online contrast, Time trial height), fixed in B6; phone: car list scroll |
| B5 Workshop | done | this commit | 8 tabs in two groups, mockup cards; shop 14/14, touch scroll, decals, hub and tips tests pass (85/88 with the audit); screen smoke of the Workshop tabs 0 script errors | 3 UI audit failures from before (Online, Time trial), fixed in B6; phone: Setup sliders |
| B6 Events and driver | done | this commit | quick race, story map, PR prompt, events tiles, daily, time trial, online, driver room and trophies redrawn; test_trophies, audit, driver_look, hub_info, touch scroll, onboarding, screen anim, online pass (57/57); campaign, story, quest, king, landscape, audit pass (47/47); screen smoke 0 script errors. Tests changed on purpose: event_select (one screen, no map view), tandem (More tab), touch_scroll (map cards), trophies (tabs, not folding groups), audit (Trophies and Daily screens) | phone: story pins and quick race map cards are comfortable to tap |
| B7 Settings and after race | done | this commit | settings tabs on top with version and Credits; results in two steps with tabs; level up, rewards, pink slip, touge card, replay, photo, album, prompts and frame-rate offer redrawn; 76/76 in theme, settings, results, audit, dialog, scroll; screen smoke 0 script errors. Tests changed on purpose: results button wording, dialog price rows and Level up title, type scale steps, audit settings tabs | music has no written source; phone: results tap-through, replay bar reach |
| B8 Clean-up | done | this commit | Lilita One, Rubik, old colour names, HubDock, MapThumb and 7 unused functions removed; new splash art and icons (old ones in docs/ui-redesign/old_brand); theme, splash, audit, HUD, dialog, settings, online tests 63/63 after one stale rev-colour check updated; screen smoke 0 script errors | clothing colours and 3D character art keep their own hex values; one desktop capture after an import showed a torn garage picture, two reruns clean |
| C1 Full GUT | done | this commit | 133 scripts, 807 tests: 804 pass, 3 fail (driving rules tyre price, rival gutters, map life) and test_save_roster did not load | - |
| C2 Fix failures | done | this commit | all failed files pass on rerun. Test changes, each for a rule changed on purpose: tyre price 170 (A4 F purse); reference field now absent from every script (A5); gutter riding test turns the pays-off skip off (A2); rev blocks white (B3, fixed in B8). Test bug: map life cache kept tracks built on Low | rivals take almost no gutters since A2's rule; it follows the review text and A2's rival target, so left as is |
| C3 Soak and economy | done | this commit | AI soak all routes laps=2: PASS, 0 stuck, 0 DNF, 0 script errors. Economy first failed tier A (3.5 races per car); A gate 30 to 24, S 32 to 31: every tier 12.0-18.8, first S car wait 124 (103/103 level tests pass) | 3 gates tried (25/32, 24/31, 26/32), all passed; 24/31 had the shortest waits |
| C4 Bot races and smoke | done | this commit | circuit, sprint, tutorial bot races 0 script errors; screen smoke all 60 screens 0 errors. Pursuit threw 'Out of bounds' every tick (B3 rival labels read a field pursuit never fills): fixed, rerun 0 errors | - |
| C5 Final GUT | done | this commit | 134 scripts, 813/813 pass | - |
| D1 Version | done | this commit | version name 0.9.4, version/code 1 to 2; export now includes the font licence and archived track JSON, leaves out addons/gut | - |
| D2 Export | done | this commit | apk/DRIFTLINE-0.9.4-debug.apk, 101,371,601 bytes (96.7 MiB); the 29 Dec release APK on the Desktop was 89,456,431 | not installed; phone test open |
| D3 Check APK | done | this commit | signed with the Android debug key (v2, v3); versionCode 2, 0.9.4, arm64; 89/89 data JSON, Overpass licence and font in; no docs, specs, tests, tools or GUT files | - |
| D4 Commit | done | this commit | version change committed, APK git-ignored | - |

## Before and after

| Measure | Before | After |
| --- | --- | --- |
| Rival gap to the test driver, car 1 on city:downtown_loop | +24.1% | +6.8% average over all routes |
| Pro engine, transmission, nitrous gain | 5.6, -0.9, 9.5% | 4.6, 1.7, 4.3% |
| Races per new car, tiers F, S, A | 10.7, 6.0, 3.5 | 12.0, 17.8, 17.0 (every tier 12.0 to 18.8) |
| Wait for the first S car | 559 races | 124 races |
| Level that opens tiers A, S | 30, 40 | 24, 31 |
| HUD draw calls on Low | 45.3 | 44.7 |
| Full test run | first run 804 of 807, one file not loading | 813 of 813 |
| AI soak, all routes | - | 0 stuck, 0 DNF, 0 script errors |
| Android version | code 1, no name | code 2, 0.9.4 |

## Remaining
- Phone testing: everything in docs/PHONE_TEST_CHECKLIST.md. Nothing has run on a phone.
- tests/validate/validate_roster.gd (not part of GUT): 9 of 680 checks fail, the old category speed-order and car triangle-budget ones.
- Rivals take almost no gutters since the A2 rule.
- race_director PERF_FAIL still compares with 400k triangles.
- Music has no written source: menu_03, pursuit_01, race_03 to race_06.
- The APK is a debug build signed with the Android debug key: fit for testing, not for a store.

## Phone checklist notes
See docs/PHONE_TEST_CHECKLIST.md.

## Differences from the mockup
- Kept from the old game: filled star icon; the text size "Small" cannot go below 30 px; the OK fill is darkened to #187a4f (colour-blind fills too) for 4.5:1 contrast.
- Main menu: a level and next-tier card (the dock's level ring had no place), the new-player hint line, and a 3D stage instead of the painted car picture.
- Splash keeps the animated icon-to-wordmark intro (its first frame matches the Android splash icon). Story portraits are drawn shapes; there is no painted art. Line-up cards show the rival's car, not a PR.
- Race HUD: rival labels are kept (at most two; the mockup has none). Radio lines have no portrait. The Police Pursuit tools, heat and hunted list keep their old behaviour in the new style. The countdown has no 3-2-1-Go chips (mockup preview controls). The pause card shows the route name, not a place tag for time trials.
- Garage: the filter row also has the four category and six maker icon chips. "Details" and the photo button sit above the picture, not on it. Part slots, paint and the garage-room chooser are on the car details screen.
- Workshop: the old Workshop menu room is gone; the sign opens the Parts tab, as in the mockup. Tyre, kit and roulette prices keep both Drift Dollars and Gold (the mockup shows one), tyre cards keep the grip on all six road types, the decal zones stay one bar (not chips) and saved sets keep their actions under the cards.
- Events and driver: Quick race has a third tab, More, for the special runs. Tier Kings, Test drive, Lessons and Online sit in a second row under the six Events tiles. The story map keeps its row of stops in place of the chapter line. The Driver room has no "Parts fitted" total (the Workshop shows it) and no Settings button (the gear is in the menu bar). Trophies has one tab per trophy group, not the mockup's four. Online keeps its own four tabs.

- Settings and after the race: "High-contrast plates" is new (from the mockup) and takes effect from the next race. The level-up stays a window over the screen with its button "Take all". The album has no Share button and lists only this phone's in-game pictures, or the last one saved to Pictures. Music tracks are credited by title only: no written source was found.

- New splash art and app icon: green ground, ink D, the car turned yellow, the name in Overpass Black italic. The splash tagline stays at the top, not under the name.

## Not built (listed as open)

Low quality triangles and draw calls outside the HUD, the 18 new story events, off-road slowdown by terrain, police cutscenes, the longer tutorial, real online play.
