# Android testing (debug build, USB)

No APK has been built yet. These are the steps to do it from the Godot 4.8 editor. Check the Godot docs "Exporting for Android" for the exact SDK/JDK versions your editor release asks for.

## One-time setup
1. **Export templates**: Editor > Manage Export Templates > download for 4.8.
2. **JDK 17** installed. **Android SDK** via Android Studio (SDK Platform-Tools, Build-Tools, Command-line Tools, platform for the target API).
3. Editor > Editor Settings > Export > Android: set *Android SDK Path* and *Java SDK Path*.
4. **Debug keystore** (Godot can use the standard one). Create it once:
   ```
   keytool -keyalg RSA -genkeypair -alias androiddebugkey -keypass android -keystore debug.keystore -storepass android -dname "CN=Android Debug,O=Android,C=US" -validity 9999 -deststoretype pkcs12
   ```
   Then in Editor Settings > Export > Android set *Debug Keystore* = that file, *Debug Keystore User* = `androiddebugkey`, *Debug Keystore Pass* = `android`. Keep the keystore out of git (`*.keystore` is ignored).

## Export preset
Project > Export > Add > **Android**.
- Gradle Build: off (uses the prebuilt template). Turn on only for custom plugins.
- Architectures: **arm64-v8a** only.
- Package > Unique Name: e.g. `com.yourname.driftline`. Name: DRIFTLINE.
- Screen > Orientation: portrait (the project already sets it).
- Resources > **Filters to export non-resource files/folders**: `data/*.json, data/tracks/*.json`. **Required**: without it the game cannot load its JSON tuning on the phone.
- Renderer is Mobile (Vulkan). If the phone has no Vulkan, temporarily switch Project Settings > Rendering > Renderer > Rendering Method to `gl_compatibility`.
- The preset file `export_presets.cfg` can be committed once it holds no secrets (debug keystore only).

## One-click deploy to the phone
1. Phone: Settings > About > tap Build number 7x > Developer options > **USB debugging** on.
2. Connect by USB, accept the RSA prompt on the phone. Check with `adb devices` (shows `device`).
3. In the Godot editor top right, the Android-robot **Remote Debug** menu lists the device. Pick it, then press the one-click deploy button (or Project > Export > Android > *Export project / One-Click Deploy*). Godot builds, installs and launches the game.
4. Wireless alternative: Developer options > Wireless debugging, `adb pair` then `adb connect`.

## Tweaking on the phone
JSON in `data/` is packed into the build, so changes need a re-deploy. For fast tuning, edit `data/physics.json` in the editor, then run the desktop build and press RESET (RESET reloads all JSON).

## On-phone tuning panel
- TUNE (top right) opens sliders: drift grip, normal grip, slip entry angle, steer sensitivity, brake look-ahead, boost fill cost. Changes apply to all cars immediately and survive RETRY (kept in memory).
- SAVE writes `user://tuning.json` and prints its content on screen. It is layered over `data/*.json` at every start. CLEAR deletes it.
- To copy it off a debug build: `adb shell run-as <your.package.name> cat files/tuning.json` (the exact folder is shown on screen after SAVE; on Android `user://` is app-private). Then paste the values into `data/physics.json` / `data/surfaces.json`.
- Export filter must include all data JSON: `data/*.json, data/tracks/*.json` (modes.json and ai.json are new in Phase 2).

## Editor shortcuts
- Run a mode directly: `godot --path . -- mode=circuit` (or `sprint`, `pursuit`). Add `bot=1` to let the AI drive your car (headless end-to-end checks), `tune=1` to open the tuning panel at start.
- Keyboard: A/D or arrows steer, Space fires boost, L toggles the headlights (Circuit and Sprint, once the lamps are lit).

## Save file (Phase 4)
- Progress is saved to `user://save.json` after every reward and purchase (backup: `save.json.bak`). On Android it is app-private; read it with `adb shell run-as <your.package.name> cat files/save.json` on a debug build. Uninstalling the app resets progress.
- The export filter `data/*.json, data/tracks/*.json` already covers economy.json, stat_mapping.json, car_models.json and ai.json.
- Headless checks: `--script res://tests/validate/validate_roster.gd` (roster), `res://tests/sim/economy_sim.gd` (economy), `res://tests/soak/ai_soak.gd -- car=<id>` (AI).

