"""Synthesizes a complete, high-quality custom sound pack for DRIFTLINE into new_sounds/gemini_sounds/.

Everything is 100% original procedural synthesis using only numpy + scipy (no external samples,
no copyrighted audio, no pedalboard/soundfile required). Exports 44.1 kHz 16-bit PCM WAV files.
If ffmpeg is on PATH and --ogg is passed, also converts engine layers to OGG Vorbis for direct
drop-in use with EngineAudio.

Usage:
    python tools/gen_gemini_sounds.py
    python tools/gen_gemini_sounds.py --ogg
"""

from __future__ import annotations

import argparse
import json
import math
import os
import shutil
import subprocess
import zlib
from pathlib import Path

import numpy as np
from scipy.signal import butter, fftconvolve, lfilter, sosfilt

SR = 44100
ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "new_sounds" / "gemini_sounds"

LEVELS = ["stock", "budget", "sport", "pro", "drift_wizard"]
LAYERS = ["idle", "low", "mid", "high"]

# Exact RPM table matching scripts/audio/engine_audio.gd
ENGINE_CATS = {
    "import": {
        "cyl": 4,
        # Slight alternating pulse variation (header/intake balance) for sporty I4 character
        "pattern": [1.0, 0.90, 0.96, 0.88],
        # Equal 180-deg crank intervals, tiny runner-length offset
        "phase_jit": [0.0, 0.012, -0.008, 0.006],
        "rpm": [950.0, 3000.0, 5600.0, 8600.0],
        # Exhaust cavity resonances: (freq_hz, Q, gain)
        "res": [(185.0, 2.4, 1.0), (520.0, 2.9, 0.75), (1450.0, 3.6, 0.48), (2950.0, 4.5, 0.28)],
        "lp": [1900.0, 2600.0, 3800.0, 5800.0, 8400.0],
        "hp": 52.0,
        "tau": 0.0042,
        "intake": 0.40,
        "rasp_hz": 2200.0,
        "gain_db": 0.0,
        "sub_gain": 0.22,
        "header_echo_ms": 2.4,
    },
    "powerhouse": {
        "cyl": 8,
        # Cross-plane V8 uneven firing strengths & runner offsets -> iconic burble/chug
        "pattern": [1.00, 0.56, 0.92, 0.52, 0.98, 0.64, 0.84, 0.54],
        "phase_jit": [0.0, -0.032, 0.018, -0.025, 0.028, -0.018, 0.010, -0.022],
        "rpm": [750.0, 2300.0, 4200.0, 6400.0],
        "res": [(88.0, 2.0, 1.30), (225.0, 2.4, 0.95), (610.0, 2.8, 0.58), (1380.0, 3.5, 0.30)],
        "lp": [1250.0, 1750.0, 2600.0, 3900.0, 5600.0],
        "hp": 36.0,
        "tau": 0.0072,
        "intake": 0.24,
        "rasp_hz": 1250.0,
        "gain_db": 1.2,
        "sub_gain": 0.34,
        "header_echo_ms": 4.6,
    },
    "touring": {
        "cyl": 6,
        # Smooth, balanced inline-6 growl with silky harmonic sing
        "pattern": [1.00, 0.96, 0.98, 0.95, 0.99, 0.97],
        "phase_jit": [0.0, 0.005, -0.004, 0.003, -0.005, 0.004],
        "rpm": [800.0, 2600.0, 4800.0, 7200.0],
        "res": [(142.0, 2.3, 1.05), (420.0, 2.9, 0.78), (1120.0, 3.4, 0.45), (2450.0, 4.2, 0.24)],
        "lp": [1650.0, 2250.0, 3300.0, 4900.0, 7200.0],
        "hp": 44.0,
        "tau": 0.0053,
        "intake": 0.30,
        "rasp_hz": 1750.0,
        "gain_db": 0.3,
        "sub_gain": 0.25,
        "header_echo_ms": 3.3,
    },
}

ELECTRIC_RPM = [1000.0, 4000.0, 9000.0, 15000.0]


# ---------------------------------------------------------------------------
# DSP Utilities
# ---------------------------------------------------------------------------

def seed_for(key: str) -> np.random.Generator:
    return np.random.default_rng(zlib.crc32(key.encode("utf-8")))


def time_vec(seconds: float) -> np.ndarray:
    return np.arange(int(round(seconds * SR)), dtype=np.float64) / SR


def env_ar(n: int, attack_s: float = 0.004, release_s: float = 0.04) -> np.ndarray:
    e = np.ones(n, dtype=np.float64)
    a = min(n, max(1, int(attack_s * SR)))
    r = min(n, max(1, int(release_s * SR)))
    e[:a] = np.sin(np.linspace(0.0, np.pi * 0.5, a))
    e[-r:] = np.minimum(e[-r:], np.cos(np.linspace(0.0, np.pi * 0.5, r)))
    return e


def butter_lp(x: np.ndarray, cutoff: float, order: int = 4) -> np.ndarray:
    c = float(np.clip(cutoff, 20.0, SR * 0.47))
    sos = butter(order, c / (SR * 0.5), btype="low", output="sos")
    return sosfilt(sos, x)


def butter_hp(x: np.ndarray, cutoff: float, order: int = 2) -> np.ndarray:
    c = float(np.clip(cutoff, 15.0, SR * 0.47))
    sos = butter(order, c / (SR * 0.5), btype="high", output="sos")
    return sosfilt(sos, x)


def butter_bp(x: np.ndarray, lo: float, hi: float, order: int = 3) -> np.ndarray:
    nyq = SR * 0.5
    lo_c = float(np.clip(lo, 15.0, nyq * 0.90))
    hi_c = float(np.clip(hi, lo_c + 20.0, nyq * 0.96))
    sos = butter(order, [lo_c / nyq, hi_c / nyq], btype="band", output="sos")
    return sosfilt(sos, x)


def peaking_eq(x: np.ndarray, fc: float, gain_db: float, q: float = 1.4) -> np.ndarray:
    if abs(gain_db) < 0.05:
        return x
    fc = float(np.clip(fc, 25.0, SR * 0.46))
    A = 10.0 ** (gain_db / 40.0)
    w0 = 2.0 * math.pi * fc / SR
    alpha = math.sin(w0) / (2.0 * max(q, 0.1))
    cosw = math.cos(w0)
    b0 = 1.0 + alpha * A
    b1 = -2.0 * cosw
    b2 = 1.0 - alpha * A
    a0 = 1.0 + alpha / A
    a1 = -2.0 * cosw
    a2 = 1.0 - alpha / A
    b = np.array([b0, b1, b2], dtype=np.float64) / a0
    a = np.array([1.0, a1 / a0, a2 / a0], dtype=np.float64)
    return lfilter(b, a, x)


def resonant_bp(x: np.ndarray, fc: float, q: float) -> np.ndarray:
    fc = float(np.clip(fc, 30.0, SR * 0.46))
    w0 = 2.0 * math.pi * fc / SR
    alpha = math.sin(w0) / (2.0 * max(q, 0.2))
    b = np.array([alpha, 0.0, -alpha], dtype=np.float64)
    a = np.array([1.0 + alpha, -2.0 * math.cos(w0), 1.0 - alpha], dtype=np.float64)
    return lfilter(b / a[0], a / a[0], x)


