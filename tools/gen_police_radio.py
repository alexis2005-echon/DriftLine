"""Generates DriftLine's fictional police radio chatter using Kokoro-82M (Apache 2.0) + FFmpeg.

Reads all lines and speaker definitions from police_radio.json, validates every writing rule,
synthesizes speech with kokoro-onnx, applies a gritty phone-friendly police radio effect chain
(band-pass 350-3200 Hz, compression, light distortion, subtle static, 3 rotating click/squelch
pairs, faint synthesized rotor chop for AIR ONE), normalizes to mono 24 kHz OGG (-18 LUFS,
peak <= -1.5 dBFS, trimmed silence), verifies total size <= 3 MB, transcribes with faster-whisper
and rebuilds any unclear clips, and writes updated durations back to police_radio.json.

Models and temporary files are kept strictly outside the project in %LOCALAPPDATA%\\driftline_tts.

Usage:
    %LOCALAPPDATA%\\driftline_tts\\Scripts\\python.exe tools/gen_police_radio.py
    %LOCALAPPDATA%\\driftline_tts\\Scripts\\python.exe tools/gen_police_radio.py --dir assets/audio/police_radio
    %LOCALAPPDATA%\\driftline_tts\\Scripts\\python.exe tools/gen_police_radio.py --no-asr
"""

from __future__ import annotations

import argparse
import html
import json
import math
import os
import re
import subprocess
import sys
import wave
from pathlib import Path

import numpy as np
import soundfile as sf
from kokoro_onnx import Kokoro

SR = 24000
ROOT = Path(__file__).resolve().parent.parent
TTS_HOME = Path(os.environ.get("LOCALAPPDATA", Path.home() / "AppData" / "Local")) / "driftline_tts"
MODELS_DIR = TTS_HOME / "models"
TMP_DIR = TTS_HOME / "tmp_radio"
WHISPER_CACHE = TTS_HOME / "whisper_cache"

DEFAULT_DIR = ROOT / "new_sounds" / "gemini_sounds" / "police_chatter"
MAX_TOTAL_BYTES = 3 * 1024 * 1024

BANNED_WORDS = ("left", "right", "ada")


# ---------------------------------------------------------------------------
# Validation
# ---------------------------------------------------------------------------

def validate_lines(data: dict) -> None:
    errors: list[str] = []
    for ev, clips in data["events"].items():
        for clip in clips:
            txt = clip["text"].strip()
            words = txt.split()
            if not (2 <= len(words) <= 9):
                errors.append(f"{clip['file']}: word count {len(words)} outside [2,9]: {txt!r}")
            if re.search(r"\d", txt):
                errors.append(f"{clip['file']}: contains digit: {txt!r}")
            low = txt.lower()
            for bw in BANNED_WORDS:
                if re.search(rf"\b{bw}\b", low):
                    errors.append(f"{clip['file']}: contains banned word {bw!r}: {txt!r}")
            if clip["speaker"] not in data["speakers"]:
                errors.append(f"{clip['file']}: unknown speaker {clip['speaker']}")
    if errors:
        raise ValueError("Dialogue rule violations:\n  " + "\n  ".join(errors))


def normalize_for_cmp(s: str) -> list[str]:
    s = s.lower()
    s = re.sub(r"[^a-z\s']", " ", s)
    # Normalize common ASR homophones/number transcriptions
    num_map = {
        "1": "one", "7": "seven", "12": "twelve",
        "tires": "tyres", "tire": "tyre", "ok": "okay",
    }
    toks = [num_map.get(t, t) for t in s.split() if t]
    return toks


def transcript_matches(expected: str, got: str) -> tuple[bool, float]:
    a = normalize_for_cmp(expected)
    b = normalize_for_cmp(got)
    if not a:
        return True, 1.0
    if a == b:
        return True, 1.0
    # Word-level Jaccard / LCS overlap ratio
    dp = [[0] * (len(b) + 1) for _ in range(len(a) + 1)]
    for i, wa in enumerate(a, 1):
        for j, wb in enumerate(b, 1):
            if wa == wb or (len(wa) >= 4 and len(wb) >= 4 and wa[:4] == wb[:4]):
                dp[i][j] = dp[i - 1][j - 1] + 1
            else:
                dp[i][j] = max(dp[i - 1][j], dp[i][j - 1])
    score = dp[len(a)][len(b)] / max(len(a), len(b))
    return score >= 0.72, score


