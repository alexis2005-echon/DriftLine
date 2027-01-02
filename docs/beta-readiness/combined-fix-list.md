# DriftLine combined beta fix list

Built on 2026-12-31 from `report.md` (Antigravity, **AG**) and `claude-report.md` (Claude Code, **CC**). The two reports were not edited. Branch `brake-physics`.

Status values: To do, Fixed, Not a real issue, Needs my decision. A "Fixed" item names how it was checked. "Phone" means it can only be fully confirmed on a phone.

## How disagreements were settled

| Point | AG | CC | Result |
| --- | --- | --- | --- |
| Rival fade (#6) | Major | Minor | Major. Test `test_chase_camera` fails today; a shipped camera feature is dead. |
| Picador vs Vanguard (#16) | Major | Minor | Minor. Data only, no progress loss; the same test fails in both reports. |
| Game modes | Pass (unit tests) | Fail (5-9 can hang) | CC is right if #12 reproduces; see #12. |
| City on Low | 158 draw calls | 202 draw calls | Both over the Low budget of 100. Different renderer and moment. See #5. |
| Version code 3 | Clean | Issue | Issue: an APK with code 3 already exists (#4). |

## Issues

| # | Sev | Source | Issue | Location | Planned fix | Status |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | Blocker | both | No release signing key; the 0.9.5 APK is signed `CN=Android Debug`. `--export-release` fails with no keystore. | `export_presets.cfg`, `.godot/export_credentials.cfg` | Needs a keystore the owner creates and keeps. Creating one is the owner's call (a lost key means no updates). Builds use the debug key until then. | Needs my decision |
| 2 | Blocker | both | Kit `42_gtr_widebody` ("Wolfpack GT") is dropped on every save reload, with the equip. `Unlocks.owned_keys` also reads the wrong slice. | `scripts/logic/profile.gd` `_is_kit_id`, `scripts/logic/unlocks.gd:156` | Accept ids with 2 or more parts; take the level from the last part. Test every kit round-trips. **Done.** `test_kits` round-trips all 223 kits, `Unlocks.owned_keys` reads `widebody`. | Fixed |
| 3 | Major | both | `permissions/vibrate=false`, so `Input.vibrate_handheld` does nothing on Android. | `export_presets.cfg` (both presets) | Set to true in both presets. **Done.** The new release APK lists `android.permission.VIBRATE` (checked with `aapt2 dump badging`). Whether the phone buzzes: phone. | Fixed |
| 4 | Major | CC | Version code still 3, same as the APK built on 29 Dec. | `export_presets.cfg`, `project.godot` | Raised `version/code` to 4 in both presets. **Done.** The new APK reports versionCode 4. Name left at 0.9.5. | Fixed |
| 5 | Major | both | Low and Medium go over their draw-call and triangle budgets (City Downtown Low 158-202 vs 100; Medium 255 vs 150; Ironhook Low 163; Bayline Low 139). MSAA 2x is on for Low and Medium. Many tiny prop MultiMeshes. | `data/settings.json`, `scripts/maps/map_builder.gd`, `scripts/prefs.gd` | Measured again: City Downtown on Low is 158 draw calls and 121,844 triangles (limits 100 and 120,000), same as AG. The prop MultiMeshes are split per chunk on purpose (culling, visibility ranges, smackables). Merging them, cutting props or turning MSAA off all change what the player sees or how the map is culled, so the choice is yours. See the decisions list. | Needs my decision |
| 6 | Major | both | Rival cars no longer fade near the chase camera; the fade only touches `BaseMaterial3D` and car bodies now use shaders. `CarFar` is added after the fade call. | `scripts/car_controller.gd:802,950`, `assets/shaders/car_paint.gdshader`, `car_trim.gdshader` | Add a `cam_fade` instance uniform to the car shaders and set it from `set_camera_fade()`; the rival far mesh now gets the fade too. **Done.** `test_chase_camera` passes (rival body dithers, player does not, replay cameras turn it off). Looks on a phone: not tested. | Fixed |
| 7 | Major | AG (CC agrees on replay) | App pause/focus loss: replay and commentary keep running; unsaved Tips and settings are not flushed on `NOTIFICATION_APPLICATION_PAUSED`; menu music not paused. | `scripts/race/race_director.gd` `pause_for_focus_loss`, `scripts/main.gd:183`, `scripts/audio_manager.gd` | Replay now pauses with the app (and so does its commentary); dirty Tips and a settings slider are saved on `NOTIFICATION_APPLICATION_PAUSED`. **Done.** `test_replay_play` checks the replay pause. The save-on-pause lines are not unit tested. Menu music: Godot pauses audio itself on Android pause; not changed, phone to confirm. | Fixed |
| 8 | Major | CC | Every parts package gives the same three parts: the seed uses only the spin count. | `scripts/game_state.gd:251,273` | Count opened packages in the save (`packages_opened`) and add it to the seed. **Done.** `test_parts` opens six in a row: they differ, the count is saved, old saves start at 0. | Fixed |
| 9 | Major | CC | Kings shortcut (`q_king_*`) starts a King before his story event is open; a level 1 player can win a Tier D pink slip. | `scripts/ui/room_events.gd:37`, `data/quests.json:40` | The quests data gives each King `min_level` and no story rule, and the code has a licence path that opens the next King. So the shortcut looks designed. Locking Kings behind story events removes access players have today. Option: add `requires` the story event, or only block the pink slip before the chapter. | Needs my decision |
| 10 | Major | CC | An unreadable (e.g. newer-version) save is overwritten by a new game at once; after recovery the next save copies the damaged main file over the good backup. | `scripts/logic/save_system.gd:25,30,68`, `scripts/game_state.gd:21` | Rename an unreadable file to `.unreadable`; copy to the backup only when the main file reads. **Done.** `test_save_roster`: a newer-version file is kept as `.unreadable` and the good backup stays. Existing good saves are written the same way as before. | Fixed |
| 11 | Major | CC | Save writes are not checked: a full disk gave a truncated file and success. | `scripts/logic/save_system.gd:20-26` | Check `store_string`, read the temp file back before replacing, report failure with a toast. **Done.** The read-back is in `SaveSystem.save`; `GameState.save_failed` shows a message in Main. A full disk was not simulated; round trips and backups pass in `test_save_roster`, `test_save_seal`. | Fixed |
| 12 | Major | CC | Pursuit in 5-9 "Ridge Dragnet" can run on without end: a stuck suspect with 5 health, no time limit. | `scripts/race/race_director.gd:1918` | A suspect that stands still for 8 s is out of the chase (not counted as taken down); a chase ends at 600 s at the latest. **Done.** Logic tested in `test_chase_scenes`. A bot run of 5-9 (`campaign=5-9 bot=1`) ends with a result at 111 s ("1 of 4 taken down"); the original hang came from a test driver and was not reproduced, so a human run of 5-9 is on the phone list. | Fixed |
| 13 | Major | CC | Saving photos to the phone likely fails: `call("new")` on the Java class. | `scripts/logic/photo_store.gd:108` | Use the class-name constructor, with the old call as fallback. **Done in code.** Only a phone can confirm it; kept at "To do" until then. | To do |
| 14 | Major | CC | Album decodes every photo at full size at once (about 10 MB each, no cap). | `scripts/ui/album_screen.gd:89-92` | The grid shows 640 px copies, three a frame; the full picture is read only when opened. **Done.** `test_photo_album` passes. Memory with 30+ photos: phone. | Fixed |
| 15 | Major | AG | No documented origin or licence for the 11 music tracks; Kokoro-82M commentary voice missing from `assets/LICENSES.md` and `data/credits.json`. | `assets/LICENSES.md`, `data/credits.json` | Kokoro-82M entries are **done** (`assets/LICENSES.md`, `data/credits.json`). The 11 music tracks still have no known origin or licence. Only the owner knows where they came from. | Needs my decision |
| 16 | Minor | both | Picador (394,000 DD, PR 560) is a worse buy than the cheaper Vanguard. `test_car_rating` fails. | `data/cars.json` | `Vanguard` is a police car with better acceleration and top speed, and costs 2,000 DD less than `Picador`. Either lower the Picador price or raise one Picador stat; both change a car players can buy. | Needs my decision |
| 17 | Minor | AG (CC: test) | `scripts/logic/` scripts reach the `Config` autoload; `test_save_seal` fails; the economy and roulette sims log a compile error. | `scripts/logic/unlocks.gd` and 6 more | `test_save_seal` is right: 7 logic scripts name `Config`, so the economy and roulette sims cannot run without the game. No player sees this. Options: let the sims start the game config first (small), or refactor the 7 scripts (large). | Needs my decision |
| 18 | Minor | both | Car 4 Minimal kit trunk badge sits on the plate (`test_badges`). Badges are hidden. | `data/badge_fixes.json` | Added a trunk offset for car 4 in `data/badge_fixes.json`. **Done.** `test_badges` passes for stock and all three kits. | Fixed |
| 19 | Minor | AG (CC confirms) | Roulette XP booster does not stack when rolled again (`maxi`). | `scripts/logic/roulette.gd:130` | Economy rule, may be intended. Decide before changing. | Needs my decision |
| 20 | Minor | both | Speedbreaker button hard-codes colours; `test_ui_theme` fails. | `scripts/ui/touch_controls.gd:162,272-277` | Moved to `UiTheme` constants (SB_*). **Done.** `test_ui_theme` passes. | Fixed |
| 21 | Minor | AG | `AudioManager._enable_loop()` drops its duplicated stream. Latent: all race loops are `.ogg`. | `scripts/audio_manager.gd:147` | `_enable_loop` returns the stream. **Done.** Latent for WAV only; no new test, `test_audio_preload` runs in the full suite. | Fixed |
| 22 | Minor | AG + CC | `SaveSystem.clean()` and `Profile.from_dict()` assume value types (`installed[id]` a Dictionary, numbers as numbers). A wrong type gives script errors and the save fails to load. | `scripts/logic/save_system.gd:76`, `scripts/logic/profile.gd:119-` | Wrong types fall back to defaults in `Profile.from_dict`; `SaveSystem.clean` drops a car whose parts are not a dictionary. **Done.** `test_save_roster` loads a save full of wrong types. Normal saves read as before. | Fixed |
| 23 | Minor | AG | Category identity checks fail in `validate_roster` (8 of 725): Powerhouse top speed below Touring, Electric 0-100 slower. | `data/cars.json` | Balance choice between changing 8 car stats or relaxing the check. | Needs my decision |
| 24 | Minor | AG | ShopTour: 49 steps, no Skip; step 33 omits the story gates. | `data/shop_tour.json:35`, `scripts/onboarding/shop_tour.gd` | Step 33 text now names the story gates. **Done.** `test_shop_tour` and `test_ui_audit` pass. The Skip button is listed under ideas. | Fixed |
| 25 | Minor | both | Stale tests: `test_splash` (icon count), `test_chase_camera` (depends on local save quality), `test_police_lag`, `test_style`. | `tests/` | `test_splash` counts each icon file once; `test_chase_camera` sets Medium quality itself; `test_police_lag` uses a car with a chrome name; `test_style` opens the kit gate. **Done.** All four pass. | Fixed |
| 26 | Minor | AG | Livery named "Lancer" on car 29 may read as a trademark. | `data/liveries.json:33` | Renaming content is the owner's call. | Needs my decision |
| 27 | Minor | AG | Quest drop and pickup markers are placeholder cylinders. | `scripts/race/race_director.gd:2137` | New art. Listed in ideas, not fixed. | Needs my decision |
| 28 | Minor | CC | Android Back on "Repair first?" counts as No and starts the race. | `scripts/main.gd:631`, `scripts/ui/game_dialog.gd:114` | Back cancels the "Repair first?" and "Swap tyres?" windows (`back_cancels`). **Done.** `test_game_dialog` checks Back runs neither answer. | Fixed |
| 29 | Minor | CC | Engine error on most restarts: the old race moves the horizon one frame after it left the tree. | `scripts/maps/horizon_builder.gd:32` | Guard on `is_inside_tree()`. **Done.** No horizon error in the full-suite log. The bad restart was not reproduced separately. | Fixed |
| 30 | Minor | CC | Error when Events closes quickly: a function resumes after its screen is gone. | `scripts/ui/event_select.gd:477` | Replaced the await with a one-shot connection (an await on a closed screen logs the engine error before any check can run). **Done.** The error showed in the first full run and is gone from `test_dirt_for_everyone` and `test_event_select`. | Fixed |
| 31 | Minor | CC | Wrecking on purpose still pays last place (112 DD in Tier F) and repairs to 40 health free. | `scripts/race/race_director.gd:1302` | Economy rule. Decide first. | Needs my decision |
| 32 | Minor | CC | Day changes at 8:00 AM in the Philippines (UTC days for daily reward and challenge). | `scripts/game_state.gd:39` | Changes saved day numbers, so it touches saves. Decide first. | Needs my decision |

## Not tested (both reports)

Needs a phone or a human:

- Real FPS, heat, memory, load times on Nubia Neo 5 5G and Tecno Spark 20 (AG, CC).
- Touch, tilt, wheel feel; HUD editor; left-handed mode; notch safe area (AG, CC).
- Vibration feel, speaker loudness, sound mix, commentary in replays (AG, CC).
- Real phone call or app kill during race, replay, Workshop (AG).
- Installing a second build over the first to confirm saves survive (AG, CC).
- Full first-launch playthrough on a phone (AG).
- Photos in the phone gallery, album with 30 or more photos (CC).
- Rain, fog and night readability (CC).
- Not driven by the tester: 35 of 55 routes as full drives; story events other than the 26 driven; highway run, tutorial and lessons to the end; winning each event, so star goals and difficulty are not confirmed (CC).
- `tests/soak/ai_soak.gd` (10-lap soak on all routes) was not run (AG).
- An APK of the current code was not built or run by CC (templates not used).

## Extra ideas (not on the list, not done)

- ShopTour Skip button for returning testers (from #24).
- Styled quest markers instead of cylinders (from #27).
- Make `Prefs` first-run auto-detect measure a 3D race, not the Hub (AG, in #5).

## Results of this session (2026-12-31)

- Full test suite, headless: 155 scripts, 964 tests, 962 pass, 2 fail. Both failures are on the decision list: #16 (Picador and Vanguard) and #17 (`test_save_seal`, logic scripts naming `Config`). Baseline before the fixes had 10 failing tests per CC (6 files per AG).
- `#30` was fixed after the full run and checked with the two test files that logged it; the full suite was not run a second time.
- New release APK: `C:/Users/User/Desktop/DRIFTLINE.apk`, 96,016,342 bytes, versionCode 4, signed with the Android **debug** key (see #1). It carries `VIBRATE`, and also `READ/WRITE_EXTERNAL_STORAGE`, which commit `20cd75a` turned on for photo saving (not on either report).
- Not changed: the two original reports.

