# DriftLine 0.9.6 manual phone test

Build: 0.9.6, version code 5. No APK has been built yet. Nothing below has been tested.

Device: ____________  Android version: ______  Tester: ____________  Date: ______

## Blockers to clear before release

| Done | Blocker |
|---|---|
| [ ] | The release preset "Android" (`com.alekchi.driftline`) has no release keystore configured. Only "Android Unlocked" has one. It is not the Android debug keystore. The owner must set it for "Android". |
| [ ] | `Overseer - Supermoves.mp3` is in the project root. The export filter (`all_resources`) does not exclude it, so it would ship. No code refers to it and it has no licence entry. Remove or exclude it. |
| [ ] | The online server is not deployed and `server_url` in `data/net.json` is empty. |

Install note: the 0.9.5 APKs in `apk/` are signed with the Android debug key. A 0.9.6 signed with a release key cannot update them. Uninstall first, which deletes the save.

## Tests

Tick the box when the test has been run, then write Pass or Fail.

### 1. First launch

| Run | Check | Pass / Fail | Notes |
|---|---|---|---|
| [ ] | Fresh install reaches the main menu with no errors | | |
| [ ] | Settings, More shows version 0.9.6 | | |

### 2. Garage and shop

| Run | Check | Pass / Fail | Notes |
|---|---|---|---|
| [ ] | Garage scrolls through all 124 roster cars | | |
| [ ] | Shop scrolls through all 124 roster cars | | |
| [ ] | Special vehicles show correctly | | |
| [ ] | No missing thumbnails or names | | |

### 3. Kits, liveries, pop-up lamps

| Run | Check | Pass / Fail | Notes |
|---|---|---|---|
| [ ] | Body kits fit on a few cars, old and new (ids 201-250), no clipping into tyres | | |
| [ ] | Liveries and decals sit on the body and rear window | | |
| [ ] | Pop-up lamps open and close (for example 17, 209, 215, 216, 231, 237, 238, 239) | | |

### 4. Events

| Run | Check | Pass / Fail | Notes |
|---|---|---|---|
| [ ] | One full Circuit event, start to results | | |
| [ ] | One full Sprint event | | |
| [ ] | One full Police Pursuit event | | |
| [ ] | Engine sound matches the car and changes with revs | | |
| [ ] | Vibration works and follows the Settings toggle | | |

### 5. Photo album

| Run | Check | Pass / Fail | Notes |
|---|---|---|---|
| [ ] | Album with 30 or more photos opens and scrolls | | |
| [ ] | Save to device: photo appears in Pictures/DriftLine | | |
| [ ] | Save to device on Android 9 or older, if a device is available (see permissions in the change list) | | |

### 6. Visibility

| Run | Check | Pass / Fail | Notes |
|---|---|---|---|
| [ ] | Rain: road and traffic readable | | |
| [ ] | Fog: road and traffic readable | | |
| [ ] | Night: road, lamps and HUD readable | | |

### 7. Replay and commentary

| Run | Check | Pass / Fail | Notes |
|---|---|---|---|
| [ ] | Replay plays with working cameras | | |
| [ ] | Commentary plays and names the correct car, including a new car | | |

### 8. Online page

| Run | Check | Pass / Fail | Notes |
|---|---|---|---|
| [ ] | Online page loads | Blocked | Server not deployed |
| [ ] | Nearby (same Wi-Fi) room is found by a second phone | | |

### 9. Performance on the lowest device

| Run | Check | Pass / Fail | Notes |
|---|---|---|---|
| [ ] | Frame rate acceptable in a race with traffic at night in rain (record FPS) | | |
| [ ] | Garage and shop scrolling without long stalls | | |
| [ ] | No crash or heavy heating after 20 minutes | | |
| [ ] | Load times acceptable (record seconds) | | |
