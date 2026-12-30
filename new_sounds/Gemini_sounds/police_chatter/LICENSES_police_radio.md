# Police Radio Chatter — Licences (`gemini_sounds/police_chatter`)

Ready to merge into `assets/LICENSES.md` when moving to Part 2.

## Voice Model & Voices (Apache License 2.0 — commercial use allowed)

| Component | Name / ID | Source | Licence |
|---|---|---|---|
| TTS model | Kokoro-82M v1.0 (`kokoro-v1.0.onnx`) | `hexgrad/Kokoro-82M` / `thewh1teagle/kokoro-onnx` (`model-files-v1.0`) | Apache License 2.0 |
| Voice pack | `voices-v1.0.bin` | `thewh1teagle/kokoro-onnx` (`model-files-v1.0`) | Apache License 2.0 |
| DISPATCH voice | `bf_emma` (British English, female) | Kokoro-82M v1.0 built-in voice | Apache License 2.0 |
| UNIT SEVEN voice | `am_onyx` (American English, male) | Kokoro-82M v1.0 built-in voice | Apache License 2.0 |
| UNIT TWELVE voice | `af_nova` (American English, female) | Kokoro-82M v1.0 built-in voice | Apache License 2.0 |
| AIR ONE voice | `bm_george` (British English, male) | Kokoro-82M v1.0 built-in voice | Apache License 2.0 |

## Build Tooling (not bundled in the game)
- `kokoro-onnx` (MIT) + `onnxruntime` (MIT) + `espeakng-loader` (MIT wrapper; `espeak-ng` is GPL-3.0, used strictly offline at build time as a phonemizer tool and never shipped in the game).
- `FFmpeg` (radio filter chain, loudness normalization, OGG Vorbis encoding — build-time only).
- `faster-whisper` (MIT — offline transcript check at build time only).
- Mic-key clicks, tail squelches, static bed, and AIR ONE rotor noise are synthesized procedurally in `tools/gen_police_radio.py` (`numpy`).
- No real person's voice was cloned or imitated; no `chopper_loop.wav` audio was reused.
