---
id: SYS-05
title: Audio, Haptics, VFX
status: Built
depends_on: [SYS-02, GDM-05, GDM-06]
---
## Story
As a player, every slide produces smoke, sound and a little buzz.

## Rules
1. Audio buses: Master, Music, SFX, UI; volumes come from the settings. Every sound is a file in assets/audio/ looked up by name (ogg, then wav) so final audio can replace the generated placeholders without code changes. Sound effects are generated placeholders only; music is the user's own Suno songs.
2. Engine loop with pitch tied to speed and load; tyre screech tied to slip angle; boost whoosh; UI click / confirm / back; coin and reward; lap / finish; roulette tick and win; looped music with its own track list for menus, races (songs rotate), Police Pursuit and the Results screen; a song may have an intro that plays once (music_loop_from_s).
3. Haptics use short Input.vibrate_handheld patterns: drift start, boost, collision, reward, UI confirm. They respect the haptics settings and never fire on desktop.
4. VFX: low-poly tyre smoke (capped), skid marks (pooled, capped), boost flame and speed lines, impact sparks on wall hits and car bumps, camera shake on impact and boost, screen flash on level-up. All pooled, no per-frame allocation; caps come from the quality preset; rivals (and pursuit suspects) leave skid marks too, in a second pool of the same size, so theirs never replace the player's (traffic leaves none); reduced motion disables shake, flash and speed lines.
5. Engine sound family per category (V8 rumble, inline-6, rotary/4-cyl scream, EV whine): one placeholder loop with a per-category pitch offset until real families exist.
Tunables: data/feedback.json, data/settings.json

6. Drive sounds (tools/gen_audio.py), the player's car only: a shift clunk in three qualities (by Transmission), a turbo whistle loop that follows spool, a blow-off at each shift, a nitrous hiss and an empty click. Electric cars have no shift and no blow-off. Volumes: data/feedback.json -> audio.drive and level_db.

## Acceptance
- GIVEN haptics off
  THEN nothing vibrates
- GIVEN quality Low
  THEN skid marks and sparks are off and particle caps are smaller
- GIVEN a file assets/audio/<name>.ogg
  THEN it is played instead of the generated <name>.wav

## Open questions
(none)

## Implementation notes
- Sparks and impact shake trigger on wall hits, car-to-car bumps and boost.
- Built (Phase 7 part E): wall-hit and respawn sounds, glowing Drift Wizard smoke, screen-specific menu music (garage, shop, quests), per-screen entrance slide (skipped with Reduced motion), Test haptics button in Settings.

## Custom Sound Pack & Police Radio Chatter
- `tools/gen_gemini_sounds.py` generates original procedural WAVs (converted to OGG Vorbis in `assets/audio/`): 4 engine types × 5 upgrade levels × 4 rev layers, decel & shift exhaust pops, 4 lightweight rival engine loops, 3 gear shifts, turbo whistle, classic blow-off + 5 escalating `blowoff_stututu_*` variants, nitrous start/loop/empty, skid, wind, gutter, Doppler object/vehicle pass-bys, 4 driving surface loops (`wet`, `gravel`, `dirt`, `grass`), 6 impact/object sounds, wail & yelp sirens, spike strip hit, traffic car/truck loops and horns, `countdown_tick`/`countdown_go`, `rain_loop`, and `results_win`/`results_lose`.
- **Police radio chatter** (`assets/audio/police_radio/`, `data/police_radio.json`, `scripts/logic/police_radio.gd`, `scripts/race/police_radio_player.gd`): plays on a dedicated `Radio` bus under `Master` (synced to `sfx_vol`) only during Police Pursuit (`hunt` / `chase`) and chased Circuit/Sprint races. Enforces priority (`end > heat/takedown > tool/air/lost_found > action > area > filler`), 1.5 s max queue wait, 4 s minimum gap (bypassed by `end`/`heat`/`takedown`), 10 s event cooldown, 14–22 s quiet filler window, no-repeat shuffled clip bags, area follow-ups after `p_lost`, and -5 dB music ducking (0.15 s down, 0.4 s up) without ducking engine or tyre SFX. Preloads only the active mode's clips during race setup. Controlled in Settings > Sound via `police_radio` (default on) and `police_radio_text` (default off, shown in the existing radio slot below the corner sign).