# ---------------------------------------------------------------------------
# Radio SFX helpers (3 rotating clicks, 3 squelches, static bed, rotor chop)
# ---------------------------------------------------------------------------

def trim_silence(x: np.ndarray, sr: int, thresh_db: float = -38.0, pad_ms: float = 18.0) -> np.ndarray:
    pk = float(np.max(np.abs(x))) + 1e-9
    thr = pk * (10.0 ** (thresh_db / 20.0))
    idx = np.where(np.abs(x) >= thr)[0]
    if len(idx) == 0:
        return x
    pad = int(pad_ms * 0.001 * sr)
    lo = max(0, int(idx[0]) - pad)
    hi = min(len(x), int(idx[-1]) + pad)
    return x[lo:hi]


def make_click(variant: int) -> np.ndarray:
    """Short radio mic-key click (<= 0.08 s). 3 distinct versions."""
    rng = np.random.default_rng(100 + variant)
    durs = [0.045, 0.058, 0.068]
    n = int(durs[variant % 3] * SR)
    t = np.arange(n) / SR
    tones = [1480.0, 1720.0, 1290.0]
    beep = np.sin(2.0 * math.pi * tones[variant % 3] * t) * np.exp(-t * 95.0) * 0.45
    pop = np.sin(2.0 * math.pi * 240.0 * t) * np.exp(-t * 140.0) * 0.5
    nz = rng.standard_normal(n) * np.exp(-t * 120.0) * 0.55
    x = beep + pop + nz
    return (x / (np.max(np.abs(x)) + 1e-9) * 0.55).astype(np.float32)


def make_squelch(variant: int) -> np.ndarray:
    """Short radio tail squelch (<= 0.15 s). 3 distinct versions."""
    rng = np.random.default_rng(200 + variant)
    durs = [0.095, 0.118, 0.135]
    n = int(durs[variant % 3] * SR)
    t = np.arange(n) / SR
    # Burst of hiss with abrupt cutoff chirp
    nz = rng.standard_normal(n)
    env = np.minimum(1.0, t / 0.004) * (1.0 - np.clip((t - durs[variant % 3] * 0.65) / (durs[variant % 3] * 0.35), 0.0, 1.0))
    freqs = [1920.0, 1580.0, 2240.0]
    chirp = np.sin(2.0 * math.pi * freqs[variant % 3] * t) * np.exp(-t * 55.0) * 0.25
    x = (nz * 0.65 + chirp) * env
    return (x / (np.max(np.abs(x)) + 1e-9) * 0.48).astype(np.float32)


def make_static_bed(n: int, seed: int, air_one: bool = False) -> np.ndarray:
    """Subtle radio noise bed; adds faint noise-based rotor chop for AIR ONE (never reuses chopper_loop.wav)."""
    rng = np.random.default_rng(seed)
    t = np.arange(n) / SR
    # Mild continuous static hiss
    static = rng.standard_normal(n).astype(np.float64) * 0.032
    if air_one:
        # Original helicopter rotor thump made solely from AM-modulated noise
        blade_hz = 13.5
        chop_env = (0.5 + 0.5 * np.sin(2.0 * math.pi * blade_hz * t)) ** 2.4
        rotor_nz = rng.standard_normal(n).astype(np.float64)
        # Simple 2-pole moving low-pass feel by smoothing noise for rotor thud
        k = 28
        rotor_lp = np.convolve(rotor_nz, np.ones(k) / k, mode="same")
        static += rotor_lp * chop_env * 0.34
        static *= 1.35
    return static.astype(np.float32)


