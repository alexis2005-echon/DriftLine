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
