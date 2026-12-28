> Built into the game on 2026-12-25 (specs/GDM/GDM-28.md). This folder is only the first draft: the game does not use it and leaves it out of the Android build. The videos show the draft, before the scenes were matched to the story mode. `before_integration.tar.gz` holds the game files as they were before.

# Proposed cutscenes (NIS)

A proposal only. Nothing in the game loads this folder. Watch the videos first, then decide what goes in.

## Watch
- `videos/`: all 19 scenes as MP4, 720 x 1280, 30 fps, with sound. Numbered in story order.
- In Godot: open `nis_viewer.tscn` and press F6 for a list of every scene. Tap the picture to skip. The viewer uses its own save file.

## Scenes
| Video | Scene | Length | Where it would play |
|---|---|---|---|
| 01 | Prologue: Ten Years Asleep | 37 s | First launch, before the tutorial |
| 02, 05, 07, 09, 11, 13 | Chapter 1 to 6 openings | 15 s each | Before the first event of each chapter |
| 03 | Jace Viento | 16 s | Before event 1-3 |
| 04, 06, 08, 10, 12, 14 | King face-offs: Dex, Mara, Silas, Ada, Ines, Orin | 16 s each | Before each King duel |
| 15 | Ending: The Gates Stay Open | 21 s | After beating Orin |
| 16 | Circuit race | 10 s | Before a Circuit |
| 17 | Sprint race | 9 s | Before a Sprint |
| 18 | Police pursuit | 10 s | Before a Police Pursuit |
| 19 | Night race | 9 s | Before a Tier S night event |

Story, names, Kings and cars follow GDM-16 and GDM-22 in `docs/DRIFTLINE_Modes_and_Progression_Plan.pdf`. Captions keep its 90 character limit.

## Files
- `cutscenes.json`: every scene. Edit captions, timing, cameras and cars here.
- `nis_player.gd`: plays a scene with the game's Track, cars, sky and engine sounds. No physics, no saving.
- `nis_garage.gd`: Nita's garage and the car cover. `nis_overlay.gd`, `nis_post.gdshader`: captions, cards, plates, freeze frame.
- `sfx/`: 11 new sounds, generated for this proposal.

## Editing a scene
- Times are seconds inside a shot. `d` is its length, `in` is the cut into it: `cut`, `whip`, `flash`, `fade`.
- `cars`: `s` is the place on the route (`start-8`, `corner1-24`, `frac0.4`), `lat` metres right of the middle, `v` m/s, `a` m/s2, `drift` [from, to] degrees.
- `cam.t`: `car` (moves with a car), `orbit`, `road` (stands beside it), `map` (circles a place), `chase` (ends on the race camera).
- Cuts are timed to the music. After changing lengths, adjust `music.from` so the beat still lands.

## For the integration
- `play(id, {"track": track, "env": world_environment, "sun": sun})` films the track a race has already built, so nothing loads twice. This path is written but not tested yet.
- Each chapter opening and duel uses only the map its event uses. The prologue needs Closed Circuit, but the tutorial runs on `circuit_loop`, so it adds one map load on first launch.
- The race scenes show fixed example cars and text. The integration must fill in the real grid, player car, paint, route, laps and PR.
- The four race scenes end on the real grid slots and the race camera, so the countdown can start without a cut.
- The duels end with both cars side by side. Today the player starts on slot 4 and the King on slot 0, so either the duel grid moves or the last shot does.
- Reduced motion should drop shake, whip cuts and flashes. A setting to turn cutscenes off, and showing each story scene only once, are not built.
- Not tested on a phone. The videos use High quality. The extra spot lights and the freeze frame are the costs to check.
