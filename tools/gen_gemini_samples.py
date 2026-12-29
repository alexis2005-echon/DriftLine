"""Builds audition/demo showcase tracks in new_sounds/gemini_sounds/samples/
directly from the generated WAV files in new_sounds/gemini_sounds/.

Usage:
    python tools/gen_gemini_samples.py
"""

from __future__ import annotations

import math
import wave
from pathlib import Path

import numpy as np

SR = 44100
BASE = Path(__file__).resolve().parent.parent / "new_sounds" / "gemini_sounds"
SAMPLES = BASE / "samples"


def load_wav(rel: str) -> np.ndarray:
    """Returns stereo float64 array of shape (2, n)."""
    p = BASE / rel
    with wave.open(str(p), "rb") as wf:
        ch = wf.getnchannels()
        sr = wf.getframerate()
        n = wf.getnframes()
        raw = wf.readframes(n)
    assert sr == SR, f"Unexpected SR {sr} in {p}"
    x = np.frombuffer(raw, dtype="<i2").astype(np.float64) / 32768.0
    if ch == 1:
        return np.vstack([x, x])
    return x.reshape(-1, ch).T


def write_wav(stereo: np.ndarray, path: Path) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    x = np.asarray(stereo, dtype=np.float64)
    pk = float(np.max(np.abs(x))) + 1e-9
    if pk > 0.92:
        x = x * (0.92 / pk)
    pcm = (np.clip(x.T, -1.0, 1.0) * 32767.0).astype("<i2")
    with wave.open(str(path), "wb") as wf:
        wf.setnchannels(2)
        wf.setsampwidth(2)
        wf.setframerate(SR)
        wf.writeframes(pcm.tobytes())
    dur = x.shape[1] / SR
    print(f"  wrote {path.name:38s} {dur:5.1f} s  ({path.stat().st_size / (1024 * 1024):.2f} MB)")


def db(v: float) -> float:
    return 10.0 ** (v / 20.0)


def silence(sec: float) -> np.ndarray:
    return np.zeros((2, int(round(sec * SR))), dtype=np.float64)


