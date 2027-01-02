# DriftLine beta readiness: Claude report

Date: 2026-12-31. Branch `brake-physics`.
Checked: the project at commit `c4399cb`. Commit `20cd75a` (photo album) landed during the check, so it was only read, not run. Line numbers are from `c4399cb` unless noted.

## Verdict: Ready after fixes

The game is stable: it loads clean, old saves open, and every mode that was driven started and restarted without a crash. Two blockers must be fixed first:

1. There is no release signing key. The 0.9.5 APK is signed with the Android debug key.
2. A paid body kit (Rennwolf "Wolfpack GT") disappears when the game is restarted, and the money is gone.

Ten major issues should also be fixed before testers get a build. Frame rate on the two phones is not confirmed.

Issues: **2 Blocker, 10 Major, 9 Minor.**

## Results

| Area | Result | Notes |
| --- | --- | --- |
| 1. Build | **Fail** | Imports on Godot 4.8 with no errors. An exported pack loads and runs headless. Signing, version code and vibration permission are wrong. |
| 2. Crash risks | **Pass** | No crash or game script error in pause, focus loss, restart, wreck, replay, photo and quit checks. Two harmless logged errors (m4, m5). |
| 3. Saves | **Fail** | Versions 1 to 16 load. Damaged files fall back to the backup. One kit is lost on reload, and unreadable or unverified saves can lose progress. |
| 4. Progression and economy | **Fail** | No dead ends found: every story event always offers a car. Parts packages repeat, and the Kings shortcut skips the chapter. |
| 5. Game modes | **Fail** | 65 of 66 drives reached a result within the time allowed, but event 5-9 can hang. Coverage is listed below. |
| 6. Content data | **Pass** | 74 cars, 223 kits, all liveries, cockpits, thumbnails and 382 sound references exist. No missing `res://` paths. One kit id breaks saving (B2). |
| 7. Settings and controls | **Fail** | Every setting saves and survives a restart. Vibration cannot work on Android. Touch feel: Not tested. |
| 8. Performance risks | **Fail** | Low and Medium go over the project's own drawing limits. Real FPS: Not tested. |
| 9. Unfinished content | **Pass** | Developer tools are hidden in release builds. Online is clearly marked "Coming soon" and its buttons are locked. |

## Issues

### Blockers

**B1. No release signing key** (`.godot/export_credentials.cfg`, `apk/DRIFTLINE-0.9.5.apk`)
- Evidence: all release keystore fields are empty. The APK certificate reads `CN=Android Debug`.
- Effect: Android refuses an update signed with a different key. Testers would have to uninstall, which deletes their save (`user_data_backup/allow=false`).
- Fix: create one release keystore, back it up outside the repo, and sign every beta build with it.

**B2. The "Wolfpack GT" kit is lost after a restart** (`data/kits.json:226`, `scripts/logic/profile.gd:150` and `:290`)
- Evidence: bought `42_gtr_widebody` in a temporary save (45,000 DD or 225 Gold), reloaded, and it was no longer owned or worn. `_is_kit_id()` only accepts ids with exactly one underscore. The other 222 kits survived the same test.
- Fix: accept any id that exists in `Config.kits_by_id`, or rename the kit id. Add a test that saves and reloads every kit.

### Major

**M1. Version code was not raised** (`export_presets.cfg:45` and `:272`)
- Evidence: still `0.9.5`, code 3, the same as the APK built on 29 December. Many commits came after it.
- Fix: raise the code for every build you share, and update the name in `project.godot` and both presets.

**M2. Vibration cannot work** (`export_presets.cfg:215` and `:442`)
- Evidence: `permissions/vibrate=false`, and the 0.9.5 APK requests no permissions. `scripts/logic/haptics.gd` calls `Input.vibrate_handheld`, which needs it.
- Fix: turn the permission on in both presets.

**M3. Every parts package gives the same three parts** (`scripts/game_state.gd:251` and `:273`)
- Evidence: four packages opened in a row each gave Pro Turbo, Sport Transmission, Budget Turbo. The random seed uses only the spin count, which packages do not change.
- Effect: a player can also see one good package and save the rest to repeat it.
- Fix: count opened packages in the save and add that to the seed.