def time_varying_bp(x: np.ndarray, fc_arr: np.ndarray, q: float = 3.0) -> np.ndarray:
    """Fast block-based time-varying bandpass (smooth crossfaded blocks)."""
    n = len(x)
    out = np.zeros(n, dtype=np.float64)
    block = 256
    zi = np.zeros(2, dtype=np.float64)
    for start in range(0, n, block):
        end = min(n, start + block)
        fc = float(np.clip(fc_arr[min(start + block // 2, n - 1)], 40.0, SR * 0.45))
        w0 = 2.0 * math.pi * fc / SR
        alpha = math.sin(w0) / (2.0 * max(q, 0.3))
        b = np.array([alpha, 0.0, -alpha], dtype=np.float64)
        a = np.array([1.0 + alpha, -2.0 * math.cos(w0), 1.0 - alpha], dtype=np.float64)
        b /= a[0]
        a /= a[0]
        y, zi = lfilter(b, a, x[start:end], zi=zi)
        out[start:end] = y
    return out


def soft_saturate(x: np.ndarray, drive_db: float) -> np.ndarray:
    if drive_db <= 0.01:
        return x
    g = 10.0 ** (drive_db / 20.0)
    # Asymmetric tube/exhaust warmth + symmetric clip
    y = np.tanh(g * x + 0.08 * (g * x) ** 2 / (1.0 + np.abs(g * x)))
    return y / max(np.tanh(g), 1e-4)


def compress(x: np.ndarray, threshold_db: float = -14.0, ratio: float = 3.0, attack_ms: float = 3.0, release_ms: float = 65.0) -> np.ndarray:
    """Simple RMS-smoothed feed-forward compressor (works on 1D or 2D (ch, n))."""
    mono = np.abs(x) if x.ndim == 1 else np.max(np.abs(x), axis=0)
    att = math.exp(-1.0 / max(1.0, attack_ms * 0.001 * SR))
    rel = math.exp(-1.0 / max(1.0, release_ms * 0.001 * SR))
    # Block-level envelope for speed
    blk = 64
    n = len(mono)
    nb = (n + blk - 1) // blk
    env = np.empty(nb, dtype=np.float64)
    cur = 0.0
    att_b = att ** blk
    rel_b = rel ** blk
    for i in range(nb):
        pk = float(np.max(mono[i * blk : min(n, (i + 1) * blk)]))
        c = att_b if pk > cur else rel_b
        cur = c * cur + (1.0 - c) * pk
        env[i] = cur
    env_full = np.repeat(env, blk)[:n]
    db = 20.0 * np.log10(env_full + 1e-9)
    over = np.maximum(0.0, db - threshold_db)
    gain_db = -over * (1.0 - 1.0 / ratio)
    gain = 10.0 ** (gain_db / 20.0)
    return x * gain if x.ndim == 1 else x * gain[None, :]


def short_reverb(x: np.ndarray, decay_s: float = 0.28, mix: float = 0.16, rng: np.random.Generator | None = None) -> np.ndarray:
    """Lightweight velvet-ish noise IR convolution reverb (mono or stereo)."""
    if rng is None:
        rng = np.random.default_rng(999)
    ir_n = int(decay_s * SR)
    t = np.arange(ir_n, dtype=np.float64) / SR
    ir = rng.standard_normal(ir_n) * np.exp(-t / max(0.04, decay_s * 0.26))
    ir = butter_lp(ir, 5200.0, order=2)
    ir = butter_hp(ir, 110.0, order=2)
    ir /= np.sqrt(np.sum(ir ** 2)) + 1e-9
    if x.ndim == 1:
        wet = fftconvolve(x, ir)[: len(x)]
        return x * (1.0 - mix) + wet * mix
    out = np.empty_like(x)
    for ch in range(x.shape[0]):
        ir_c = rng.standard_normal(ir_n) * np.exp(-t / max(0.04, decay_s * 0.26))
        ir_c = butter_hp(butter_lp(ir_c, 5200.0, 2), 110.0, 2)
        ir_c /= np.sqrt(np.sum(ir_c ** 2)) + 1e-9
        wet = fftconvolve(x[ch], ir_c)[: x.shape[1]]
        out[ch] = x[ch] * (1.0 - mix) + wet * mix
    return out


def crossfade_loop(x: np.ndarray, loop_len: int, fade: int) -> np.ndarray:
    """Equal-power crossfade of x[loop_len:loop_len+fade] into x[:fade] for click-free loops."""
    if x.ndim == 1:
        out = x[:loop_len].copy()
        head = x[:fade]
        tail = x[loop_len : loop_len + fade]
        ang = np.linspace(0.0, math.pi * 0.5, fade)
        out[:fade] = head * np.sin(ang) + tail * np.cos(ang)
        return out
    out = x[:, :loop_len].copy()
    head = x[:, :fade]
    tail = x[:, loop_len : loop_len + fade]
    ang = np.linspace(0.0, math.pi * 0.5, fade)[None, :]
    out[:, :fade] = head * np.sin(ang) + tail * np.cos(ang)
    return out


def pan_stereo(mono: np.ndarray, pan_arr: np.ndarray | float) -> np.ndarray:
    """Constant-power stereo pan, pan in [-1, 1]."""
    p = np.clip(pan_arr, -1.0, 1.0)
    a = (p + 1.0) * math.pi * 0.25
    return np.vstack([mono * np.cos(a), mono * np.sin(a)])


def norm_rms(x: np.ndarray, target_rms_db: float = -16.5, ceiling_db: float = -1.2) -> np.ndarray:
    x = np.asarray(x, dtype=np.float64)
    x = x - np.mean(x) if x.ndim == 1 else x - np.mean(x, axis=1, keepdims=True)
    rms = float(np.sqrt(np.mean(x ** 2))) + 1e-9
    x = x * (10.0 ** (target_rms_db / 20.0) / rms)
    c = 10.0 ** (ceiling_db / 20.0)
    return c * np.tanh(x / c)


def norm_peak(x: np.ndarray, peak_db: float = -1.5) -> np.ndarray:
    x = np.asarray(x, dtype=np.float64)
    x = x - np.mean(x) if x.ndim == 1 else x - np.mean(x, axis=1, keepdims=True)
    pk = float(np.max(np.abs(x))) + 1e-9
    return x * (10.0 ** (peak_db / 20.0) / pk)


def write_wav(x: np.ndarray, path: Path) -> None:
    """Write mono (n,) or stereo (2, n) float array to 44.1 kHz 16-bit PCM WAV."""
    path.parent.mkdir(parents=True, exist_ok=True)
    import wave

    arr = np.asarray(x, dtype=np.float64)
    if arr.ndim == 1:
        ch = 1
        pcm = (np.clip(arr, -1.0, 1.0) * 32767.0).astype("<i2")
    else:
        ch = arr.shape[0]
        pcm = (np.clip(arr.T, -1.0, 1.0) * 32767.0).astype("<i2")
    with wave.open(str(path), "wb") as wf:
        wf.setnchannels(ch)
        wf.setsampwidth(2)
        wf.setframerate(SR)
        wf.writeframes(pcm.tobytes())


def convert_to_ogg(wav_path: Path) -> None:
    ogg_path = wav_path.with_suffix(".ogg")
    subprocess.run(
        [
            "ffmpeg", "-loglevel", "error", "-y",
            "-i", str(wav_path),
            "-c:a", "libvorbis", "-q:a", "5",
            str(ogg_path),
        ],
        check=True,
    )


def add_at(buf: np.ndarray, sig: np.ndarray, at_s: float, gain: float = 1.0) -> None:
    i = int(round(at_s * SR))
    if i < 0:
        sig = sig[-i:]
        i = 0
    if i >= len(buf) or len(sig) == 0:
        return
    j = min(len(buf), i + len(sig))
    buf[i:j] += sig[: j - i] * gain


# ---------------------------------------------------------------------------
# 1. Engines (4 types x 5 upgrade levels x 4 RPM layers + pops + rival loops)
# ---------------------------------------------------------------------------

def level_params(li: int) -> dict:
    return {
        "drive_db": [1.0, 3.5, 7.0, 11.5, 16.5][li],
        "lump": [0.00, 0.025, 0.06, 0.12, 0.21][li],
        "noise": [0.08, 0.11, 0.15, 0.20, 0.26][li],
        "gain_db": [-3.0, -1.5, 0.0, 1.0, 2.0][li],
        "rasp_db": [0.0, 1.5, 3.5, 6.0, 8.5][li],
        "mech": [0.06, 0.09, 0.13, 0.18, 0.24][li],
    }


def synth_combustion(cat: str, layer_i: int, li: int, seed_key: str, target_s: float = 2.0, rival_mode: bool = False) -> np.ndarray:
    c = ENGINE_CATS[cat]
    p = level_params(li)
    rng = seed_for(seed_key)
    rpm = c["rpm"][layer_i]
    cyc = SR * 120.0 / rpm  # samples per 4-stroke cycle
    n_cyc = max(6, round(target_s * SR / cyc))
    L = int(round(n_cyc * cyc))
    fade = min(int(0.065 * SR), L // 4)
    ker_len = int(0.075 * SR)
    N = L + fade + ker_len

    cyl = c["cyl"]
    pat = np.array(c["pattern"], dtype=np.float64)
    jit = np.array(c["phase_jit"], dtype=np.float64)
    is_idle = layer_i == 0
    lump = p["lump"] * (2.6 if is_idle else 1.0)

    # Firing impulse train with cyclic cam chop & tiny per-cylinder stochastic variation
    imp = np.zeros(N, dtype=np.float64)
    t_cyc = 0.0
    cyc_idx = 0
    while t_cyc < N - 2:
        # Subtle slow cyclic lope at idle on performance cams
        lope = 1.0 + (0.045 * lump * math.sin(2.0 * math.pi * cyc_idx / max(1, n_cyc / 2)) if is_idle else 0.0)
        for ci in range(cyl):
            pos = t_cyc + (ci / cyl + jit[ci] * (1.0 + lump * 1.4)) * cyc
            pos += rng.normal(0.0, cyc * 0.0018)
            if 0 <= pos < N - 2:
                amp = pat[ci] * lope * (1.0 + rng.normal(0.0, 0.025 + lump * 0.45))
                if is_idle and lump > 0.09 and rng.random() < lump * 0.30:
                    amp *= 0.32  # lumpy cam misfire-like chop
                i0 = int(pos)
                fr = pos - i0
                imp[i0] += amp * (1.0 - fr)
                imp[i0 + 1] += amp * fr
        t_cyc += cyc
        cyc_idx += 1

    # Exhaust manifold + pipe impulse response
    tk = np.arange(ker_len, dtype=np.float64) / SR
    tau = c["tau"] * (1.28 if is_idle else 0.92 if layer_i >= 2 else 1.0)
    ker = np.zeros(ker_len, dtype=np.float64)
    for f, q, g in c["res"]:
        # Slight upward shift under load/high RPM gives lively exhaust singing
        f_eff = f * (1.0 + 0.08 * layer_i / 3.0)
        ker += g * np.exp(-tk * f_eff / max(q, 0.8) * 0.88) * np.sin(2.0 * math.pi * f_eff * tk)
    # Header reflection echo adds realistic tubular/collector resonance
    echo_i = int(c["header_echo_ms"] * 0.001 * SR)
    if 0 < echo_i < ker_len:
        ker[echo_i:] += 0.32 * ker[:-echo_i]
    ker += p["noise"] * rng.standard_normal(ker_len) * np.exp(-tk / (tau * 0.65))
    ker *= np.exp(-tk / (tau * 5.8))

    sig = fftconvolve(imp, ker)[:N]

    # Exact integer-cycle firing-order fundamental + 2nd harmonic body
    t = np.arange(N, dtype=np.float64) / SR
    ff = rpm / 60.0 * cyl / 2.0
    sub = c["sub_gain"] * (0.85 * np.sin(2.0 * math.pi * ff * t) + 0.30 * np.sin(2.0 * math.pi * 2.0 * ff * t + 0.4))
    sub *= 1.0 + 0.28 * np.sin(2.0 * math.pi * (rpm / 120.0) * t)
    sig += sub * (np.std(sig) * 2.0 + 0.1)

    # Intake induction roar + subtle valvetrain mechanical buzz
    raw_nz = rng.standard_normal(N)
    intake = butter_bp(raw_nz, 180.0, 900.0 + 3400.0 * layer_i / 3.0, order=2)
    # Modulate intake with firing pulses for authentic suction feel
    mod = 0.65 + 0.35 * np.sin(2.0 * math.pi * ff * t)
    sig += intake * mod * c["intake"] * (0.22 + 0.65 * layer_i / 3.0) * (np.std(sig) + 0.05)

    mech_nz = butter_bp(rng.standard_normal(N), 2400.0, 6800.0, order=2)
    sig += mech_nz * p["mech"] * (0.15 + 0.35 * layer_i / 3.0) * (np.std(sig) + 0.05)

    sig = butter_hp(sig, c["hp"], order=2)
    lp_cut = c["lp"][li] * (1.0 + 0.35 * layer_i / 3.0)
    if rival_mode:
        # Slightly narrower/warmer so rival cars sit behind the player in the mix
        lp_cut *= 0.72
    sig = butter_lp(sig, lp_cut, order=3)
    sig = sig / (np.max(np.abs(sig)) + 1e-9)
    sig = soft_saturate(sig, p["drive_db"] + 1.8 * layer_i)
    sig = peaking_eq(sig, c["rasp_hz"], p["rasp_db"], q=1.35)
    sig = butter_lp(sig, min(lp_cut * 1.5, 16500.0), order=2)
    sig = compress(sig, threshold_db=-15.0, ratio=3.0, attack_ms=2.5, release_ms=65.0)

    out = crossfade_loop(sig, L, fade)
    layer_gain = [-4.2, -1.5, 0.0, 1.0][layer_i]
    g_db = p["gain_db"] + c["gain_db"] + layer_gain + (-2.5 if rival_mode else 0.0)
    return norm_rms(out, target_rms_db=-17.0 + g_db, ceiling_db=-1.2)


def synth_electric(layer_i: int, li: int, seed_key: str, target_s: float = 2.0, rival_mode: bool = False) -> np.ndarray:
    p = level_params(li)
    rng = seed_for(seed_key)
    rpm = ELECTRIC_RPM[layer_i]
    base = 34.0 + rpm / 60.0 * 1.45  # motor whine fundamental (Hz)
    n_cyc = max(8, round(target_s * base))
    L = int(round(n_cyc / base * SR))
    fade = min(int(0.055 * SR), L // 4)
    N = L + fade
    t = np.arange(N, dtype=np.float64) / SR

    sig = np.zeros(N, dtype=np.float64)
    harmonics = [
        (1.0, 1.00),
        (2.0, 0.42),
        (3.0, 0.28 + 0.09 * li),
        (4.0, 0.14),
        (6.0, 0.08 + 0.04 * li),
        (8.0, 0.04 + 0.03 * li),
    ]
    for h, g in harmonics:
        ph = rng.uniform(0.0, 2.0 * math.pi)
        sig += g * np.sin(2.0 * math.pi * base * h * t + ph)

    # Helical reduction gear whine (exact integer ratio snapped to loop length for seamlessness)
    gear_hz = round(base * 7.25 * (L / SR)) / (L / SR)
    sig += (0.08 + 0.025 * li) * np.sin(2.0 * math.pi * gear_hz * t)

    # PWM inverter carrier tone (high metallic sheen, subtle AM)
    inv_hz = 2900.0 + 550.0 * li - 380.0 * layer_i
    inv_hz = round(inv_hz * (L / SR)) / (L / SR)
    sig += (0.045 + 0.014 * li) * np.sin(2.0 * math.pi * inv_hz * t) * (1.0 + 0.45 * np.sin(2.0 * math.pi * base * t))

    # Smooth futuristic air/bearing rush
    air = butter_bp(rng.standard_normal(N), 240.0, 1200.0 + 1600.0 * layer_i, order=2)
    sig += air * (0.025 + 0.06 * layer_i / 3.0)

    if layer_i == 0:
        sig *= 0.55
    sig = butter_hp(sig, 55.0, order=2)
    lp = (4200.0 + 2400.0 * li) * (0.75 if rival_mode else 1.0)
    sig = butter_lp(sig, lp, order=3)
    if li >= 3:
        sig = soft_saturate(sig, 2.0 + 2.2 * (li - 3))
    sig = compress(sig, threshold_db=-14.0, ratio=2.2)

    out = crossfade_loop(sig, L, fade)
    layer_gain = [-5.0, -2.0, -0.5, 0.5][layer_i]
    g_db = p["gain_db"] - 2.5 + layer_gain + (-2.5 if rival_mode else 0.0)
    return norm_rms(out, target_rms_db=-17.5 + g_db, ceiling_db=-1.2)


def make_decel_pops() -> list[np.ndarray]:
    """3 irregular high-RPM overrun crackle/pop sequences."""
    outs = []
    for v in range(3):
        rng = seed_for(f"decel_pops_{v}")
        dur = 1.05
        n = int(dur * SR)
        x = np.zeros(n, dtype=np.float64)
        cur_t = rng.uniform(0.015, 0.045)
        while cur_t < dur - 0.14:
            amp = rng.uniform(0.45, 1.0) * (1.0 - 0.35 * cur_t / dur)
            pl = int(rng.uniform(0.008, 0.024) * SR)
            tk = np.arange(pl, dtype=np.float64) / SR
            burst = rng.standard_normal(pl) * np.exp(-tk / rng.uniform(0.0022, 0.0055)) * amp
            boom = amp * 0.72 * np.sin(2.0 * math.pi * np.cumsum(np.linspace(rng.uniform(130, 210), 62, pl)) / SR) * np.exp(-tk / 0.010)
            snap = butter_bp(rng.standard_normal(pl), 900.0, 4600.0, 2) * np.exp(-tk / 0.002) * amp * 0.9
            add_at(x, burst * 0.65 + boom + snap, cur_t)
            # Tighter crackles early, spaced out as RPM falls
            cur_t += rng.uniform(0.035, 0.11) * (1.0 + cur_t * 1.1)
        x = butter_hp(x, 55.0, 2)
        x = soft_saturate(x, 10.5)
        x = butter_lp(x, 5200.0, 3)
        x = short_reverb(x, decay_s=0.30, mix=0.18, rng=rng)
        outs.append(norm_peak(x, -1.5))
    return outs


def make_shift_pops() -> list[np.ndarray]:
    """3 punchy exhaust bang/backfire pops for immediately after an upshift."""
    outs = []
    configs = [
        (1, 0.36, 1.0),   # Single crisp cannon bang
        (2, 0.44, 0.68),  # Double pop-pop
        (2, 0.48, 0.85),  # Aggressive anti-lag double crack
    ]
    for v, (count, dur, second_amp) in enumerate(configs):
        rng = seed_for(f"shift_pop_{v}")
        n = int(dur * SR)
        x = np.zeros(n, dtype=np.float64)
        for k in range(count):
            at = 0.006 if k == 0 else rng.uniform(0.075, 0.115)
            amp = 1.0 if k == 0 else second_amp
            pl = int(0.065 * SR)
            tk = np.arange(pl, dtype=np.float64) / SR
            thump = np.sin(2.0 * math.pi * np.cumsum(np.linspace(210.0, 52.0, pl)) / SR) * np.exp(-tk / 0.013)
            crack = butter_bp(rng.standard_normal(pl), 600.0, 5600.0, 2) * np.exp(-tk / 0.0045) * 1.35
            tail = butter_lp(rng.standard_normal(pl), 1600.0, 2) * np.exp(-tk / 0.022) * 0.55
            add_at(x, (thump + crack + tail) * amp, at)
        x = soft_saturate(butter_hp(x, 48.0, 2), 12.0)
        x = butter_lp(x, 5800.0, 3)
        x = short_reverb(x, decay_s=0.34, mix=0.22, rng=rng)
        outs.append(norm_peak(x, -1.2))
    return outs


# ---------------------------------------------------------------------------
# 2. Gears, Turbo, Stututu & Nitrous
# ---------------------------------------------------------------------------

def make_gear_shift(tier: int) -> np.ndarray:
    """tier 1=stock/budget heavy clunk, 2=sport/pro crisp snap, 3=drift_wizard dog-box whip."""
    rng = seed_for(f"shift_{tier}")
    if tier == 1:
        dur = 0.24
        t = time_vec(dur)
        body = np.sin(2.0 * math.pi * np.cumsum(np.linspace(118.0, 58.0, len(t))) / SR) * np.exp(-26.0 * t)
        synchro = butter_bp(rng.standard_normal(len(t)), 550.0, 1900.0, 3) * np.exp(-52.0 * t) * 0.75
        latch = np.zeros_like(t)
        add_at(latch, np.sin(2.0 * math.pi * 240.0 * time_vec(0.06)) * np.exp(-65.0 * time_vec(0.06)), 0.048, 0.55)
        add_at(latch, butter_bp(rng.standard_normal(int(0.05 * SR)), 1200.0, 3400.0, 2) * np.exp(-80.0 * time_vec(0.05)), 0.048, 0.45)
        x = (body + synchro + latch) * env_ar(len(t), 0.002, 0.03)
    elif tier == 2:
        dur = 0.16
        t = time_vec(dur)
        body = np.sin(2.0 * math.pi * np.cumsum(np.linspace(165.0, 72.0, len(t))) / SR) * np.exp(-36.0 * t)
        click = butter_bp(rng.standard_normal(len(t)), 1400.0, 4400.0, 3) * np.exp(-88.0 * t) * 0.9
        snap = np.sin(2.0 * math.pi * 410.0 * t) * np.exp(-75.0 * t) * 0.38
        x = (body + click + snap) * env_ar(len(t), 0.0015, 0.025)
    else:
        dur = 0.12
        t = time_vec(dur)
        whip = np.sin(2.0 * math.pi * np.cumsum(np.linspace(240.0, 90.0, len(t))) / SR) * np.exp(-44.0 * t)
        dog = butter_bp(rng.standard_normal(len(t)), 2200.0, 6800.0, 3) * np.exp(-105.0 * t) * 1.15
        ring = np.sin(2.0 * math.pi * 1120.0 * t) * np.exp(-62.0 * t) * 0.25
        x = (whip + dog + ring) * env_ar(len(t), 0.001, 0.02)
    x = short_reverb(soft_saturate(x, 4.0), decay_s=0.14, mix=0.10, rng=rng)
    return norm_peak(x, -1.8)


def make_turbo_loop() -> np.ndarray:
    """Seamless turbo spool whistle + pressurized intake air rush."""
    rng = seed_for("turbo_loop")
    L = int(1.5 * SR)
    fade = int(0.18 * SR)
    N = L + fade
    t = np.arange(N, dtype=np.float64) / SR
    # Integer cycles for clean whistling sine harmonics
    f1 = 1950.0  # 1950 * 1.5 = 2925 exact cycles
    f2 = 3900.0
    f3 = 5850.0
    whistle = (
        0.72 * np.sin(2.0 * math.pi * f1 * t)
        + 0.22 * np.sin(2.0 * math.pi * f2 * t + 0.5)
        + 0.08 * np.sin(2.0 * math.pi * f3 * t + 1.1)
    )
    # Subtle micro-shimmer (exact 2 Hz cycle over 1.5s -> 3 cycles)
    whistle *= 0.90 + 0.10 * np.sin(2.0 * math.pi * 2.0 * t)
    air = butter_bp(rng.standard_normal(N), 2800.0, 9200.0, 3)
    air = air / (np.max(np.abs(air)) + 1e-9) * 0.42
    sig = whistle * 0.72 + air
    out = crossfade_loop(sig, L, fade)
    return norm_rms(out, target_rms_db=-18.0, ceiling_db=-2.0)


def make_blowoff() -> np.ndarray:
    """Clean classic vented BOV 'psshhh' release."""
    rng = seed_for("blowoff")
    dur = 0.48
    n = int(dur * SR)
    t = time_vec(dur)
    nz = rng.standard_normal(n)
    # Sweeping bandpass whoosh: high initial blast cooling into lower air vent
    fc = 4200.0 * np.exp(-3.2 * t) + 1200.0
    whoosh = time_varying_bp(nz, fc, q=1.4)
    hiss = butter_bp(rng.standard_normal(n), 3200.0, 9800.0, 2) * 0.42
    amp = np.sin(np.minimum(t / 0.018, 1.0) * math.pi * 0.5) * np.exp(-7.2 * t)
    x = (whoosh * 1.4 + hiss) * amp
    x = short_reverb(x, decay_s=0.22, mix=0.14, rng=rng)
    return norm_peak(x, -1.6)


def make_stututu(level_name: str, cfg: dict) -> np.ndarray:
    """Iconic turbo compressor surge / flutter ('stu-tu-tu-tu')."""
    rng = seed_for(f"stututu_{level_name}")
    dur = cfg["dur"]
    n = int(dur * SR)
    t = time_vec(dur)
    x = np.zeros(n, dtype=np.float64)

    pulses = cfg["pulses"]
    spacing = cfg["spacing_s"]
    decay_rate = cfg["pulse_decay"]
    base_f = cfg["base_hz"]
    q_res = cfg["q"]
    metallic = cfg["metallic"]
    boost_hiss = cfg["hiss"]

    # Build rhythmic damped turbine-stall flutter bursts
    cur_t = 0.004
    for i in range(pulses):
        amp = (cfg["amp_fall"] ** i)
        # Spacing opens slightly as compressor wheel slows down
        dt = spacing * (1.0 + 0.095 * i)
        pl = min(int((dt * 1.45) * SR), n - int(cur_t * SR))
        if pl < 64:
            break
        tp = np.arange(pl, dtype=np.float64) / SR
        # Rising chirp at attack then quick drop mimics air slapping compressor blades
        f_center = base_f * (0.94 ** i) * (1.0 + 0.16 * np.exp(-tp / 0.012))
        nz = rng.standard_normal(pl)
        blade_air = time_varying_bp(nz, f_center, q=q_res)
        # Harmonic metallic ring (gives authentic "tu" chirp character)
        chirp = np.sin(2.0 * math.pi * np.cumsum(f_center * 0.92) / SR) * np.exp(-tp * (decay_rate * 0.9))
        chirp2 = np.sin(2.0 * math.pi * np.cumsum(f_center * 1.48) / SR) * np.exp(-tp * (decay_rate * 1.35))
        # Sharp percussive chop envelope
        p_env = np.minimum(1.0, tp / 0.0045) * np.exp(-tp * decay_rate)
        burst = (blade_air * 2.2 + metallic * (0.55 * chirp + 0.25 * chirp2)) * p_env * amp
        add_at(x, burst, cur_t)
        cur_t += dt

    # Continuous pressurized air tail under the flutter
    air_fc = cfg["tail_hz"] * np.exp(-1.9 * t) + 950.0
    air_tail = time_varying_bp(rng.standard_normal(n), air_fc, q=1.1)
    air_env = np.minimum(1.0, t / 0.012) * np.exp(-cfg["tail_decay"] * t)
    x += air_tail * air_env * boost_hiss

    # Optional subtle wastegate crack at t=0 on big turbo builds
    if cfg.get("wastegate", 0.0) > 0:
        wg = butter_bp(rng.standard_normal(int(0.06 * SR)), 1800.0, 6800.0, 2) * np.exp(-time_vec(0.06) * 55.0)
        add_at(x, wg, 0.0, cfg["wastegate"])

    x = butter_hp(x, 220.0, 2)
    x = soft_saturate(x, cfg["drive_db"])
    x = compress(x, threshold_db=-12.0, ratio=2.8, attack_ms=1.5, release_ms=45.0)
    x = short_reverb(x, decay_s=cfg["reverb_s"], mix=cfg["reverb_mix"], rng=rng)
    return norm_peak(x, -1.2)


def make_boost() -> np.ndarray:
    """Nitrous ignition whoosh + low-end thrust bloom."""
    rng = seed_for("boost")
    dur = 0.95
    n = int(dur * SR)
    t = time_vec(dur)
    fc = 450.0 + 5200.0 * (1.0 - np.exp(-t * 5.0))
    rush = time_varying_bp(rng.standard_normal(n), fc, q=1.0)
    sub = np.sin(2.0 * math.pi * np.cumsum(np.linspace(95.0, 260.0, n)) / SR) * np.exp(-3.2 * t)
    whine = np.sin(2.0 * math.pi * np.cumsum(np.linspace(380.0, 1480.0, n)) / SR) * 0.28 * np.exp(-2.6 * t)
    ignite = butter_bp(rng.standard_normal(int(0.18 * SR)), 300.0, 2600.0, 2) * np.exp(-time_vec(0.18) * 18.0) * 1.1
    e = np.minimum(1.0, t / 0.025) * np.exp(-2.1 * t)
    x = (rush * 1.6 + sub * 0.65 + whine) * e
    add_at(x, ignite, 0.0)
    x = soft_saturate(x, 5.5)
    return norm_peak(x, -1.4)


def make_nitro_loop() -> np.ndarray:
    """Seamless high-pressure nitrous burn hiss + rocket sub roar."""
    rng = seed_for("nitro_loop")
    L = int(1.4 * SR)
    fade = int(0.18 * SR)
    N = L + fade
    hiss = butter_bp(rng.standard_normal(N), 2400.0, 11500.0, 2)
    roar = butter_bp(rng.standard_normal(N), 90.0, 520.0, 3) * 1.2
    mid = butter_bp(rng.standard_normal(N), 600.0, 2200.0, 2) * 0.45
    sig = hiss * 0.65 + roar + mid
    out = crossfade_loop(sig, L, fade)
    return norm_rms(out, target_rms_db=-16.5, ceiling_db=-1.6)


def make_nitro_empty() -> np.ndarray:
    """Dry double solenoid click when nitrous tank is empty."""
    rng = seed_for("nitro_empty")
    dur = 0.20
    n = int(dur * SR)
    x = np.zeros(n, dtype=np.float64)
    for at, amp in ((0.0, 1.0), (0.068, 0.72)):
        pl = int(0.035 * SR)
        tk = np.arange(pl, dtype=np.float64) / SR
        clk = (
            np.sin(2.0 * math.pi * 1680.0 * tk) * np.exp(-115.0 * tk)
            + 0.55 * np.sin(2.0 * math.pi * 510.0 * tk) * np.exp(-85.0 * tk)
            + 0.45 * butter_bp(rng.standard_normal(pl), 1800.0, 5500.0, 2) * np.exp(-140.0 * tk)
        )
        add_at(x, clk, at, amp)
    return norm_peak(x, -2.5)


# ---------------------------------------------------------------------------
# 3. Driving & Surfaces
# ---------------------------------------------------------------------------

def make_skid_loop() -> np.ndarray:
    """Multi-resonance rubber tire squeal with asphalt grain modulation."""
    rng = seed_for("skid_loop")
    L = int(1.6 * SR)
    fade = int(0.18 * SR)
    N = L + fade
    t = np.arange(N, dtype=np.float64) / SR
    nz = rng.standard_normal(N)
    # 3 slip-stick resonant rubber bands shifting gently for realism
    m1 = time_varying_bp(nz, 1480.0 + 95.0 * np.sin(2.0 * math.pi * 1.25 * t), q=9.0)
    m2 = time_varying_bp(rng.standard_normal(N), 2320.0 + 130.0 * np.sin(2.0 * math.pi * 2.5 * t + 1.0), q=11.0)
    m3 = time_varying_bp(rng.standard_normal(N), 3420.0 + 170.0 * np.cos(2.0 * math.pi * 1.875 * t), q=10.0)
    scrub = butter_bp(rng.standard_normal(N), 600.0, 5200.0, 2) * 0.28
    # Pavement grain wobble (integer cycles in 1.6 s)
    wob = 0.82 + 0.18 * np.sin(2.0 * math.pi * 10.0 * t)
    sig = (m1 * 0.95 + m2 * 0.85 + m3 * 0.55 + scrub) * wob
    sig = soft_saturate(sig, 3.0)
    out = crossfade_loop(sig, L, fade)
    return norm_rms(out, target_rms_db=-16.5, ceiling_db=-1.5)


def make_wind_loop() -> np.ndarray:
    """Wide stereo aerodynamic wind rush loop."""
    rng = seed_for("wind_loop")
    L = int(3.0 * SR)
    fade = int(0.35 * SR)
    N = L + fade
    t = np.arange(N, dtype=np.float64) / SR
    chans = []
    for ch in range(2):
        low = butter_bp(rng.standard_normal(N), 95.0, 480.0, 2) * (0.85 + 0.15 * np.sin(2.0 * math.pi * (0.333 * (ch + 1)) * t))
        mid = butter_bp(rng.standard_normal(N), 480.0, 1900.0, 2) * 0.55
        air = butter_bp(rng.standard_normal(N), 1900.0, 5500.0, 2) * 0.22
        chans.append(low + mid + air)
    stereo = np.vstack(chans)
    out = crossfade_loop(stereo, L, fade)
    return norm_rms(out, target_rms_db=-19.0, ceiling_db=-2.0)


def make_gutter() -> np.ndarray:
    """Wheels dropping into concrete drainage gutter + scraping rumble."""
    rng = seed_for("gutter")
    dur = 0.62
    n = int(dur * SR)
    t = time_vec(dur)
    drop = np.sin(2.0 * math.pi * np.cumsum(np.linspace(145.0, 52.0, n)) / SR) * np.exp(-19.0 * t)
    rim = butter_bp(rng.standard_normal(n), 420.0, 1800.0, 2) * np.exp(-26.0 * t) * 0.65
    scrape = butter_bp(rng.standard_normal(n), 1400.0, 6200.0, 2) * env_ar(n, 0.025, 0.26)
    scrape *= 0.72 + 0.28 * np.sin(2.0 * math.pi * 43.0 * t)
    rumble = butter_lp(rng.standard_normal(n), 280.0, 3) * env_ar(n, 0.02, 0.28) * 0.9
    x = drop * 0.95 + rim + scrape * 0.75 + rumble
    return norm_peak(soft_saturate(x, 4.0), -1.6)


def make_passby(kind: str) -> np.ndarray:
    """Stereo Doppler whoosh when passing close to roadside objects or vehicles."""
    rng = seed_for(f"passby_{kind}")
    if kind == "object":
        dur = 0.58
        t = time_vec(dur)
        tc = 0.24
        width = 0.065
        dist_gain = 1.0 / (1.0 + ((t - tc) / width) ** 2)
        pan_pos = np.tanh((t - tc) / 0.08) * 0.88
        fc = 2600.0 * np.exp(-3.5 * np.maximum(t - tc, 0.0)) * (0.45 + 0.55 * dist_gain) + 420.0
        nz = time_varying_bp(rng.standard_normal(len(t)), fc, q=1.15)
        body = butter_bp(rng.standard_normal(len(t)), 140.0, 520.0, 2) * 0.55
        mono = (nz * 1.4 + body) * dist_gain * env_ar(len(t), 0.02, 0.08)
    else:
        dur = 1.15
        t = time_vec(dur)
        tc = 0.50
        width = 0.14
        dist_gain = 1.0 / (1.0 + ((t - tc) / width) ** 2)
        pan_pos = np.tanh((t - tc) / 0.16) * 0.92
        fc = 1900.0 * np.exp(-2.1 * np.maximum(t - tc, 0.0)) * (0.42 + 0.58 * dist_gain) + 260.0
        air = time_varying_bp(rng.standard_normal(len(t)), fc, q=1.0)
        # Subtle passing Doppler hum of an oncoming vehicle
        f_hum = 148.0 * (1.0 - 0.30 * np.tanh((t - tc) / 0.14))
        hum = (np.sin(2.0 * math.pi * np.cumsum(f_hum) / SR) * 0.4 + np.sin(2.0 * math.pi * np.cumsum(2.0 * f_hum) / SR) * 0.2) * 0.32
        tire = butter_bp(rng.standard_normal(len(t)), 350.0, 1500.0, 2) * 0.65
        mono = (air * 1.3 + tire + hum) * dist_gain * env_ar(len(t), 0.04, 0.14)
    stereo = pan_stereo(mono, pan_pos)
    return norm_peak(stereo, -1.6)


def make_surface_loop(surface: str) -> np.ndarray:
    """Seamless stereo surface driving loops: wet, gravel, dirt, grass."""
    rng = seed_for(f"surface_{surface}")
    L = int(2.2 * SR)
    fade = int(0.24 * SR)
    N = L + fade
    chans = []
    for ch in range(2):
        if surface == "wet":
            sizzle = butter_bp(rng.standard_normal(N), 2200.0, 10500.0, 2) * 0.85
            spray = butter_bp(rng.standard_normal(N), 650.0, 2800.0, 2) * 0.65
            hum = butter_lp(rng.standard_normal(N), 240.0, 2) * 0.35
            sig = sizzle + spray + hum
            # Micro water-droplet pops hitting wheel well
            for _ in range(95):
                at = rng.uniform(0.0, N / SR - 0.02)
                pl = int(rng.uniform(0.004, 0.012) * SR)
                tp = np.arange(pl) / SR
                drop = butter_bp(rng.standard_normal(pl), 1800.0, 7500.0, 2) * np.exp(-tp * 260.0)
                add_at(sig, drop, at, rng.uniform(0.2, 0.7))
        elif surface == "gravel":
            sig = butter_lp(rng.standard_normal(N), 380.0, 2) * 0.55
            sig += butter_bp(rng.standard_normal(N), 700.0, 3200.0, 2) * 0.35
            # Dense stochastic pebble strikes & crunches
            for _ in range(380):
                at = rng.uniform(0.0, N / SR - 0.03)
                pl = int(rng.uniform(0.005, 0.024) * SR)
                tp = np.arange(pl) / SR
                f_lo = rng.uniform(700.0, 3200.0)
                peb = butter_bp(rng.standard_normal(pl), f_lo, f_lo * 2.2, 2) * np.exp(-tp / rng.uniform(0.002, 0.007))
                add_at(sig, peb, at, rng.uniform(0.25, 1.05))
        elif surface == "dirt":
            rumble = butter_lp(rng.standard_normal(N), 300.0, 3) * 0.95
            grit = butter_bp(rng.standard_normal(N), 480.0, 2600.0, 2) * 0.58
            sig = rumble + grit
            for _ in range(180):
                at = rng.uniform(0.0, N / SR - 0.03)
                pl = int(rng.uniform(0.008, 0.028) * SR)
                tp = np.arange(pl) / SR
                clod = butter_bp(rng.standard_normal(pl), 300.0, 1400.0, 2) * np.exp(-tp / 0.008)
                add_at(sig, clod, at, rng.uniform(0.18, 0.6))
        else:  # grass
            swish = butter_bp(rng.standard_normal(N), 1800.0, 7200.0, 2) * 0.55
            cushion = butter_lp(rng.standard_normal(N), 260.0, 2) * 0.72
            t = np.arange(N) / SR
            sway = 0.78 + 0.22 * np.sin(2.0 * math.pi * 2.27 * t + ch * 1.4)
            sig = (swish * sway + cushion)
            for _ in range(90):
                at = rng.uniform(0.0, N / SR - 0.04)
                pl = int(rng.uniform(0.015, 0.04) * SR)
                tp = np.arange(pl) / SR
                blade = butter_bp(rng.standard_normal(pl), 2500.0, 8200.0, 2) * np.sin(np.pi * tp / tp[-1])
                add_at(sig, blade, at, rng.uniform(0.15, 0.4))
        chans.append(sig)
    stereo = np.vstack(chans)
    out = crossfade_loop(stereo, L, fade)
    return norm_rms(out, target_rms_db=-18.5, ceiling_db=-2.0)


# ---------------------------------------------------------------------------
# 4. Hits and Objects
# ---------------------------------------------------------------------------

def make_hits() -> dict[str, np.ndarray]:
    out = {}

    # Wall hit: concrete sub thud + crumpled panel + debris burst
    rng = seed_for("wall_hit")
    dur = 0.45
    t = time_vec(dur)
    thud = np.sin(2.0 * math.pi * np.cumsum(np.linspace(155.0, 42.0, len(t))) / SR) * np.exp(-13.5 * t)
    crunch = butter_bp(rng.standard_normal(len(t)), 300.0, 4800.0, 2) * np.exp(-18.0 * t) * 0.9
    rattle = butter_bp(rng.standard_normal(len(t)), 1400.0, 6200.0, 2) * np.exp(-9.5 * t) * 0.35
    x = soft_saturate((thud * 1.2 + crunch + rattle) * env_ar(len(t), 0.001, 0.09), 6.0)
    out["wall_hit"] = norm_peak(short_reverb(x, 0.25, 0.14, rng), -1.2)

    # Metal clang: inharmonic steel guardrail modes + impact tick
    rng = seed_for("metal_clang")
    dur = 0.72
    t = time_vec(dur)
    modes = [(388, 6.2, 1.0), (912, 7.8, 0.72), (1540, 10.5, 0.52), (2390, 14.0, 0.36), (3480, 19.0, 0.22)]
    x = sum(a * np.sin(2.0 * math.pi * f * t + rng.uniform(0, 6.28)) * np.exp(-d * t) for f, d, a in modes)
    hit = butter_bp(rng.standard_normal(len(t)), 900.0, 6000.0, 2) * np.exp(-55.0 * t) * 0.9
    out["metal_clang"] = norm_peak(short_reverb((x + hit) * env_ar(len(t), 0.001, 0.08), 0.32, 0.16, rng), -1.4)

    # Knock: hollow plastic cone / sign post / wooden bollard
    rng = seed_for("knock")
    dur = 0.22
    t = time_vec(dur)
    x = (
        np.sin(2.0 * math.pi * 175.0 * t) * np.exp(-24.0 * t)
        + 0.65 * np.sin(2.0 * math.pi * 315.0 * t) * np.exp(-32.0 * t)
        + 0.35 * np.sin(2.0 * math.pi * 620.0 * t) * np.exp(-46.0 * t)
        + butter_bp(rng.standard_normal(len(t)), 500.0, 2600.0, 2) * np.exp(-45.0 * t) * 0.7
    )
    out["knock"] = norm_peak(x * env_ar(len(t), 0.001, 0.03), -1.8)

    # Wood crack: layered snapping splinters + low hollow punch
    rng = seed_for("wood_crack")
    dur = 0.38
    t = time_vec(dur)
    x = np.sin(2.0 * math.pi * np.cumsum(np.linspace(165.0, 68.0, len(t))) / SR) * np.exp(-16.0 * t) * 0.65
    for at, amp, lo, hi in ((0.0, 1.0, 600, 4800), (0.038, 0.7, 900, 5600), (0.095, 0.55, 700, 4200), (0.14, 0.35, 1100, 6200)):
        pl = int(0.08 * SR)
        tp = np.arange(pl) / SR
        crack = butter_bp(rng.standard_normal(pl), lo, hi, 2) * np.exp(-tp * 52.0) * amp
        add_at(x, crack, at)
    out["wood_crack"] = norm_peak(soft_saturate(x, 4.0), -1.4)

    # Bush rustle: organic leaf brush-through
    rng = seed_for("rustle")
    dur = 0.36
    t = time_vec(dur)
    sw = np.sin(math.pi * np.minimum(t / dur, 1.0)) ** 0.8
    x = butter_bp(rng.standard_normal(len(t)), 2200.0, 8800.0, 2) * sw * (0.72 + 0.28 * np.sin(2.0 * math.pi * 29.0 * t))
    for _ in range(28):
        at = rng.uniform(0.01, dur - 0.05)
        pl = int(rng.uniform(0.012, 0.032) * SR)
        tp = np.arange(pl) / SR
        leaf = butter_bp(rng.standard_normal(pl), 3000.0, 9600.0, 2) * np.sin(math.pi * tp / tp[-1])
        add_at(x, leaf, at, rng.uniform(0.25, 0.75))
    out["rustle"] = norm_peak(x, -2.5)

    # Water spray / puddle splash
    rng = seed_for("water")
    dur = 0.95
    t = time_vec(dur)
    splash = butter_bp(rng.standard_normal(len(t)), 850.0, 7200.0, 2) * (np.minimum(1.0, t / 0.04) * np.exp(-3.4 * t))
    body = butter_lp(rng.standard_normal(len(t)), 850.0, 3) * (np.minimum(1.0, t / 0.03) * np.exp(-4.6 * t)) * 0.9
    plop = np.sin(2.0 * math.pi * np.cumsum(np.linspace(220.0, 90.0, len(t))) / SR) * np.exp(-15.0 * t) * 0.35
    out["water"] = norm_peak(splash + body + plop, -1.8)

    return out


# ---------------------------------------------------------------------------
# 5. Other & Currently Missing Sounds
# ---------------------------------------------------------------------------

def make_siren_loop(style: str = "wail") -> np.ndarray:
    """Police siren seamless loop ('wail' slow sweep or 'yelp' fast pursuit sweep)."""
    rng = seed_for(f"siren_{style}")
    if style == "wail":
        dur = 4.0
        t = time_vec(dur)
        f = 680.0 + 490.0 * (0.5 - 0.5 * np.cos(2.0 * math.pi * t / dur))
    else:
        dur = 1.6
        t = time_vec(dur)
        # 4 crisp yelp cycles in 1.6 s
        f = 640.0 + 620.0 * (0.5 - 0.5 * np.cos(2.0 * math.pi * 4.0 * t / dur))
    ph = 2.0 * math.pi * np.cumsum(f) / SR
    # Slightly brassy electronic horn harmonics (authentic police PA speaker feel)
    sig = 0.78 * np.sin(ph) + 0.32 * np.sin(2.0 * ph) + 0.16 * np.sin(3.0 * ph) + 0.08 * np.sin(4.0 * ph)
    sig = butter_bp(soft_saturate(sig, 5.0), 420.0, 3800.0, 2)
    sig = short_reverb(sig, decay_s=0.18, mix=0.10, rng=rng)
    # Seamless by exact integer sweep cycles
    return norm_rms(sig, target_rms_db=-17.5, ceiling_db=-1.8)


def make_spike_hit() -> np.ndarray:
    """Metallic spike strip clatter + explosive tire puncture pop + deflating flap."""
    rng = seed_for("spike_hit")
    dur = 1.35
    n = int(dur * SR)
    x = np.zeros(n, dtype=np.float64)
    # Metallic scrape/clink as spikes rake across rubber
    for at, f in ((0.0, 2600.0), (0.018, 3400.0), (0.042, 2900.0), (0.075, 3800.0)):
        pl = int(0.06 * SR)
        tp = np.arange(pl) / SR
        ping = (np.sin(2.0 * math.pi * f * tp) + 0.5 * np.sin(2.0 * math.pi * f * 1.47 * tp)) * np.exp(-tp * 62.0)
        add_at(x, ping, at, 0.45)
    # Violent tire blowout bang
    bp = int(0.14 * SR)
    tb = np.arange(bp) / SR
    bang = np.sin(2.0 * math.pi * np.cumsum(np.linspace(180.0, 48.0, bp)) / SR) * np.exp(-tb * 28.0) * 1.3
    tear = butter_bp(rng.standard_normal(bp), 800.0, 6800.0, 2) * np.exp(-tb * 22.0) * 1.4
    add_at(x, bang + tear, 0.025)
    # Pressurized air escaping hiss
    t = time_vec(dur)
    hiss = butter_bp(rng.standard_normal(n), 2200.0, 9200.0, 2) * np.exp(-2.8 * np.maximum(t - 0.04, 0.0)) * (t >= 0.04) * 0.72
    x += hiss
    # Rhythmic flat-tire rubber flap/thump slowing slightly
    at = 0.16
    dt = 0.14
    while at < dur - 0.1:
        pl = int(0.06 * SR)
        tp = np.arange(pl) / SR
        flap = np.sin(2.0 * math.pi * 88.0 * tp) * np.exp(-tp * 45.0) * 0.65
        flap += butter_bp(rng.standard_normal(pl), 260.0, 1200.0, 2) * np.exp(-tp * 50.0) * 0.4
        add_at(x, flap, at, max(0.3, 1.0 - at / dur))
        at += dt
        dt *= 1.06
    return norm_peak(soft_saturate(x, 6.0), -1.2)


def make_traffic_engine(kind: str) -> np.ndarray:
    """Muted background traffic loops: passenger car (4-cyl) or diesel truck."""
    rng = seed_for(f"traffic_{kind}")
    if kind == "car":
        rpm = 2100.0
        cyl = 4
        cyc = SR * 120.0 / rpm
        n_cyc = max(10, round(2.0 * SR / cyc))
        L = int(round(n_cyc * cyc))
        fade = int(0.08 * SR)
        N = L + fade + int(0.05 * SR)
        t = np.arange(N) / SR
        ff = rpm / 60.0 * cyl / 2.0
        sig = (
            0.75 * np.sin(2.0 * math.pi * ff * t)
            + 0.35 * np.sin(2.0 * math.pi * 2.0 * ff * t + 0.3)
            + 0.18 * np.sin(2.0 * math.pi * 3.0 * ff * t + 0.7)
            + 0.22 * butter_bp(rng.standard_normal(N), 180.0, 950.0, 2)
        )
        sig = butter_lp(butter_hp(sig, 55.0, 2), 950.0, 3)
    else:
        # Deep chugging diesel truck (6-cyl low RPM + turbo hum + injector rattle)
        rpm = 1350.0
        cyl = 6
        cyc = SR * 120.0 / rpm
        n_cyc = max(8, round(2.2 * SR / cyc))
        L = int(round(n_cyc * cyc))
        fade = int(0.09 * SR)
        N = L + fade + int(0.06 * SR)
        imp = np.zeros(N)
        tc = 0.0
        pat = [1.0, 0.88, 0.94, 0.85, 0.98, 0.90]
        while tc < N - 2:
            for ci in range(cyl):
                pos = tc + ci * cyc / cyl + rng.normal(0, cyc * 0.002)
                if 0 <= pos < N - 2:
                    i0 = int(pos)
                    imp[i0] += pat[ci]
            tc += cyc
        kl = int(0.06 * SR)
        tk = np.arange(kl) / SR
        ker = (
            1.2 * np.exp(-tk * 38.0) * np.sin(2.0 * math.pi * 76.0 * tk)
            + 0.65 * np.exp(-tk * 85.0) * np.sin(2.0 * math.pi * 165.0 * tk)
            + 0.32 * rng.standard_normal(kl) * np.exp(-tk * 160.0)
        )
        sig = fftconvolve(imp, ker)[:N]
        # Subtle diesel turbo whistle bed
        t = np.arange(N) / SR
        sig += 0.06 * np.sin(2.0 * math.pi * 1220.0 * t)
        sig = butter_lp(butter_hp(sig, 32.0, 2), 1450.0, 3)
        sig = soft_saturate(sig, 4.5)
    out = crossfade_loop(sig, L, fade)
    return norm_rms(out, target_rms_db=-19.0, ceiling_db=-2.0)


def make_horn(kind: str) -> np.ndarray:
    """Two distinct horns: dual-tone car horn, booming truck air horn."""
    rng = seed_for(f"horn_{kind}")
    if kind == "car":
        dur = 0.62
        t = time_vec(dur)
        # Classic F4 / A4 dual-tone passenger car horn (slightly detuned for authenticity)
        sig = np.zeros_like(t)
        for f in (349.23, 440.0):
            ph = 2.0 * math.pi * f * t
            sig += 0.7 * np.sin(ph) + 0.45 * np.sin(2.0 * ph) + 0.30 * np.sin(3.0 * ph) + 0.16 * np.sin(4.0 * ph)
        sig = butter_bp(soft_saturate(sig, 5.5), 250.0, 2900.0, 2)
        env = env_ar(len(t), 0.018, 0.065)
        x = sig * env
    else:
        dur = 1.25
        t = time_vec(dur)
        # Deep roaring semi-truck air horn chord (C3 / E3 / G3 + slight brassy dissonance)
        sig = np.zeros_like(t)
        for f in (130.8, 164.8, 196.0, 198.5):
            ph = 2.0 * math.pi * f * t
            saw = 2.0 * ((f * t) % 1.0) - 1.0
            sig += 0.65 * np.sin(ph) + 0.35 * saw
        air = butter_bp(rng.standard_normal(len(t)), 250.0, 1800.0, 2) * 0.18
        sig = butter_bp(soft_saturate(sig + air, 7.5), 110.0, 2100.0, 2)
        env = env_ar(len(t), 0.055, 0.22)
        x = sig * env
    x = short_reverb(x, decay_s=0.28, mix=0.18, rng=rng)
    return norm_peak(x, -1.5)


def make_countdown() -> dict[str, np.ndarray]:
    """3-2-1 race countdown tick and GO launch tone."""
    out = {}
    t = time_vec(0.26)
    tick = (
        np.sin(2.0 * math.pi * 587.33 * t) * 0.85
        + 0.35 * np.sin(2.0 * math.pi * 1174.66 * t)
        + 0.12 * np.sin(2.0 * math.pi * 1761.99 * t)
    ) * np.exp(-9.5 * t) * env_ar(len(t), 0.004, 0.03)
    out["countdown_tick"] = norm_peak(tick, -2.0)

    tg = time_vec(0.68)
    go = (
        np.sin(2.0 * math.pi * 1174.66 * tg) * 0.85
        + 0.45 * np.sin(2.0 * math.pi * 1760.0 * tg)
        + 0.30 * np.sin(2.0 * math.pi * 2349.32 * tg)
    ) * np.exp(-4.0 * tg) * env_ar(len(tg), 0.004, 0.12)
    punch = np.sin(2.0 * math.pi * np.cumsum(np.linspace(260.0, 80.0, len(tg))) / SR) * np.exp(-16.0 * tg) * 0.35
    out["countdown_go"] = norm_peak(short_reverb(go + punch, 0.28, 0.18), -1.4)
    return out


def make_rain_loop() -> np.ndarray:
    """Wide stereo rain ambience loop with layered drizzle, sheet wash, and droplets."""
    rng = seed_for("rain_loop")
    L = int(4.0 * SR)
    fade = int(0.45 * SR)
    N = L + fade
    chans = []
    for _ in range(2):
        sheet = butter_bp(rng.standard_normal(N), 900.0, 8800.0, 2) * 0.55
        roof = butter_bp(rng.standard_normal(N), 180.0, 950.0, 2) * 0.38
        mist = butter_bp(rng.standard_normal(N), 4200.0, 14000.0, 2) * 0.26
        sig = sheet + roof + mist
        for _ in range(340):
            at = rng.uniform(0.0, N / SR - 0.025)
            pl = int(rng.uniform(0.004, 0.015) * SR)
            tp = np.arange(pl) / SR
            f_lo = rng.uniform(1600.0, 6200.0)
            drop = butter_bp(rng.standard_normal(pl), f_lo, min(14000.0, f_lo * 2.0), 2) * np.exp(-tp / rng.uniform(0.0015, 0.0045))
            add_at(sig, drop, at, rng.uniform(0.18, 0.65))
        chans.append(sig)
    out = crossfade_loop(np.vstack(chans), L, fade)
    return norm_rms(out, target_rms_db=-19.5, ceiling_db=-2.0)


def make_results_stingers() -> dict[str, np.ndarray]:
    """Triumphant racing win fanfare & somber defeat stinger."""
    out = {}

    # WIN: C5-E5-G5-C6 bright synth brass arpeggio + sustained major chord shimmer
    rng = seed_for("results_win")
    dur = 2.4
    n = int(dur * SR)
    x = np.zeros(n, dtype=np.float64)
    notes = [(0.0, 523.25, 0.32), (0.11, 659.25, 0.32), (0.22, 783.99, 0.35), (0.34, 1046.50, 1.85)]
    for at, f, nd in notes:
        tn = time_vec(nd)
        w = (0.65 * np.sin(2.0 * math.pi * f * tn) + 0.30 * np.sin(2.0 * math.pi * 2.0 * f * tn) + 0.14 * np.sin(2.0 * math.pi * 3.0 * f * tn))
        w += 0.18 * (2.0 * ((f * 1.003 * tn) % 1.0) - 1.0)
        w = butter_lp(w, 4200.0, 2) * env_ar(len(tn), 0.012, 0.35) * np.exp(-1.55 * tn)
        add_at(x, w, at, 0.85)
    # Warm octave chord pad tail
    for f in (261.63, 329.63, 392.00, 659.25):
        tp = time_vec(1.85)
        pad = np.sin(2.0 * math.pi * f * tp) * env_ar(len(tp), 0.04, 0.65) * np.exp(-1.3 * tp)
        add_at(x, pad, 0.34, 0.28)
    win_st = pan_stereo(x, 0.0)
    win_st = short_reverb(win_st, decay_s=0.65, mix=0.28, rng=rng)
    out["results_win"] = norm_peak(win_st, -1.6)

    # LOSE: Descending minor cadence (A3 -> F3 -> D3) low warm synth
    rng = seed_for("results_lose")
    dur = 2.0
    n = int(dur * SR)
    x = np.zeros(n, dtype=np.float64)
    lose_notes = [(0.0, 220.0, 0.48), (0.28, 174.61, 0.50), (0.58, 146.83, 1.35)]
    for at, f, nd in lose_notes:
        tn = time_vec(nd)
        w = (
            0.70 * np.sin(2.0 * math.pi * f * tn)
            + 0.32 * np.sin(2.0 * math.pi * 2.0 * f * tn)
            + 0.20 * (2.0 * ((f * 0.997 * tn) % 1.0) - 1.0)
        )
        w = butter_lp(w, 1600.0, 2) * env_ar(len(tn), 0.025, 0.45) * np.exp(-1.6 * tn)
        add_at(x, w, at, 0.85)
    lose_st = short_reverb(pan_stereo(x, 0.0), decay_s=0.55, mix=0.26, rng=rng)
    out["results_lose"] = norm_peak(lose_st, -2.0)

    return out


# ---------------------------------------------------------------------------
# Main Generation Pipeline
# ---------------------------------------------------------------------------

def main() -> None:
    parser = argparse.ArgumentParser(description="Generate DRIFTLINE gemini_sounds pack.")
    parser.add_argument("--ogg", action="store_true", help="Also export .ogg files for engines (requires ffmpeg).")
    args = parser.parse_args()

    use_ogg = args.ogg and shutil.which("ffmpeg") is not None
    if args.ogg and not use_ogg:
        print("Note: ffmpeg not found on PATH; exporting WAV only.")

    print(f"Generating DRIFTLINE sound pack into: {OUT}")
    count = 0

    # 1. Engines (80 layers)
    eng_root = OUT / "engines"
    meta = {
        "sample_rate": SR,
        "format": "wav" if not use_ogg else "wav+ogg",
        "layers": LAYERS,
        "levels": LEVELS,
        "categories": {cat: {"layer_rpm": ENGINE_CATS[cat]["rpm"]} for cat in ENGINE_CATS},
    }
    meta["categories"]["electric"] = {"layer_rpm": ELECTRIC_RPM}

    for cat in list(ENGINE_CATS.keys()) + ["electric"]:
        for li, lv in enumerate(LEVELS):
            d = eng_root / cat / lv
            for layer_i, layer in enumerate(LAYERS):
                key = f"{cat}:{lv}:{layer}"
                if cat == "electric":
                    wav = synth_electric(layer_i, li, key)
                else:
                    wav = synth_combustion(cat, layer_i, li, key)
                p = d / f"{layer}.wav"
                write_wav(wav, p)
                if use_ogg:
                    convert_to_ogg(p)
                count += 1
        print(f"  [engines] {cat} (5 levels x 4 layers = 20 files)")

    # Engine _shared pops
    shared_dir = eng_root / "_shared"
    for i, w in enumerate(make_decel_pops(), 1):
        p = shared_dir / f"decel_pops_{i}.wav"
        write_wav(w, p)
        if use_ogg:
            convert_to_ogg(p)
        count += 1
    for i, w in enumerate(make_shift_pops(), 1):
        p = shared_dir / f"shift_pop_{i}.wav"
        write_wav(w, p)
        if use_ogg:
            convert_to_ogg(p)
        count += 1
    (eng_root / "engine_layers.json").write_text(json.dumps(meta, indent=2), encoding="utf-8")
    print("  [engines/_shared] decel_pops_1..3 + shift_pop_1..3")

    # Rival engines (4 single lightweight mid-RPM loops)
    rival_dir = eng_root / "rival"
    for cat in list(ENGINE_CATS.keys()) + ["electric"]:
        if cat == "electric":
            w = synth_electric(2, 1, f"rival:{cat}", target_s=1.5, rival_mode=True)
        else:
            w = synth_combustion(cat, 2, 1, f"rival:{cat}", target_s=1.5, rival_mode=True)
        write_wav(w, rival_dir / f"rival_{cat}_loop.wav")
        count += 1
    print("  [engines/rival] 4 lightweight rival engine loops")

    # 2. Gears, Turbo, Stututu, Nitrous
    gt_dir = OUT / "gears_turbo_nitrous"
    for tier in (1, 2, 3):
        write_wav(make_gear_shift(tier), gt_dir / f"shift_{tier}.wav")
        count += 1
    write_wav(make_turbo_loop(), gt_dir / "turbo_loop.wav")
    write_wav(make_blowoff(), gt_dir / "blowoff.wav")
    write_wav(make_boost(), gt_dir / "boost.wav")
    write_wav(make_nitro_loop(), gt_dir / "nitro_loop.wav")
    write_wav(make_nitro_empty(), gt_dir / "nitro_empty.wav")
    count += 5

    stututu_specs = {
        "stock": {
            "dur": 0.42, "pulses": 2, "spacing_s": 0.095, "pulse_decay": 32.0,
            "base_hz": 1650.0, "q": 4.2, "metallic": 0.14, "hiss": 0.55,
            "amp_fall": 0.62, "tail_hz": 2200.0, "tail_decay": 8.0, "drive_db": 1.5,
            "reverb_s": 0.18, "reverb_mix": 0.10, "wastegate": 0.0,
        },
        "budget": {
            "dur": 0.55, "pulses": 3, "spacing_s": 0.088, "pulse_decay": 29.0,
            "base_hz": 1950.0, "q": 5.2, "metallic": 0.25, "hiss": 0.62,
            "amp_fall": 0.68, "tail_hz": 2700.0, "tail_decay": 7.0, "drive_db": 3.0,
            "reverb_s": 0.20, "reverb_mix": 0.12, "wastegate": 0.0,
        },
        "sport": {
            "dur": 0.72, "pulses": 5, "spacing_s": 0.082, "pulse_decay": 27.0,
            "base_hz": 2350.0, "q": 6.4, "metallic": 0.40, "hiss": 0.66,
            "amp_fall": 0.74, "tail_hz": 3200.0, "tail_decay": 6.0, "drive_db": 4.5,
            "reverb_s": 0.24, "reverb_mix": 0.15, "wastegate": 0.15,
        },
        "pro": {
            "dur": 0.88, "pulses": 6, "spacing_s": 0.076, "pulse_decay": 25.0,
            "base_hz": 2750.0, "q": 7.6, "metallic": 0.56, "hiss": 0.72,
            "amp_fall": 0.78, "tail_hz": 3800.0, "tail_decay": 5.2, "drive_db": 6.5,
            "reverb_s": 0.28, "reverb_mix": 0.18, "wastegate": 0.28,
        },
        "drift_wizard": {
            "dur": 1.05, "pulses": 7, "spacing_s": 0.070, "pulse_decay": 23.0,
            "base_hz": 3150.0, "q": 8.8, "metallic": 0.72, "hiss": 0.78,
            "amp_fall": 0.82, "tail_hz": 4400.0, "tail_decay": 4.4, "drive_db": 8.5,
            "reverb_s": 0.34, "reverb_mix": 0.22, "wastegate": 0.42,
        },
    }
    for lv_name, spec in stututu_specs.items():
        write_wav(make_stututu(lv_name, spec), gt_dir / f"blowoff_stututu_{lv_name}.wav")
        count += 1
    print("  [gears_turbo_nitrous] shifts + turbo + blowoff + 5 stututu variants + nitrous")

    # 3. Driving & surfaces
    drv_dir = OUT / "driving"
    write_wav(make_skid_loop(), drv_dir / "skid_loop.wav")
    write_wav(make_wind_loop(), drv_dir / "wind_loop.wav")
    write_wav(make_gutter(), drv_dir / "gutter.wav")
    write_wav(make_passby("object"), drv_dir / "passby_object.wav")
    write_wav(make_passby("vehicle"), drv_dir / "passby_vehicle.wav")
    count += 5
    for surf in ("wet", "gravel", "dirt", "grass"):
        write_wav(make_surface_loop(surf), drv_dir / f"surface_{surf}_loop.wav")
        count += 1
    print("  [driving] skid, wind, gutter, passbys, 4 surface loops")

    # 4. Hits and objects
    hit_dir = OUT / "hits_objects"
    for name, wav in make_hits().items():
        write_wav(wav, hit_dir / f"{name}.wav")
        count += 1
    print("  [hits_objects] 6 impact/object sounds")

    # 5. Other & missing sounds
    oth_dir = OUT / "other"
    write_wav(make_siren_loop("wail"), oth_dir / "siren_loop.wav")
    write_wav(make_siren_loop("yelp"), oth_dir / "siren_yelp_loop.wav")
    write_wav(make_spike_hit(), oth_dir / "spike_hit.wav")
    write_wav(make_traffic_engine("car"), oth_dir / "traffic_car_loop.wav")
    write_wav(make_traffic_engine("truck"), oth_dir / "traffic_truck_loop.wav")
    write_wav(make_horn("car"), oth_dir / "horn_car.wav")
    write_wav(make_horn("truck"), oth_dir / "horn_truck.wav")
    write_wav(make_rain_loop(), oth_dir / "rain_loop.wav")
    count += 8
    for name, wav in make_countdown().items():
        write_wav(wav, oth_dir / f"{name}.wav")
        count += 1
    for name, wav in make_results_stingers().items():
        write_wav(wav, oth_dir / f"{name}.wav")
        count += 1
    print("  [other] sirens, spikes, traffic engines & horns, countdown, rain, win/lose")

    print(f"\nDone! Generated {count} WAV files under {OUT}")


if __name__ == "__main__":
    main()