## Phase 5-8 notes
- New data files to keep in the export filter (already covered by `data/*.json`): parts, roulette, kits, style, access, quests, special_vehicles.
- Headless checks added: `tests/sim/roulette_sim.gd` (100k spins), `tests/validate/validate_roster.gd`.
- Quest board: `godot --path . -- quests=1`; run one quest: `-- quest=q_delivery_1`; shop: `-- shop=1`.
- The Phase 7 map importer is not built (map pack missing); `data/maps/driftline_map_pack/` should hold the pack when you add it.

## Phase 9 notes
- Placeholder audio is generated: `python tools/gen_audio.py` (numpy + wave only) writes `assets/audio/*.wav`. To use real audio, drop `<name>.ogg` into `assets/audio/` with the same file name (e.g. `engine_loop.ogg`); ogg wins over wav, no code change.
- Settings are in the SETTINGS screen and saved with the game. The developer overlay (FPS, tuning panel) is off by default: Settings > Developer overlay, or Pause > DEV TOOLS.
- Telemetry is local only and off until the player ticks the consent box; the file is `user://telemetry.log` (rotating). The Phase 10 backend plugs in at `TelemetryLog.remote_sink`.
- Dev launch args: `-- tutorial=1`, `-- events=1`, `-- settings=1`, `-- dev=1`, `-- story=1`, `-- trials=1`, `-- campaign=1-3` and `-- trial=city:bridge_run` (both also with `bot=1`), `-- quality=low|medium|high` (with `bot=1`).
- Android back button: menu = quit, race = pause menu, other screens = back to the menu.
- The export filter must also include the audio: add `assets/audio/*` to the non-resource filter only if you ship ogg files Godot does not import (wav/ogg imported normally need nothing).

## Night and bridges phone check (MAP-07, ENV-10, ENV-11, GDM-15)

1. Bridges: in City (Bridge Run, then Pursuit) cross all three from the race camera. The deck, river and railings read clearly, lamps do not clip the hump, and nothing flickers at the deck ends.
2. Frame rate at night: with the developer overlay on, race City and Coastal after dusk (an S-tier event starts at 21:30) on Low and then Medium. Note fps and watch for dips on long lamp runs. Time the Police Pursuit load.
3. Lamp brightness: check at dusk and at midnight, indoors and outdoors. Pools should light the road without washing out cars, and the road should stay easy to tell from the ground. Tune `data/street_lamps.json` (pool_strength) and `data/time.json` (ground_lift).
4. Headlight button while steering: hold an arrow with one thumb and tap the button with another finger, with normal and swapped controls. The lights toggle, the car keeps its line and no boost fires. Check the button is easy to reach and not hit by accident.

## Automated checks (local and CI)

CI (`.github/workflows/tests.yml`) runs these two commands on every push and pull request, in one job. Run the same commands locally from the project folder (use your Godot console executable instead of `godot`):

1. Unit tests: `godot --headless --path . -s addons/gut/gut_cmdln.gd -gdir=res://tests -gexit`
2. AI soak on every map route, 10 laps or sprints each: `godot --headless --path . --script res://tests/soak/ai_soak.gd -- laps=10`

Run `godot --headless --path . --import` once first on a fresh checkout. The soak exits with code 1 on any stuck event, did-not-finish or NaN, and prints respawn and wall-hit counts per route. Add `cars=all` to the soak command for the per-car lap-time check against the tier targets.

## Icon and splash phone check (UI-18)

Uninstall the old build first: launchers cache icons.

1. Launcher icon: the D and the car sit inside the launcher's shape, nothing important is cut off. Check the app list and Settings > Apps too.
2. Themed icon (Android 13+, Wallpaper & style > Themed icons): the one-colour D and car are readable.
3. System splash to first game frame: film it in slow motion. The icon must not jump in size or position, and no black frame or second logo may show. Android 11 and older show a different system splash, so check one if you have it.
4. Cold start time: `adb shell am force-stop com.alekchi.driftline`, then `adb shell am start -W com.alekchi.driftline/com.godot.game.GodotApp` and note `TotalTime`. Time how long the still orange frame holds, and read `Splash: hub built in N ms` from `adb logcat -s godot`.
5. Tap and Back during the splash both skip to the hub. Returning from the background shows no splash.
6. The screen background colour is now orange: during a race, check that no orange strip shows beside a camera cutout or the system bars.