**M4. The Kings shortcut skips the chapter rule** (`scripts/ui/room_events.gd:37`, `data/quests.json:40`)
- Evidence: a new level 1 player can start `q_king_F` with a loaner while story event 1-K says "Complete 10 more races". A win gave a pink slip for a Tier D car (Touge, 14,000 DD).
- Fix: lock each King quest until his story event is open.

**M5. Unreadable saves are overwritten with a new game** (`scripts/logic/save_system.gd:25`, `:30` and `:68`, `scripts/game_state.gd:21`)
- Evidence: with a version 17 save the game started at level 1 and saved over it at once. After one more save the backup was gone too. Also, after a recovery the next save copies the damaged main file over the good backup.
- Fix: rename an unreadable file to keep it, and only copy the main file to the backup when it reads correctly.

**M6. Save writes are not checked** (`scripts/logic/save_system.gd:20` to `:26`)
- Evidence: on a full test disk, `save()` returned success but wrote a file cut to 4,096 of 10,589 bytes. The backup still loaded in that test.
- Fix: check the result of `store_string`, read the temporary file back before replacing the save, and tell the player when saving fails.

**M7. A race pursuit can go on without end** (`scripts/race/race_director.gd:1918`)
- Evidence: in 5-9 "Ridge Dragnet" a suspect with 5 health stood still at 1,460 m, next to wrecked suspects, from about 110 s until the check stopped at 330 s, in two runs. Another run went past 610 s of race time. This type of pursuit has no time limit. A player could drive back and ram him, but nothing says so.
- Fix: count a suspect as taken down or respawn him after a few seconds without moving, and add a time limit.

**M8. Low and Medium exceed their own drawing limits** (`data/settings.json:128` and `:154`)
- Evidence, 6 s into a race with a software renderer:

| Route and quality | Draw calls (limit) | Triangles (limit) |
| --- | --- | --- |
| City Downtown, Low | 202 (100) | 181,823 (120,000) |
| City Downtown, Medium | 255 (150) | 359,181 (250,000) |
| Ironhook Container Loop, Low | 163 (100) | 83,633 (120,000) |
| Bayline Loop, Low | 139 (100) | 83,280 (120,000) |

- The limits are only shown in the developer overlay; nothing enforces them.
- Fix: measure City Downtown on both phones first. If it is slow, cut City props and buildings on Low.

**M9. Saving photos to the phone will likely fail** (`scripts/logic/photo_store.gd:108`, commit `20cd75a`)
- Evidence: the code builds a Java object with `call("new")`. Godot's `JavaClassWrapper` documentation says a constructor is called by the class name, here `ContentValues`. Not run on a phone.
- Fix: use `values_cls.ContentValues()`, then test on a phone.

**M10. The album loads every photo at full size at once** (`scripts/ui/album_screen.gd:89` to `:92`, commit `20cd75a`)
- Evidence: `_fill()` decodes each PNG on the main thread and keeps it as a texture. A 2340 x 1080 picture takes about 10 MB, so 50 photos need about 500 MB. I found no limit on the number of photos.
- Fix: save small thumbnails and load the full picture only when opened.

### Minor

- **m1. Rivals no longer fade near the camera** (`scripts/car_controller.gd:950`). The fade only changes `BaseMaterial3D`, but the car body now uses a shader material. `test_chase_camera` fails on it. Fix: add the fade to `car_paint.gdshader`.
- **m2. Picador is a worse buy than Vanguard** (`data/cars.json`). Tier A, 394,000 DD against 392,000 DD, and no stat is better. `test_car_rating` fails on it.
- **m3. Back on "Repair first?" starts the race** (`scripts/main.gd:631`, `scripts/ui/game_dialog.gd:114`). Back counts as "No", so there is no way to cancel.
- **m4. An engine error is logged on most restarts and exits** (`scripts/maps/horizon_builder.gd:32`). The old race moves the horizon for one more frame after it left the scene. No visible effect found.
- **m5. An error is logged when Events closes quickly** (`scripts/ui/event_select.gd:477`). A function resumes after its screen is gone.
- **m6. Wrecking on purpose still pays last place** (`scripts/race/race_director.gd:1302`). 112 DD in Tier F in the check, and the car is patched to 40 health for free.
- **m7. The day changes at 8:00 AM in the Philippines** (`scripts/game_state.gd:39`). Daily rewards and challenges use UTC days.
- **m8. A save with wrong value types stops loading with script errors** (`scripts/logic/profile.gd:119` onward). 98 of the altered test saves did this. Normal damage is caught earlier, so this mainly affects edited files.
- **m9. The test suite is not green.** 943 of 953 pass. Two failures came from documents I left out of my copy. The other eight are m1, m2, a badge position on Precinct (badges are hidden), and five tests that look out of date: `test_police_lag`, `test_save_seal`, `test_splash`, `test_style`, `test_ui_theme`.

