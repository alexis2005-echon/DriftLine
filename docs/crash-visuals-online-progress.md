# DriftLine: Crash Physics, Visual FX & Online Redesign Progress

## Part 1: Gameplay & Physics — DONE
- **Wrong-way warning** (`scripts/logic/race_progress.gd`, `scripts/race/race_director.gd`, `scripts/ui/race_hud.gd`): ~1.0 s forward wrong-way trigger, immediate clear on turning around, suppressed in free-roam/drifts/spins/post-crash reverse.
- **Two-wheel ramp jumps & landings** (`scripts/logic/air_motion.gd`, `scripts/logic/vehicle_sim.gd`, `scripts/car_controller.gd`, `scripts/race/race_feedback.gd`): 4-wheel ramp height sampling, natural roll/pitch torque, heavy air feel, clean 4-wheel thud vs sloppy bounce/wobble/speed loss vs roof/side auto-reset.
- **MW collisions, sideswipes & impact feedback** (`scripts/logic/car_collision.gd`, `scripts/logic/vehicle_sim.gd`, `scripts/camera_rig.gd`, `scripts/race/race_feedback.gd`, `data/feedback.json`): mass-weighted speed/angle impacts, non-stopping sideswipes with continuous sparks & metal-grinding audio, 38–48 ms hit-stop (off online), directional camera kick + shake, strong vibration.
- **Traffic weight bug** (`scripts/race/road_traffic.gd`, `scripts/logic/traffic_flow.gd`): fixed `TrafficFlow.LOOSE` shortcut that bypassed mass exchange on repeat hits; loose traffic now keeps full weight on every impact.
- **Major crashes** (`scripts/logic/vehicle_sim.gd`, `scripts/cutscenes/chase_film.gd`, `scripts/race/race_director.gd`, `scripts/ui/race_hud.gd`): high-speed head-on wall/traffic ~2.0 s cutscene (offline) -> clear drivable road pose + 3 s `CAR IMMOBILIZED` countdown -> 1.8 s ghosting with blink & overlap safety + 2.5 s cooldown; online skips cutscene/hit-stop/pause and syncs via `NetCodec.F_IMMOBILIZED`.
- **Spike strips** (`scripts/race/road_hazard.gd`, `scripts/cutscenes/chase_film.gd`, `scripts/race/race_director.gd`, `scripts/race/race_traffic.gd`): 30% max health damage, 2.0 s slide-to-stop `TIRES SPIKED` immobilization (once per car per strip), offline tire cutscene, AI/online skip cutscene and sync via `NetCodec.F_SPIKED`.
- **Police siren for player's police vehicles** (`scripts/car_controller.gd`, `scripts/ui/race_hud.gd`, `scripts/race/race_director.gd`, `scripts/logic/race_recording.gd`, `scripts/race/replay_player.gd`, `scripts/net/net_codec.gd`, `scripts/net/net_race.gd`): top-right `SIREN` toggle button (clear of bottom driving controls), auto-on in pursuits, off in other modes, seamless `siren_loop.ogg` on SFX bus, stops on pause/finish/wrecked, ducks in cutscenes, recorded in replays (`RaceRecording.SIREN`), 3D distance-attenuated online (`NetCodec.F_SIREN`).

## Part 2: Visual Effects — DONE
- **Display Settings & Prefs** (`data/settings.json`, `scripts/prefs.gd`, `scripts/ui/settings_screen.gd`):
  - `fx_bloom` (`Light`), `fx_instancing` (`Medium`), `fx_pbr` (`Medium`), `fx_volumetric` (`High only`), `fx_anime` (`High only`), plus existing `fx_color_grade` (`High only`, reused without duplication), `fx_motion_blur` (`High only`), `fx_exp_fog` (`High only`).
  - All off by default, zero cost when off, apply immediately in-game and saved, `High only` effects grayed out below High with note.
- **Shaders & Manager** (`scripts/vfx/visual_fx.gd`, `assets/shaders/volumetric_beam.gdshader`, `assets/shaders/anime_outline.gdshader`, `scripts/logic/env_preset.gd`, `scripts/race/world_env.gd`, `scripts/race/race_director.gd`):
  - Procedural `MultiMeshInstance3D` grass/plants strictly off-road and low-profile.
  - PBR material enhancements with clean restore when off.
  - Emissive bloom via `WorldEnvironment` HDR threshold.
  - Cheap mobile volumetric light cones (headlights, streetlamps, sun shaft).
  - Distance-thinned, anti-flicker inverted-hull Anime outlines + automatic highlight/glow tightening when paired with Bloom or PBR.

## Part 3: Online Mode Pages — DONE
- **Redesigned UI** (`scripts/ui/online_screen.gd`, `scripts/ui/room_events.gd`, `scripts/ui/location_map.gd`):
  - Removed all "coming soon" labels; omitted non-working Online Leaderboards and Online Drift Battle.
  - Clean 4-choice entry (`Quick Match`, `Create Room`, `Join Room`, `Local Wi-Fi`), consistent header (Back, Title, Connection Status) on every page, large thumb-friendly landscape buttons, clear loading/empty/error states with Retry/Back.
  - Room page shows players, cars, PR, ready state, room code with Copy button, and live `LocationMap` route preview (shape, start/finish, direction arrows, map name, race type, distance/laps, road surface, weather) synced for everyone in the room.
