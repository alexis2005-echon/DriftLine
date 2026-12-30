# DriftLine — Custom Procedural Sound Pack (`gemini_sounds`)

Generated with 100% original procedural synthesis (`tools/gen_gemini_sounds.py`) using only `numpy` + `scipy` — no external samples or copyrighted audio.

- **Total files:** 130 WAV files (20.31 MB)
- **Format:** 44,100 Hz, 16-bit PCM WAV (mono for positional/engine SFX, stereo for ambience/pass-bys/stingers)
- **Regenerate:** `python tools/gen_gemini_sounds.py` (add `--ogg` if `ffmpeg` is installed on PATH to also output `.ogg` copies for `engines/`)
- **Regenerate showcase samples:** `python tools/gen_gemini_samples.py`

---

## Audition Samples (`samples/`, 5 stereo demo tracks)
- `01_engines_showcase.wav` (27.7 s) — Revs through Import (Stock & Drift Wizard), Powerhouse (Sport & Drift Wizard), Touring (Pro), and Electric (Drift Wizard) with upshifts, turbo whistle, stututu, shift pops, and lift-off decel pops.
- `02_stututu_and_shifts_showcase.wav` (13.4 s) — `shift_1..3`, classic `blowoff`, all 5 `blowoff_stututu` variants (`stock` → `drift_wizard`), turbo sweep, and nitrous (`boost` → `nitro_loop` → `nitro_empty`).
- `03_driving_surfaces_and_passbys.wav` (19.9 s) — Skid, wind, gutter run, Doppler object & vehicle pass-bys, wet/gravel/dirt/grass surface loops, and rain.
- `04_hits_traffic_and_other.wav` (25.8 s) — All 6 hits/objects, wail & yelp sirens, spike strip hit, traffic car/truck loops + horns, 3-2-1-GO countdown, win & lose stingers.
- `05_mini_race_demo.wav` (20.5 s) — Full mixed stereo mini drift run combining countdown, launch, gear shifts + stututu + pops, rain/wet spray, skid + gutter, pass-bys + horn, nitrous, siren, decel pops, and victory stinger.

---

## Folder Layout

### `engines/` (90 files + `engine_layers.json`)
- `{import,powerhouse,touring,electric}/{stock,budget,sport,pro,drift_wizard}/{idle,low,mid,high}.wav` — 80 seamless loops matching DriftLine's `EngineAudio.LAYER_RPM` table.
- `_shared/decel_pops_{1,2,3}.wav` — irregular high-RPM throttle lift-off overrun crackles.
- `_shared/shift_pop_{1,2,3}.wav` — punchy upshift exhaust bangs/double-pops.
- `rival/rival_{import,powerhouse,touring,electric}_loop.wav` — 4 lightweight, warmer mid-RPM loops for rival cars.

### `gears_turbo_nitrous/` (13 files)
- `shift_{1,2,3}.wav` — heavy street clunk, sport sequential snap, Drift Wizard dog-box whip.
- `turbo_loop.wav` — seamless compressor whistle + intake air rush.
- `blowoff.wav` — classic vented BOV release.
- `blowoff_stututu_{stock,budget,sport,pro,drift_wizard}.wav` — 5 escalating turbo compressor-surge ("stututu") variants (2-pulse subtle flutter up to 7-pulse big-turbo metallic surge with wastegate crack).
- `boost.wav` — nitrous ignition whoosh.
- `nitro_loop.wav` — seamless high-pressure nitrous burn hiss + sub roar.
- `nitro_empty.wav` — double dry solenoid click.

### `driving/` (9 files)
- `skid_loop.wav` — seamless multi-resonance rubber tire squeal.
- `wind_loop.wav` — seamless stereo aerodynamic wind rush.
- `gutter.wav` — gutter drop thud + concrete scrape.
- `passby_object.wav` — stereo Doppler air whoosh passing roadside objects.
- `passby_vehicle.wav` — stereo Doppler whoosh passing vehicles (with subtle Doppler hum).
- `surface_{wet,gravel,dirt,grass}_loop.wav` — 4 seamless stereo driving surface loops.

### `hits_objects/` (6 files)
- `wall_hit.wav`, `metal_clang.wav`, `knock.wav`, `wood_crack.wav`, `rustle.wav`, `water.wav`

### `other/` (12 files)
- `siren_loop.wav` — seamless police wail siren loop.
- `siren_yelp_loop.wav` — seamless fast pursuit yelp siren loop.
- `spike_hit.wav` — metallic spike rake + tire blowout + deflating hiss & flat flap.
- `traffic_car_loop.wav` — muted everyday 4-cyl traffic loop.
- `traffic_truck_loop.wav` — deep diesel 6-cyl truck loop.
- `horn_car.wav` — dual-tone passenger car horn (F4/A4).
- `horn_truck.wav` — booming air-horn chord.
- `countdown_tick.wav` / `countdown_go.wav` — 3-2-1-GO countdown sounds.
- `rain_loop.wav` — seamless wide stereo rain ambience.
- `results_win.wav` / `results_lose.wav` — victory fanfare and defeat stinger.

---

## Integration Note
- `AudioManager` (`scripts/audio_manager.gd`) loads SFX from `res://assets/audio/` (`.ogg`, `.mp3`, then `.wav`), so files like `skid_loop.wav`, `turbo_loop.wav`, `blowoff.wav`, `shift_1..3.wav`, `wall_hit.wav`, etc. can drop straight into `assets/audio/`.
- `EngineAudio` (`scripts/audio/engine_audio.gd`) currently casts engine files `as AudioStreamOggVorbis` (`.ogg`). Either convert the WAVs in `engines/` to `.ogg` (e.g., via Audacity or `python tools/gen_gemini_sounds.py --ogg` with `ffmpeg` installed) or widen that cast to `AudioStream` / `AudioStreamWAV` when wiring them in.