## Fix order

1. B1 release key
2. B2 lost kit
3. M5 and M6 save safety
4. M7 endless pursuit
5. M3 repeated packages
6. M4 Kings shortcut
7. M9 and M10 photos
8. M8 City performance, after a phone measurement
9. M2 vibration and M1 version code, just before the build

## Phone checklist

- [ ] Install the new signed build, then update it with a second build. The save must stay.
- [ ] FPS on both phones, Low and Medium: City Downtown, Ironhook Port at night, Midnight Bayline, Maple Switchbacks. Read start and mid-race.
- [ ] Play 15 minutes: heat, stutter, and any crash on the Tecno Spark 20.
- [ ] Tap, wheel and tilt steering, left-handed mode, and the HUD editor.
- [ ] Vibration on crashes, and off when turned off.
- [ ] A phone call and the Home button during a race, a countdown, a loading screen and a cutscene.
- [ ] Story event 5-9, start to finish.
- [ ] Buy the Wolfpack GT kit, close the game fully, and open it again.
- [ ] Take photos, find them in the phone's gallery, then open the album with 30 or more photos.
- [ ] Rain, fog and night: can you read the road and HUD?
- [ ] Nothing under the camera hole, in both landscape directions.
- [ ] Sound: engine, police radio, race commentary in replays.

## Not tested

- **Real frame rate, heat, memory, touch, tilt, vibration, sound quality and visuals:** need a phone.
- **An APK of the current code:** Android export templates were not used. I exported the game data only.
- **Routes with no full drive (35 of 55):** four of six in Ironhook Port, and all of Maple Switchbacks, Midnight Bayline, Mountain Pass, Patchwork Ridge, Pinewood Ring, Prairie Junction and Suburban as quick races. Some were driven in story events.
- **Story events:** 26 driven (zones, pursuits, deliveries, gymkhana, taxi, all six Kings). The normal races, duels, time events and rematches were not.
- **Highway run, tutorial and lessons:** started, paused, restarted and left without errors, but not played to the end.
- **Winning each event:** the test driver mostly lost, so star goals and difficulty are not confirmed.

## How it was checked

- The test suite ran once, in headless mode, on a copy of the project with temporary saves.
- Small scripts then checked saves, purchases, settings, pause and restart, and drove events with the built-in test driver. They ran outside your project.

## Comparison with `report.md` (Antigravity)

Read only after the report above was finished.

**Both agree**
- Same verdict, Ready after fixes, and the same two blockers: the release key and the lost Wolfpack GT kit.
- Vibration permission off, Low over its drawing limits in City, broken rival fade, Picador against Vanguard, and hidden developer tools with Online clearly marked.

**Where we disagree**
- **Rival fade and Picador:** Antigravity says Major, I say Minor. Neither stops play or loses progress.
- **Game modes:** Antigravity passes them from unit tests. I fail them, because full drives showed event 5-9 can hang.
- **City on Low:** Antigravity measured 158 draw calls and I measured 202, with different renderers and moments. Both are over the limit of 100.
- **Version:** Antigravity lists version code 3 as clean. I count it as an issue, because an APK with that code already exists.

**Only in my report**
- Repeated parts packages, the Kings shortcut, overwritten and unchecked saves, the endless pursuit, and the two photo issues (added after Antigravity's check).

**Only in Antigravity's report**
- Confirmed by reading the code: replays do not pause when the app loses focus (`pause_for_focus_loss` skips finished races), and the XP booster does not stack (`maxi` in `roulette.gd`). The replay one is worth fixing before beta.
- Not checked by me: missing music and voice licences, the 49-step tour with no Skip, the sound loop bug, and the category balance checks. Settle the music licences before sharing the game with anyone.
