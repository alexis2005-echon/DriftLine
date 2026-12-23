---
id: GDM-21
title: Race Replay
status: Built
depends_on: [GDM-07, GDM-09, UI-06]
---
## Story
As a player, I watch my last race again from several cameras.

Footage of the last race only: kept in memory, never saved to disk, no video export. It records poses and never
re-simulates. It is separate from the input-based ranked replays planned in GDM-18.

## Rules
1. Recorded: Circuit, Sprint, Tier King Duel and Pursuit. Not Test Drive, tutorial or scripted quests.
2. From GO to the finish, 20 samples per second of race time plus a last sample at the finish. Per car (player,
   rivals, suspects, pursuit traffic): position, heading, steer and flags for drifting, braking and boosting. Wall
   hits and bumps are stored with time and car.
3. A preallocated ring buffer keeps the latest 10 minutes.
4. Position and heading are interpolated. A car that moved more than 8 m between two samples respawned: it snaps.
5. Results shows "WATCH REPLAY" above RETRY and CONTINUE when there is a recording. It hides Results, the HUD and the
   steering ring and plays on the loaded track with the same cars. Close (or Android back) returns to the same
   Results screen. The replay never awards, saves, logs telemetry or finishes a race.
6. Brake lights, smoke, flame, sparks, and the player's skid marks and engine sound follow the recording. Skid marks
   are cleared on every seek or restart. Playback speed uses the replay's own clock.
7. Cameras, one button cycles: TV (default), Follow (the race camera) and Low chase (about 7 m behind, 2.5 m high).
8. TV: points about every 120 m of the main route, 6 m outside the road edge, 4 m above the ground, on the side with
   a clear line to the road (cliffs, water and buildings; not the low guardrail); the camera pans and zooms. Where neither side is clear, and in Pursuit away from the main
   route, Low chase is used. A camera is held at least 2.5 s.
9. Controls: play/pause, scrub bar with time, back 5 s, speed 0.25x / 0.5x / 1x / 2x, previous / next car, camera,
   close. A tap on empty space hides or shows all controls. At the end it stops on the last frame and offers
   "Replay again".

Tunables: data/feedback.json → replay

## Acceptance
- GIVEN two samples THEN poses between them are interpolated, headings across the short way round
- GIVEN a jump of more than 8 m THEN the car snaps
- GIVEN a finish THEN the last sample is at the finish time
- GIVEN more than 10 minutes THEN the newest samples are kept