def write_pcm_wav(path: Path, x: np.ndarray) -> None:
    pcm = (np.clip(x, -1.0, 1.0) * 32767.0).astype("<i2")
    with wave.open(str(path), "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SR)
        wf.writeframes(pcm.tobytes())


def ffprobe_duration(path: Path) -> float:
    out = subprocess.check_output(
        [
            "ffprobe", "-v", "error",
            "-show_entries", "format=duration",
            "-of", "default=noprint_wrappers=1:nokey=1",
            str(path),
        ],
        text=True,
    ).strip()
    return float(out)


def process_radio_ffmpeg(raw_wav: Path, bed_wav: Path, click_wav: Path, squelch_wav: Path, out_ogg: Path, is_air: bool) -> float:
    """Applies radio bandpass, compression, light distortion, static/rotor bed, click+squelch, and -18 LUFS norm."""
    # Step 1: Process speech + bed + click/squelch to intermediate 24 kHz mono WAV
    mid_wav = TMP_DIR / (out_ogg.stem + "_mid.wav")
    bed_vol = "0.75" if is_air else "0.52"
    fc = (
        f"[0:a]highpass=f=350,lowpass=f=3200,equalizer=f=1850:width_type=o:width=1.4:g=2.5,"
        f"acompressor=threshold=-22dB:ratio=6:attack=4:release=80:makeup=5,"
        f"asoftclip=type=tanh:threshold=0.72,alimiter=limit=0.92[v];"
        f"[1:a]highpass=f=220,lowpass=f=3000,volume={bed_vol}[b];"
        f"[v][b]amix=inputs=2:duration=first:dropout_transition=0:normalize=0[vb];"
        f"[2:a]highpass=f=400,lowpass=f=3200[cl];"
        f"[3:a]highpass=f=400,lowpass=f=3400[sq];"
        f"[cl][vb][sq]concat=n=3:v=0:a=1[out]"
    )
    subprocess.run(
        [
            "ffmpeg", "-loglevel", "error", "-y",
            "-i", str(raw_wav),
            "-i", str(bed_wav),
            "-i", str(click_wav),
            "-i", str(squelch_wav),
            "-filter_complex", fc,
            "-map", "[out]",
            "-ar", str(SR), "-ac", "1",
            str(mid_wav),
        ],
        check=True,
    )

    # Step 2: Two-pass loudnorm to exact -18 LUFS, true peak <= -1.5 dB -> mono 24 kHz OGG Vorbis
    # Using q=2.5 (~28-36 kbps mono 24kHz) keeps 113 clips comfortably under 1.2 MB (well under 3 MB cap).
    pass1 = subprocess.run(
        [
            "ffmpeg", "-loglevel", "info", "-y",
            "-i", str(mid_wav),
            "-af", "loudnorm=I=-18:TP=-1.5:LRA=7:print_format=json",
            "-f", "null", "-",
        ],
        capture_output=True, text=True, check=True,
    )
    m = re.search(r"\{[^{}]*\"input_i\"[^{}]*\}", pass1.stderr, re.DOTALL)
    if m:
        st = json.loads(m.group(0))
        ln = (
            f"loudnorm=I=-18:TP=-1.5:LRA=7:"
            f"measured_I={st['input_i']}:measured_TP={st['input_tp']}:"
            f"measured_LRA={st['input_lra']}:measured_thresh={st['input_thresh']}:"
            f"offset={st['target_offset']}:linear=true"
        )
    else:
        ln = "loudnorm=I=-18:TP=-1.5:LRA=7"

    subprocess.run(
        [
            "ffmpeg", "-loglevel", "error", "-y",
            "-i", str(mid_wav),
            "-af", f"{ln},alimiter=limit=0.83",
            "-ar", str(SR), "-ac", "1",
            "-c:a", "libvorbis", "-q:a", "2.5",
            str(out_ogg),
        ],
        check=True,
    )
    return round(ffprobe_duration(out_ogg), 3)


def load_audio_16k(ogg_path: Path) -> np.ndarray:
    """Decode OGG to 16 kHz mono float32 numpy array via ffmpeg (avoids PyAV metadata_errors bug)."""
    raw = subprocess.check_output([
        "ffmpeg", "-v", "error", "-i", str(ogg_path),
        "-f", "f32le", "-acodec", "pcm_f32le", "-ac", "1", "-ar", "16000", "-",
    ])
    return np.frombuffer(raw, dtype=np.float32)


def synthesize_one(kokoro: Kokoro, clip: dict, speaker_cfg: dict, variant_idx: int, out_dir: Path, attempt: int = 0) -> tuple[float, Path]:
    # Slight speed nudge on retries so ambiguous words enunciate more clearly
    speed = float(speaker_cfg["speed"]) * (1.0 if attempt == 0 else max(0.88, 1.0 - 0.05 * attempt))
    samples, sr = kokoro.create(clip["text"], voice=speaker_cfg["voice"], speed=speed, lang=speaker_cfg["lang"])
    x = np.asarray(samples, dtype=np.float32)
    if x.ndim > 1:
        x = np.mean(x, axis=1)
    if sr != SR:
        # Linear resample (Kokoro natively outputs 24 kHz)
        new_n = int(round(len(x) * SR / sr))
        x = np.interp(np.linspace(0, len(x) - 1, new_n), np.arange(len(x)), x).astype(np.float32)
    x = trim_silence(x, SR)
    # Normalize raw speech peak for consistent compression behavior
    pk = float(np.max(np.abs(x))) + 1e-9
    x = x / pk * 0.85

    raw_wav = TMP_DIR / (Path(clip["file"]).stem + "_raw.wav")
    bed_wav = TMP_DIR / (Path(clip["file"]).stem + "_bed.wav")
    click_wav = TMP_DIR / f"click_{variant_idx % 3}.wav"
    squelch_wav = TMP_DIR / f"squelch_{variant_idx % 3}.wav"
    write_pcm_wav(raw_wav, x)
    is_air = clip["speaker"] == "AIR_ONE"
    write_pcm_wav(bed_wav, make_static_bed(len(x), seed=5000 + variant_idx + attempt * 999, air_one=is_air))

    out_ogg = out_dir / clip["file"]
    dur = process_radio_ffmpeg(raw_wav, bed_wav, click_wav, squelch_wav, out_ogg, is_air=is_air)
    if dur > 2.8 and attempt == 0:
        # Auto-nudge speed so every clip stays inside the 0.8–2.8 s window
        faster_speed = min(1.30, max(speed * (dur / 2.58), speed + 0.08))
        samples2, sr2 = kokoro.create(clip["text"], voice=speaker_cfg["voice"], speed=faster_speed, lang=speaker_cfg["lang"])
        x2 = np.asarray(samples2, dtype=np.float32)
        if x2.ndim > 1:
            x2 = np.mean(x2, axis=1)
        if sr2 != SR:
            new_n = int(round(len(x2) * SR / sr2))
            x2 = np.interp(np.linspace(0, len(x2) - 1, new_n), np.arange(len(x2)), x2).astype(np.float32)
        x2 = trim_silence(x2, SR)
        x2 = x2 / (float(np.max(np.abs(x2))) + 1e-9) * 0.85
        write_pcm_wav(raw_wav, x2)
        write_pcm_wav(bed_wav, make_static_bed(len(x2), seed=5000 + variant_idx, air_one=is_air))
        dur = process_radio_ffmpeg(raw_wav, bed_wav, click_wav, squelch_wav, out_ogg, is_air=is_air)
    return dur, raw_wav


# ---------------------------------------------------------------------------
# Preview HTML generator
# ---------------------------------------------------------------------------

def write_preview_html(data: dict, out_dir: Path) -> None:
    sections = []
    total_clips = 0
    for ev, clips in data["events"].items():
        rows = []
        for c in clips:
            total_clips += 1
            sp = html.escape(data["speakers"][c["speaker"]]["label"])
            sp_cls = c["speaker"].lower()
            txt = html.escape(c["text"])
            fn = html.escape(c["file"])
            dur = c.get("duration", 0.0)
            rows.append(
                f'<div class="clip">'
                f'<button class="play" onclick="playClip(\'{fn}\', this)">&#9654;</button>'
                f'<span class="badge {sp_cls}">{sp}</span>'
                f'<span class="line">{txt}</span>'
                f'<span class="meta">{dur:.2f}s &middot; <code>{fn}</code></span>'
                f'</div>'
            )
        sections.append(f'<section><h2>{html.escape(ev)} <small>({len(clips)})</small></h2>' + "\n".join(rows) + "</section>")

    page = f"""<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>DriftLine — Police Radio Preview ({total_clips} clips)</title>
<style>
  :root {{ color-scheme: dark; }}
  body {{ font-family: system-ui, -apple-system, sans-serif; background: #0f1318; color: #e8eef5; max-width: 960px; margin: 0 auto; padding: 24px 16px 64px; }}
  h1 {{ margin: 0 0 6px; font-size: 1.5rem; letter-spacing: .02em; }}
  .sub {{ color: #96a4b5; margin-bottom: 22px; font-size: .92rem; }}
  section {{ background: #171d26; border: 1px solid #263040; border-radius: 10px; padding: 14px 16px; margin-bottom: 14px; }}
  h2 {{ margin: 0 0 10px; font-size: 1.02rem; color: #7fa6ff; }}
  h2 small {{ color: #8c9aab; font-weight: 400; }}
  .clip {{ display: grid; grid-template-columns: 36px 108px 1fr auto; gap: 10px; align-items: center; padding: 7px 0; border-top: 1px solid #222b38; }}
  .clip:first-of-type {{ border-top: 0; }}
  button.play {{ width: 32px; height: 32px; border-radius: 50%; border: 1px solid #3c4d66; background: #202a38; color: #e8eef5; cursor: pointer; font-size: 12px; }}
  button.play:hover {{ background: #2f4360; }}
  button.play.playing {{ background: #2f7d57; border-color: #4cc38a; }}
  .badge {{ font-size: .72rem; font-weight: 700; letter-spacing: .04em; text-align: center; padding: 3px 6px; border-radius: 5px; }}
  .dispatch {{ background: #23334d; color: #8ab4ff; }}
  .unit_7 {{ background: #3b2d1d; color: #ffb463; }}
  .unit_12 {{ background: #3d2138; color: #f58ad8; }}
  .air_one {{ background: #1f3b34; color: #6fe3ba; }}
  .line {{ font-size: .96rem; }}
  .meta {{ color: #7f8fa3; font-size: .78rem; white-space: nowrap; }}
  code {{ color: #a7b8ce; }}
</style>
</head>
<body>
<h1>DriftLine — Police Radio Preview</h1>
<div class="sub">{total_clips} mono 24 kHz OGG clips &middot; Kokoro-82M v1.0 (Apache 2.0) &middot; Fictional units (no real police codes or car names). Click any button to audition.</div>
<audio id="player"></audio>
{''.join(sections)}
<script>
const player = document.getElementById('player');
let activeBtn = null;
function playClip(file, btn) {{
  if (activeBtn) activeBtn.classList.remove('playing');
  player.src = file;
  player.play();
  activeBtn = btn;
  btn.classList.add('playing');
}}
player.addEventListener('ended', () => {{ if (activeBtn) activeBtn.classList.remove('playing'); }});
</script>
</body>
</html>
"""
    (out_dir / "police_radio_preview.html").write_text(page, encoding="utf-8")


# ---------------------------------------------------------------------------
# Main
# ---------------------------------------------------------------------------

def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--dir", type=Path, default=DEFAULT_DIR, help="Directory containing police_radio.json and output OGGs")
    parser.add_argument("--no-asr", action="store_true", help="Skip faster-whisper transcription check")
    parser.add_argument("--resume", action="store_true", help="Skip existing valid OGG files and only generate missing ones")
    args = parser.parse_args()

    out_dir: Path = args.dir.resolve()
    json_path = out_dir / "police_radio.json"
    data = json.loads(json_path.read_text(encoding="utf-8"))
    validate_lines(data)

    TMP_DIR.mkdir(parents=True, exist_ok=True)
    out_dir.mkdir(parents=True, exist_ok=True)

    # Pre-generate 3 click & 3 squelch variants
    for v in range(3):
        write_pcm_wav(TMP_DIR / f"click_{v}.wav", make_click(v))
        write_pcm_wav(TMP_DIR / f"squelch_{v}.wav", make_squelch(v))

    onnx_path = MODELS_DIR / "kokoro-v1.0.onnx"
    voices_path = MODELS_DIR / "voices-v1.0.bin"
    if not onnx_path.exists() or not voices_path.exists():
        raise FileNotFoundError(f"Missing Kokoro model files in {MODELS_DIR}")

    print(f"Loading Kokoro-82M from {MODELS_DIR} ...")
    kokoro = Kokoro(str(onnx_path), str(voices_path))

    total = sum(len(v) for v in data["events"].values())
    print(f"Generating {total} police radio clips into {out_dir} ...")
    idx = 0
    raw_paths: dict[str, Path] = {}
    dur_warnings: list[str] = []
    for ev, clips in data["events"].items():
        for clip in clips:
            sp_cfg = data["speakers"][clip["speaker"]]
            out_ogg = out_dir / clip["file"]
            reused = False
            if args.resume and out_ogg.exists() and out_ogg.stat().st_size > 2000:
                try:
                    dur = round(ffprobe_duration(out_ogg), 3)
                    reused = dur > 0.2
                except Exception:
                    reused = False
            if not reused:
                dur, raw_wav = synthesize_one(kokoro, clip, sp_cfg, idx, out_dir, attempt=0)
                raw_paths[clip["file"]] = raw_wav
            clip["duration"] = dur
            if dur < 0.8 or dur > 2.8:
                dur_warnings.append(f"{clip['file']}: {dur:.2f}s ({clip['text']})")
            idx += 1
        print(f"  [{idx:3d}/{total}] {ev}", flush=True)

    # Optional offline ASR check with faster-whisper (transcribes processed OGGs!)
    rebuilt: list[str] = []
    unsure: list[str] = []
    if not args.no_asr:
        try:
            from faster_whisper import WhisperModel
            WHISPER_CACHE.mkdir(parents=True, exist_ok=True)
            print("Loading faster-whisper (tiny.en) for transcript verification ...", flush=True)
            asr = WhisperModel("tiny.en", device="cpu", compute_type="int8", download_root=str(WHISPER_CACHE))
            idx2 = 0
            for ev, clips in data["events"].items():
                for clip in clips:
                    ogg = out_dir / clip["file"]
                    segs, _ = asr.transcribe(load_audio_16k(ogg), language="en", beam_size=3, vad_filter=False)
                    got = " ".join(s.text for s in segs).strip()
                    ok, score = transcript_matches(clip["text"], got)
                    if not ok:
                        # Retry up to 2 times with slower enunciation
                        best_score = score
                        best_got = got
                        for att in (1, 2):
                            sp_cfg = data["speakers"][clip["speaker"]]
                            dur, _ = synthesize_one(kokoro, clip, sp_cfg, idx2 + att, out_dir, attempt=att)
                            clip["duration"] = dur
                            segs2, _ = asr.transcribe(load_audio_16k(ogg), language="en", beam_size=3, vad_filter=False)
                            got2 = " ".join(s.text for s in segs2).strip()
                            ok2, score2 = transcript_matches(clip["text"], got2)
                            if score2 > best_score:
                                best_score, best_got = score2, got2
                            if ok2:
                                ok = True
                                break
                        rebuilt.append(f"{clip['file']} (expected={clip['text']!r}, got={best_got!r}, score={best_score:.2f})")
                        if not ok:
                            unsure.append(f"{clip['file']}: expected={clip['text']!r} vs ASR={best_got!r}")
                    idx2 += 1
        except Exception as exc:
            print(f"ASR check skipped due to error: {exc}", flush=True)

    # Save updated JSON + preview HTML
    json_path.write_text(json.dumps(data, indent=2) + "\n", encoding="utf-8")
    write_preview_html(data, out_dir)

    # Size report
    oggs = sorted(out_dir.glob("*.ogg"))
    total_bytes = sum(p.stat().st_size for p in oggs)
    print(f"\nGenerated {len(oggs)} OGG files — total size: {total_bytes / (1024 * 1024):.2f} MB (cap 3.00 MB)")
    if total_bytes > MAX_TOTAL_BYTES:
        print("WARNING: Total size exceeds 3 MB!")
    if dur_warnings:
        print("Duration outside 0.8–2.8 s:")
        for w in dur_warnings:
            print("  " + w)
    print(f"Rebuilt after ASR check: {len(rebuilt)}")
    for r in rebuilt:
        print("  REBUILT:", r)
    if unsure:
        print("Still unsure after retries:")
        for u in unsure:
            print("  UNSURE:", u)


if __name__ == "__main__":
    main()
