# DriftLine 0.9.6 build

Version 0.9.6, version code 5. Built with Godot 4.8 from branch `brake-physics` with uncommitted changes.

**Status: not marked ready.** The size check failed, and neither APK has been run on a phone.

## APKs

| | Release (beta testers) | Unlocked test (developer only) |
|---|---|---|
| File | `apk/DRIFTLINE-0.9.6.apk` | `apk/DRIFTLINE-0.9.6-unlocked-test.apk` |
| Preset | Android | Android Unlocked |
| Export | `--export-release` | `--export-debug` |
| Package | `com.alekchi.driftline` | `com.alekchi.driftline.unlocked` |
| Signer | Studio release certificate | Android debug key |
| Signer SHA-256 | `5ed29398e3909c36bbb5d0603fa7243f09e632259884dbb1ef58292291434705` | `54c55e824fb859318afd12caca49526374a6926c32b0bf525277b356701a2c76` |
| Size (bytes) | 111,932,422 | 113,513,957 |
| APK SHA-256 | `6dbed8fd9cd6a53c8e358443d874a0462d017a2fa5bee7eaf0c14b3026282362` | `70ec344ee8bfb4a70ff59ab810eaebffd2ff176d65d1e469c7a744373c892e77` |

The "Android" preset has no stored keystore. The release keystore stored for "Android Unlocked" was passed to it through the `GODOT_ANDROID_KEYSTORE_RELEASE_*` environment variables for this export only. A plain export of "Android" from the editor still has no keystore.

## Unlock switch

The existing export feature `unlock_all` (preset "Android Unlocked"), read by `scripts/logic/unlock_all.gd`. No second switch was added.

Changes made for this build:

- The switch now also requires a debug build (`OS.is_debug_build()`), so a release export ignores it.
- It now marks every story event complete with all stars and every story scene seen.

No save file is shipped. The unlocked build fills the profile and saves it through `SaveSystem.save` at every start, so the seal is made by the game on the device.

In the release APK:

- `assets/project.binary` does not contain `unlock_all`. The unlocked APK's does.
- The inert script `assets/scripts/logic/unlock_all.gdc` is still packaged, so its file name appears in the remap, class cache, UID cache, pack index and signature manifests. The engine library also matches the text.
- `assets/data/unlocks.json` and `unlocks.gdc` are the normal unlock rules, not the switch.
- No save file, keystore, credentials file or car design reference was found.

## Unlocked content

Checked by running the game's unlock, save and load code on the PC (load source `main`, not flagged as edited). Not checked from the APK on a phone.

| Content | Count |
|---|---|
| Roster cars (ids 1-74 and 201-250) | 124 of 124 |
| Special vehicles (ids 101-106) | 6 of 6 |
| Kits | 373 of 373 |
| Paid decals | 24 |
| Liveries | 26 |
| Licences | F, D, C, B, A, S |
| Spare parts | 720: 30 of each of 6 slots at budget, sport, pro and wizard. They are in the inventory, not installed. |
| Story events | 72 of 72 with all stars, including 6 King events |
| Story scenes seen | 105 |
| Level | 50 |
| DD | 99,000,000 |
| Gold | 999,000 |

Not filled in: records, quest clears, and trophies other than the Driver Rank ones.

## Other changes to the export

Both presets now exclude:

- `Overseer - Supermoves.mp3` (no licence entry, not used by the game).
- `backend/*` (server files; the first export had packaged `node_modules` JSON and server data).

## Checks

| Check | Result |
|---|---|
| Version 0.9.6, code 5 | Pass |
| Signatures verified with `apksigner` | Pass |
| `tests/test_engine_audio.gd` and `tests/test_audio_preload.gd` | Pass, 5 of 5 tests |
| Size about the same as 0.9.5 (about 96 MB) | **Fail**: 112 MB and 114 MB |

Compared with `DRIFTLINE-0.9.5b.apk`, the largest growth in the first release export was audio (about 6.5 MB), car models (4.5 MB), images (2.6 MB) and kits (1.4 MB). This matches the new cars and engine sounds.

## Warnings

- The 0.9.5 APKs are signed with the debug key. Testers must uninstall before installing the release APK, which deletes their save.
- The online server is not deployed, so online play does not work.
- `READ_EXTERNAL_STORAGE` is in both APKs although the presets list only the write permission. `ACCESS_NETWORK_STATE` has no code using it.
- `tests/test_unlock_all.gd` was not run.
- The GUT log shows one `SCRIPT ERROR` in `addons/gut/gut_loader.gd`, a known harmless one.
- Each export also made an `.idsig` file next to the APK. Testers do not need it.