def fade_clip(x: np.ndarray, fi: float = 0.04, fo: float = 0.08) -> np.ndarray:
    y = x.copy()
    n = y.shape[1]
    a = min(n // 2, int(fi * SR))
    r = min(n // 2, int(fo * SR))
    if a > 0:
        y[:, :a] *= np.linspace(0.0, 1.0, a)[None, :]
    if r > 0:
        y[:, -r:] *= np.linspace(1.0, 0.0, r)[None, :]
    return y


def loop_for(x: np.ndarray, dur_s: float, fi: float = 0.06, fo: float = 0.08) -> np.ndarray:
    n = int(round(dur_s * SR))
    reps = int(math.ceil(n / x.shape[1])) + 1
    out = np.tile(x, (1, reps))[:, :n]
    return fade_clip(out, fi, fo)


def mix_at(buf: np.ndarray, clip: np.ndarray, at_s: float, gain_db: float = 0.0, pan: float = 0.0) -> None:
    i = int(round(at_s * SR))
    if i >= buf.shape[1]:
        return
    c = clip * db(gain_db)
    if abs(pan) > 0.001:
        a = (np.clip(pan, -1.0, 1.0) + 1.0) * math.pi * 0.25
        c = np.vstack([c[0] * math.cos(a) * 1.414, c[1] * math.sin(a) * 1.414])
    j = min(buf.shape[1], i + c.shape[1])
    if j > i:
        buf[:, i:j] += c[:, : j - i]


def resample_pitch(stereo: np.ndarray, pitch_curve: np.ndarray) -> np.ndarray:
    """Variable-speed looping sampler following a per-sample pitch ratio curve."""
    L = stereo.shape[1]
    phase = np.cumsum(pitch_curve) % L
    idx0 = np.floor(phase).astype(np.int64)
    idx1 = (idx0 + 1) % L
    frac = (phase - idx0)[None, :]
    return stereo[:, idx0] * (1.0 - frac) + stereo[:, idx1] * frac


def render_engine_sweep(cat: str, level: str, rpm_curve: np.ndarray, vol_curve: np.ndarray | None = None) -> np.ndarray:
    """Matches DriftLine's EngineAudio 4-layer equal-power crossfade & pitch scaling."""
    layer_rpms = {
        "import": [950.0, 3000.0, 5600.0, 8600.0],
        "powerhouse": [750.0, 2300.0, 4200.0, 6400.0],
        "touring": [800.0, 2600.0, 4800.0, 7200.0],
        "electric": [1000.0, 4000.0, 9000.0, 15000.0],
    }[cat]
    layers = [load_wav(f"engines/{cat}/{level}/{nm}.wav") for nm in ("idle", "low", "mid", "high")]
    n = len(rpm_curve)
    out = np.zeros((2, n), dtype=np.float64)

    # Equal-power weights matching EngineAudio._weights()
    w = np.zeros((4, n), dtype=np.float64)
    w[0, rpm_curve <= layer_rpms[0]] = 1.0
    w[3, rpm_curve >= layer_rpms[3]] = 1.0
    for i in range(3):
        lo, hi = layer_rpms[i], layer_rpms[i + 1]
        m = (rpm_curve >= lo) & (rpm_curve <= hi)
        if np.any(m):
            t = (rpm_curve[m] - lo) / (hi - lo)
            w[i, m] = np.cos(t * math.pi * 0.5)
            w[i + 1, m] = np.sin(t * math.pi * 0.5)

    for i in range(4):
        pitch = np.clip(rpm_curve / layer_rpms[i], 0.5, 2.0)
        sig = resample_pitch(layers[i], pitch)
        out += sig * w[i][None, :]

    if vol_curve is not None:
        out *= vol_curve[None, :]
    return fade_clip(out, 0.03, 0.08)


def gear_rev_profile(cat: str, segments: list[tuple[float, float, float]]) -> tuple[np.ndarray, list[float]]:
    """segments: list of (duration_s, start_frac, end_frac) spanning idle..redline. Returns (rpm_curve, shift_times)."""
    lr = {
        "import": (950.0, 8600.0),
        "powerhouse": (750.0, 6400.0),
        "touring": (800.0, 7200.0),
        "electric": (1000.0, 15000.0),
    }[cat]
    curves = []
    shift_times = []
    cur = 0.0
    for i, (dur, f0, f1) in enumerate(segments):
        n = int(round(dur * SR))
        t = np.linspace(0.0, 1.0, n)
        # Slightly convex acceleration feel
        frac = f0 + (f1 - f0) * (t ** 0.85 if f1 > f0 else t)
        curves.append(lr[0] + (lr[1] - lr[0]) * frac)
        cur += dur
        if i < len(segments) - 1 and f1 > 0.72:
            shift_times.append(cur)
    return np.concatenate(curves), shift_times


def build_01_engines_showcase() -> None:
    """Revs through all 4 engine types (+ stock vs drift_wizard contrast)."""
    parts = []
    combos = [
        ("import", "stock", False, False),
        ("import", "drift_wizard", True, True),
        ("powerhouse", "sport", False, True),
        ("powerhouse", "drift_wizard", True, True),
        ("touring", "pro", False, True),
        ("electric", "drift_wizard", False, False),
    ]
    shift_3 = load_wav("gears_turbo_nitrous/shift_3.wav")
    shift_2 = load_wav("gears_turbo_nitrous/shift_2.wav")
    shift_1 = load_wav("gears_turbo_nitrous/shift_1.wav")
    turbo = load_wav("gears_turbo_nitrous/turbo_loop.wav")
    decel_pop = load_wav("engines/_shared/decel_pops_1.wav")
    shift_pop = load_wav("engines/_shared/shift_pop_1.wav")

    for cat, lv, big_turbo, with_pops in combos:
        segs = [
            (0.65, 0.00, 0.04),   # idle
            (1.15, 0.04, 0.90),   # 1st pull
            (1.30, 0.42, 0.95),   # 2nd pull
            (1.10, 0.95, 0.22),   # lift-off decel
        ]
        rpm, shifts = gear_rev_profile(cat, segs)
        eng = render_engine_sweep(cat, lv, rpm)
        buf = eng.copy()

        # Subtle turbo whistle on boosted builds
        if big_turbo:
            tb_p = np.linspace(0.75, 1.35, buf.shape[1])
            tb = resample_pitch(turbo, tb_p)
            tb_env = np.clip((rpm - np.min(rpm)) / (np.max(rpm) - np.min(rpm)), 0.0, 1.0) ** 1.4
            buf += tb * tb_env[None, :] * db(-14.0)

        # Shift sound + stututu + shift pop at upshift
        if cat != "electric":
            sh_snd = shift_1 if lv == "stock" else shift_2 if lv in ("budget", "sport") else shift_3
            for st in shifts:
                mix_at(buf, sh_snd, st - 0.02, gain_db=-4.0)
                if with_pops:
                    mix_at(buf, shift_pop, st + 0.01, gain_db=-5.0)
                if big_turbo:
                    stut = load_wav(f"gears_turbo_nitrous/blowoff_stututu_{lv}.wav")
                    mix_at(buf, stut, st + 0.03, gain_db=-4.5)
            if with_pops:
                mix_at(buf, decel_pop, sum(s[0] for s in segs[:3]) + 0.08, gain_db=-5.0)

        parts.append(buf)
        parts.append(silence(0.42))

    write_wav(np.concatenate(parts, axis=1), SAMPLES / "01_engines_showcase.wav")


def build_02_stututu_and_shifts() -> None:
    """Shifts, classic blowoff, all 5 stututu variants, nitrous sequence."""
    seq = [
        ("gears_turbo_nitrous/shift_1.wav", 0.35),
        ("gears_turbo_nitrous/shift_2.wav", 0.35),
        ("gears_turbo_nitrous/shift_3.wav", 0.45),
        ("gears_turbo_nitrous/blowoff.wav", 0.45),
        ("gears_turbo_nitrous/blowoff_stututu_stock.wav", 0.35),
        ("gears_turbo_nitrous/blowoff_stututu_budget.wav", 0.35),
        ("gears_turbo_nitrous/blowoff_stututu_sport.wav", 0.35),
        ("gears_turbo_nitrous/blowoff_stututu_pro.wav", 0.35),
        ("gears_turbo_nitrous/blowoff_stututu_drift_wizard.wav", 0.55),
    ]
    parts = []
    for rel, gap in seq:
        parts.append(fade_clip(load_wav(rel), 0.005, 0.04))
        parts.append(silence(gap))

    # Turbo whistle sweep
    tb = load_wav("gears_turbo_nitrous/turbo_loop.wav")
    n_tb = int(1.8 * SR)
    tb_sw = resample_pitch(tb, np.linspace(0.75, 1.45, n_tb)) * np.sin(np.linspace(0.0, math.pi, n_tb))[None, :]
    parts.append(tb_sw * db(-4.0))
    parts.append(silence(0.40))

    # Nitrous sequence: start -> burn loop -> empty click
    nitro_buf = np.zeros((2, int(3.0 * SR)), dtype=np.float64)
    mix_at(nitro_buf, load_wav("gears_turbo_nitrous/boost.wav"), 0.0, gain_db=-1.0)
    mix_at(nitro_buf, loop_for(load_wav("gears_turbo_nitrous/nitro_loop.wav"), 1.9, 0.15, 0.18), 0.18, gain_db=-6.0)
    mix_at(nitro_buf, load_wav("gears_turbo_nitrous/nitro_empty.wav"), 2.25, gain_db=0.0)
    parts.append(nitro_buf)

    write_wav(np.concatenate(parts, axis=1), SAMPLES / "02_stututu_and_shifts_showcase.wav")


def build_03_driving_and_surfaces() -> None:
    """Skid, wind, gutter, Doppler pass-bys, 4 surface loops, and rain."""
    parts = [
        loop_for(load_wav("driving/skid_loop.wav"), 1.8) * db(-4.0),
        silence(0.30),
        loop_for(load_wav("driving/wind_loop.wav"), 2.0) * db(-2.0),
        silence(0.30),
        load_wav("driving/gutter.wav"),
        silence(0.35),
        load_wav("driving/passby_object.wav"),
        silence(0.30),
        load_wav("driving/passby_vehicle.wav"),
        silence(0.40),
        loop_for(load_wav("driving/surface_wet_loop.wav"), 2.0),
        silence(0.25),
        loop_for(load_wav("driving/surface_gravel_loop.wav"), 2.0),
        silence(0.25),
        loop_for(load_wav("driving/surface_dirt_loop.wav"), 2.0),
        silence(0.25),
        loop_for(load_wav("driving/surface_grass_loop.wav"), 2.0),
        silence(0.35),
        loop_for(load_wav("other/rain_loop.wav"), 3.0),
    ]
    write_wav(np.concatenate(parts, axis=1), SAMPLES / "03_driving_surfaces_and_passbys.wav")


def build_04_hits_traffic_and_other() -> None:
    """Impacts, sirens, spike strip, traffic engines & horns, countdown, win/lose."""
    parts = []
    for rel, gap in [
        ("hits_objects/wall_hit.wav", 0.30),
        ("hits_objects/metal_clang.wav", 0.30),
        ("hits_objects/knock.wav", 0.25),
        ("hits_objects/wood_crack.wav", 0.28),
        ("hits_objects/rustle.wav", 0.28),
        ("hits_objects/water.wav", 0.40),
    ]:
        parts.append(load_wav(rel))
        parts.append(silence(gap))

    parts.append(loop_for(load_wav("other/siren_loop.wav"), 3.2) * db(-4.0))
    parts.append(silence(0.25))
    parts.append(loop_for(load_wav("other/siren_yelp_loop.wav"), 2.0) * db(-4.0))
    parts.append(silence(0.35))
    parts.append(load_wav("other/spike_hit.wav"))
    parts.append(silence(0.40))

    # Traffic car + horn
    car_seg = loop_for(load_wav("other/traffic_car_loop.wav"), 2.0) * db(-3.0)
    mix_at(car_seg, load_wav("other/horn_car.wav"), 0.85, gain_db=-2.0)
    parts.append(car_seg)
    parts.append(silence(0.35))

    # Traffic truck + air horn
    trk_seg = loop_for(load_wav("other/traffic_truck_loop.wav"), 2.4) * db(-2.0)
    mix_at(trk_seg, load_wav("other/horn_truck.wav"), 0.75, gain_db=-1.5)
    parts.append(trk_seg)
    parts.append(silence(0.45))

    # 3-2-1-GO countdown
    cd = np.zeros((2, int(2.85 * SR)), dtype=np.float64)
    tick = load_wav("other/countdown_tick.wav")
    for at in (0.0, 0.70, 1.40):
        mix_at(cd, tick, at)
    mix_at(cd, load_wav("other/countdown_go.wav"), 2.10)
    parts.append(cd)
    parts.append(silence(0.45))

    parts.append(load_wav("other/results_win.wav"))
    parts.append(silence(0.45))
    parts.append(load_wav("other/results_lose.wav"))

    write_wav(np.concatenate(parts, axis=1), SAMPLES / "04_hits_traffic_and_other.wav")


def build_05_mini_race_demo() -> None:
    """~20-second mixed stereo race scenario combining all systems together."""
    dur = 20.5
    buf = np.zeros((2, int(round(dur * SR))), dtype=np.float64)

    # Ambient rain + faint wind bed during the whole run
    rain = loop_for(load_wav("other/rain_loop.wav"), 18.0, 0.4, 1.0)
    mix_at(buf, rain, 0.0, gain_db=-11.5)
    wind = loop_for(load_wav("driving/wind_loop.wav"), 14.0, 1.2, 1.2)
    mix_at(buf, wind, 3.0, gain_db=-12.0)

    # Countdown 0.2 -> 2.3 s
    tick = load_wav("other/countdown_tick.wav")
    for at in (0.2, 0.9, 1.6):
        mix_at(buf, tick, at, gain_db=-1.5)
    mix_at(buf, load_wav("other/countdown_go.wav"), 2.3, gain_db=-1.0)

    # Player Import Drift Wizard rev profile from launch (2.3s) to finish lift-off (17.3s)
    segs = [
        (2.30, 0.02, 0.05),  # grid idle waiting for GO
        (1.65, 0.08, 0.93),  # 1st gear launch
        (1.90, 0.44, 0.95),  # 2nd gear pull
        (2.35, 0.48, 0.94),  # 3rd gear into drift entry
        (2.40, 0.72, 0.88),  # holding drift
        (2.20, 0.50, 0.98),  # nitrous exit pull
        (2.40, 0.65, 0.96),  # chasing finish
        (2.00, 0.96, 0.14),  # lift-off decel after line
    ]
    rpm, shifts = gear_rev_profile("import", segs)
    eng = render_engine_sweep("import", "drift_wizard", rpm)
    mix_at(buf, eng, 0.0, gain_db=-3.5)

    # Subtle turbo whistle riding RPM
    tb = load_wav("gears_turbo_nitrous/turbo_loop.wav")
    tb_sig = resample_pitch(tb, 0.75 + 0.65 * np.clip((rpm - 950.0) / 7650.0, 0.0, 1.0))
    tb_env = (np.clip((rpm - 2600.0) / 6000.0, 0.0, 1.0) ** 1.3)
    mix_at(buf, tb_sig * tb_env[None, :], 0.0, gain_db=-13.0)

    # Wet surface spray from launch to finish
    mix_at(buf, loop_for(load_wav("driving/surface_wet_loop.wav"), 13.8, 0.6, 1.0), 2.5, gain_db=-13.5)

    # Upshifts + stututu + shift pops
    sh3 = load_wav("gears_turbo_nitrous/shift_3.wav")
    stut = load_wav("gears_turbo_nitrous/blowoff_stututu_drift_wizard.wav")
    sp1 = load_wav("engines/_shared/shift_pop_1.wav")
    sp2 = load_wav("engines/_shared/shift_pop_2.wav")
    for idx, st in enumerate(shifts):
        mix_at(buf, sh3, st - 0.02, gain_db=-4.0)
        mix_at(buf, stut, st + 0.03, gain_db=-3.5)
        mix_at(buf, sp1 if idx % 2 == 0 else sp2, st + 0.01, gain_db=-4.5)

    # Drift corner: tire skid + gutter run + close object/vehicle pass-by
    mix_at(buf, loop_for(load_wav("driving/skid_loop.wav"), 3.2, 0.25, 0.45), 7.6, gain_db=-8.5)
    mix_at(buf, load_wav("driving/gutter.wav"), 8.6, gain_db=-6.0, pan=0.4)
    mix_at(buf, load_wav("driving/passby_object.wav"), 6.2, gain_db=-3.5)
    mix_at(buf, load_wav("driving/passby_vehicle.wav"), 11.4, gain_db=-2.5)
    mix_at(buf, load_wav("other/horn_car.wav"), 11.3, gain_db=-8.0, pan=-0.55)

    # Nitrous burst out of the corner
    mix_at(buf, load_wav("gears_turbo_nitrous/boost.wav"), 10.6, gain_db=-3.5)
    mix_at(buf, loop_for(load_wav("gears_turbo_nitrous/nitro_loop.wav"), 2.0, 0.12, 0.28), 10.75, gain_db=-10.0)

    # Brief police pursuit siren behind/left
    mix_at(buf, loop_for(load_wav("other/siren_yelp_loop.wav"), 3.6, 0.5, 0.9), 12.6, gain_db=-11.5, pan=-0.4)

    # Lift-off decel pops after crossing the line
    mix_at(buf, load_wav("engines/_shared/decel_pops_2.wav"), 15.35, gain_db=-3.5)
    mix_at(buf, load_wav("engines/_shared/decel_pops_1.wav"), 16.25, gain_db=-5.0)

    # Victory stinger
    mix_at(buf, load_wav("other/results_win.wav"), 17.5, gain_db=-2.0)

    write_wav(buf, SAMPLES / "05_mini_race_demo.wav")


def main() -> None:
    print(f"Building showcase samples into: {SAMPLES}")
    build_01_engines_showcase()
    build_02_stututu_and_shifts()
    build_03_driving_and_surfaces()
    build_04_hits_traffic_and_other()
    build_05_mini_race_demo()
    print("Done!")


if __name__ == "__main__":
    main()
