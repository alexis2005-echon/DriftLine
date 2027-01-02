"""Procedural engine sound synthesizer for DriftLine's 26 vehicle engine profiles.

Imports DSP helpers from gen_gemini_sounds.py (leaving it unchanged) and models
real 720-degree firing intervals, dual exhaust banks for V/flat engines, pipe
resonances, intake/mechanical noise, idle lumpiness, supercharger/gear whine,
and per-level upgrade progression.

Usage:
    python tools/gen_engine_profiles.py
    python tools/gen_engine_profiles.py --only rotary
    python tools/gen_engine_profiles.py --audition
    python tools/gen_engine_profiles.py --check
"""

from __future__ import annotations

import argparse
import html
import json
import math
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

import numpy as np
from scipy.signal import fftconvolve

# Ensure tools/ is importable when invoked from repo root
TOOLS_DIR = Path(__file__).resolve().parent
if str(TOOLS_DIR) not in sys.path:
    sys.path.insert(0, str(TOOLS_DIR))

import gen_gemini_sounds as dsp  # noqa: E402

SR = dsp.SR
ROOT = TOOLS_DIR.parent
DATA_PATH = ROOT / "data" / "engine_sounds.json"
CARS_PATH = ROOT / "data" / "cars.json"
SPECIALS_PATH = ROOT / "data" / "special_vehicles.json"
MAKERS_PATH = ROOT / "data" / "makers.json"
OUT_ENGINES = ROOT / "assets" / "audio" / "engines"
AUDITION_DIR = ROOT / "_source_packs" / "new_sounds" / "engine_audition"
REPORT_PATH = ROOT / "docs" / "engine_sounds_report.md"

LEVELS = ["stock", "budget", "sport", "pro", "drift_wizard"]
LAYERS = ["idle", "low", "mid", "high"]

# Human-readable descriptions (no real car or brand names)
PROFILE_DESC = {
    "i3_kei": "Tiny 3-cylinder, buzzy, light, high revving",
    "i4_economy": "Plain 4-cylinder, soft, slightly coarse",
    "i4_highrev": "Naturally aspirated 4, hard intake bark, screams at the top",
    "i4_turbo": "Turbo 4, deeper, gruff midrange",
    "i5_turbo": "5-cylinder off-beat warble",
    "flat4": "Boxer 4, uneven thumping rumble",
    "rotary": "Twin rotor, smooth buzz, raspy braap idle, very high revs",
    "i6_na": "Straight 6, smooth metallic howl",
    "i6_turbo": "Turbo straight 6, thick, rising howl",
    "v6_na": "V6, mellow growl turning raspy",
    "v6_turbo": "Turbo V6, dense, low growl",
    "flat6": "Flat 6, mechanical clatter, hollow wail",
    "v8_classic": "Old cross-plane V8, lumpy cam idle, heavy burble",
    "v8_modern": "Modern cross-plane V8, tighter and cleaner burble",
    "v8_supercharged": "Cross-plane V8 with supercharger whine",
    "v8_highrev": "Sharp, high-revving European V8",
    "v8_flatplane": "Flat-plane V8, even firing, hard-edged, no burble",
    "v10_exotic": "High, hard, slightly off-beat V10 wail",
    "v10_muscle": "Big low-revving V10, uneven truck-like growl",
    "v12_gt": "Smooth, deep V12",
    "v12_exotic": "Layered high V12 scream",
    "w16": "Huge, dense, low roar with strong air rush",
    "electric": "Motor whine, quiet",
    "electric_hyper": "Several motors, harder and higher whine, gear whine",
    "diesel_truck": "Slow diesel clatter, low revs",
    "kart_single": "Single-cylinder 4-stroke putter, fast and light",
}

# ---------------------------------------------------------------------------
# Physical / Acoustic Profile Definitions
# ---------------------------------------------------------------------------
# Each combustion profile specifies:
#   pulses_per_720: number of firing events per 720-deg (2 crank rev) cycle
#                   (cylinders for 4-stroke; 4 for twin-rotor = 2 pulses/rev)
#   events: list of (angle_deg_in_720, bank_idx, rel_amp)
#   bank_res: list of bank resonator specs; each bank is list of (freq_hz, Q, gain)
#   bank_echo_ms: list of header reflection delays per bank (ms)
#   bank_delay_ms: list of bank-to-collector propagation offsets (ms)
#   tau: base impulse decay (s)
#   hp: high-pass cutoff (Hz)
#   lp: 5-element list of low-pass cutoffs per upgrade level
#   rasp_hz: mid-high rasp peaking EQ center (Hz)
#   sub_gain: firing-fundamental harmonic body weight
#   harm_weights: [(order_mult_of_ff, gain), ...] added body harmonics
#   intake: intake roar level
#   intake_band: (lo_hz, hi_hz)
#   mech: mechanical / valvetrain noise base
#   mech_band: (lo_hz, hi_hz)
#   idle_lump: extra idle lope/irregularity
#   extras: optional dict for special mechanisms:
#       supercharger: {ratio, gain, hp_hz}
#       diesel_knock: {gain, fc_hz}
#       rotary_braap: float
#       air_rush: float
#       flat6_clatter: float

def _even_single(n: int, amps: list[float] | None = None) -> list[tuple[float, int, float]]:
    step = 720.0 / n
    if amps is None:
        amps = [1.0] * n
    return [(i * step, 0, amps[i % len(amps)]) for i in range(n)]


def _even_dual(n: int, bank0_amps: list[float] | None = None, bank1_amps: list[float] | None = None) -> list[tuple[float, int, float]]:
    step = 720.0 / n
    ev = []
    b0 = bank0_amps or [1.0]
    b1 = bank1_amps or [1.0]
    for i in range(n):
        bank = i % 2
        amp = b0[(i // 2) % len(b0)] if bank == 0 else b1[(i // 2) % len(b1)]
        ev.append((i * step, bank, amp))
    return ev


# Cross-plane V8 firing order (1-8-4-3-6-5-7-2):
# Bank L fires at 0, 270, 450, 540 deg (intervals: 270, 180, 90, 180)
# Bank R fires at 90, 180, 360, 630 deg (intervals: 90, 180, 270, 180)
CROSSPLANE_V8_EVENTS = [
    (0.0,   0, 1.00),
    (90.0,  1, 0.92),
    (180.0, 1, 0.86),
    (270.0, 0, 0.95),
    (360.0, 1, 0.98),
    (450.0, 0, 0.90),
    (540.0, 0, 0.84),
    (630.0, 1, 0.96),
]

# Odd-fire 90-deg V10 (alternating 54 / 90 deg intervals)
ODD_V10_EVENTS = [
    (0.0,   0, 1.00),
    (54.0,  1, 0.90),
    (144.0, 0, 0.96),
    (198.0, 1, 0.88),
    (288.0, 0, 0.98),
    (342.0, 1, 0.92),
    (432.0, 0, 0.95),
    (486.0, 1, 0.87),
    (576.0, 0, 0.97),
    (630.0, 1, 0.91),
]

# Exotic V10: slightly off-beat (66 / 78 deg) -> iconic howling beat
EXOTIC_V10_EVENTS = [
    (0.0,   0, 1.00),
    (66.0,  1, 0.96),
    (144.0, 0, 0.98),
    (210.0, 1, 0.95),
    (288.0, 0, 0.99),
    (354.0, 1, 0.94),
    (432.0, 0, 0.97),
    (498.0, 1, 0.96),
    (576.0, 0, 0.98),
    (642.0, 1, 0.95),
]

COMBUSTION_SPECS: dict[str, dict] = {
    "i3_kei": {
        "pulses_per_720": 3,
        "events": _even_single(3, [1.0, 0.92, 0.96]),
        "bank_res": [[(260.0, 3.0, 1.0), (680.0, 3.4, 0.85), (1650.0, 4.0, 0.65), (3400.0, 4.5, 0.35)]],
        "bank_echo_ms": [1.8],
        "bank_delay_ms": [0.0],
        "tau": 0.0032,
        "hp": 72.0,
        "lp": [2400.0, 3200.0, 4400.0, 6200.0, 8600.0],
        "rasp_hz": 2400.0,
        "sub_gain": 0.18,
        "harm_weights": [(1.0, 0.85), (1.5, 0.35), (2.0, 0.45), (3.0, 0.25)],
        "intake": 0.45,
        "intake_band": (320.0, 3600.0),
        "mech": 0.14,
        "mech_band": (2800.0, 7200.0),
        "idle_lump": 0.07,
        "extras": {},
    },
    "i4_economy": {
        "pulses_per_720": 4,
        "events": _even_single(4, [1.0, 0.92, 0.97, 0.90]),
        "bank_res": [[(175.0, 2.1, 0.95), (460.0, 2.5, 0.92), (1180.0, 2.9, 0.62), (2250.0, 3.2, 0.28)]],
        "bank_echo_ms": [2.7],
        "bank_delay_ms": [0.0],
        "tau": 0.0046,
        "hp": 54.0,
        "lp": [1750.0, 2300.0, 3200.0, 4600.0, 6400.0],
        "rasp_hz": 1650.0,
        "sub_gain": 0.17,
        "harm_weights": [(1.0, 0.85), (2.0, 0.45), (3.0, 0.24)],
        "intake": 0.26,
        "intake_band": (260.0, 2200.0),
        "mech": 0.12,
        "mech_band": (1800.0, 4800.0),
        "idle_lump": 0.04,
        "extras": {},
    },
    "i4_highrev": {
        "pulses_per_720": 4,
        "events": _even_single(4, [1.0, 0.97, 0.99, 0.96]),
        "bank_res": [[(235.0, 2.9, 0.95), (690.0, 3.6, 0.90), (1820.0, 4.4, 0.72), (3650.0, 5.0, 0.42)]],
        "bank_echo_ms": [1.9],
        "bank_delay_ms": [0.0],
        "tau": 0.0034,
        "hp": 64.0,
        "lp": [2800.0, 3800.0, 5200.0, 7400.0, 10200.0],
        "rasp_hz": 2750.0,
        "sub_gain": 0.16,
        "harm_weights": [(1.0, 0.75), (2.0, 0.52), (3.0, 0.38), (4.0, 0.20)],
        "intake": 0.62,
        "intake_band": (420.0, 4600.0),
        "mech": 0.14,
        "mech_band": (2600.0, 7800.0),
        "idle_lump": 0.05,
        "extras": {},
    },
    "i4_turbo": {
        "pulses_per_720": 4,
        "events": _even_single(4, [1.0, 0.88, 0.95, 0.86]),
        "bank_res": [[(132.0, 2.2, 0.92), (390.0, 2.8, 1.12), (980.0, 3.2, 0.82), (1950.0, 3.6, 0.40)]],
        "bank_echo_ms": [3.4],
        "bank_delay_ms": [0.0],
        "tau": 0.0056,
        "hp": 46.0,
        "lp": [1950.0, 2550.0, 3500.0, 4900.0, 6800.0],
        "rasp_hz": 1350.0,
        "sub_gain": 0.18,
        "harm_weights": [(0.5, 0.18), (1.0, 0.78), (2.0, 0.56), (3.0, 0.34)],
        "intake": 0.40,
        "intake_band": (320.0, 2600.0),
        "mech": 0.11,
        "mech_band": (1600.0, 4500.0),
        "idle_lump": 0.06,
        "extras": {},
    },
    "i5_turbo": {
        "pulses_per_720": 5,
        "events": _even_single(5, [1.0, 0.86, 0.96, 0.82, 0.94]),
        "bank_res": [[(155.0, 2.6, 0.95), (490.0, 3.3, 1.12), (1280.0, 3.8, 0.80), (2650.0, 4.2, 0.40)]],
        "bank_echo_ms": [2.9],
        "bank_delay_ms": [0.0],
        "tau": 0.0048,
        "hp": 46.0,
        "lp": [2200.0, 3000.0, 4100.0, 5800.0, 8000.0],
        "rasp_hz": 1900.0,
        "sub_gain": 0.20,
        "harm_weights": [(0.5, 0.30), (1.0, 0.82), (1.5, 0.42), (2.0, 0.55)],
        "intake": 0.42,
        "intake_band": (320.0, 3000.0),
        "mech": 0.11,
        "mech_band": (2000.0, 5800.0),
        "idle_lump": 0.08,
        "extras": {},
    },
    "flat4": {
        "pulses_per_720": 4,
        # Boxer unequal-length headers: bank 0 and bank 1 have different lengths and pipe cavities
        "events": _even_dual(4, [1.00, 0.96], [0.84, 0.80]),
        "bank_res": [
            [(108.0, 2.2, 1.00), (355.0, 2.7, 1.15), (900.0, 3.0, 0.80), (1850.0, 3.4, 0.38)],
            [(142.0, 2.4, 0.88), (440.0, 2.9, 1.02), (1120.0, 3.2, 0.72), (2100.0, 3.6, 0.34)],
        ],
        "bank_echo_ms": [4.2, 2.1],
        "bank_delay_ms": [0.0, 3.4],
        "tau": 0.0064,
        "hp": 40.0,
        "lp": [1850.0, 2450.0, 3400.0, 4800.0, 6600.0],
        "rasp_hz": 1150.0,
        "sub_gain": 0.22,
        "harm_weights": [(0.5, 0.36), (1.0, 0.78), (1.5, 0.38), (2.0, 0.54), (3.0, 0.32)],
        "intake": 0.36,
        "intake_band": (300.0, 2500.0),
        "mech": 0.12,
        "mech_band": (1800.0, 5000.0),
        "idle_lump": 0.11,
        "extras": {},
    },
    "rotary": {
        # Twin rotor: 2 pulses per output shaft turn = 4 pulses per 720 deg
        "pulses_per_720": 4,
        "events": _even_single(4, [1.0, 0.99, 1.0, 0.99]),
        "bank_res": [[(295.0, 3.8, 1.05), (860.0, 4.4, 0.92), (2150.0, 5.2, 0.76), (4200.0, 5.5, 0.45)]],
        "bank_echo_ms": [1.5],
        "bank_delay_ms": [0.0],
        "tau": 0.0028,
        "hp": 76.0,
        "lp": [3100.0, 4200.0, 5800.0, 8200.0, 11000.0],
        "rasp_hz": 3100.0,
        "sub_gain": 0.20,
        "harm_weights": [(1.0, 0.80), (2.0, 0.65), (3.0, 0.48), (4.0, 0.28)],
        "intake": 0.48,
        "intake_band": (500.0, 5200.0),
        "mech": 0.12,
        "mech_band": (3200.0, 8200.0),
        "idle_lump": 0.22,
        "extras": {"rotary_braap": 0.55},
    },
    "i6_na": {
        "pulses_per_720": 6,
        "events": _even_single(6, [1.0, 0.98, 0.99, 0.97, 1.0, 0.98]),
        "bank_res": [[(195.0, 3.2, 1.00), (590.0, 4.0, 0.92), (1560.0, 4.6, 0.72), (3200.0, 5.0, 0.38)]],
        "bank_echo_ms": [2.6],
        "bank_delay_ms": [0.0],
        "tau": 0.0040,
        "hp": 52.0,
        "lp": [2400.0, 3300.0, 4600.0, 6600.0, 9200.0],
        "rasp_hz": 2350.0,
        "sub_gain": 0.22,
        "harm_weights": [(1.0, 0.88), (2.0, 0.54), (3.0, 0.30)],
        "intake": 0.46,
        "intake_band": (340.0, 3800.0),
        "mech": 0.12,
        "mech_band": (2400.0, 6800.0),
        "idle_lump": 0.02,
        "extras": {},
    },
    "i6_turbo": {
        "pulses_per_720": 6,
        "events": _even_single(6, [1.0, 0.95, 0.98, 0.94, 0.99, 0.96]),
        "bank_res": [[(136.0, 2.5, 1.25), (385.0, 3.1, 0.95), (1040.0, 3.6, 0.58), (2250.0, 4.0, 0.28)]],
        "bank_echo_ms": [3.5],
        "bank_delay_ms": [0.0],
        "tau": 0.0054,
        "hp": 42.0,
        "lp": [1800.0, 2500.0, 3600.0, 5200.0, 7200.0],
        "rasp_hz": 1600.0,
        "sub_gain": 0.32,
        "harm_weights": [(0.5, 0.18), (1.0, 0.95), (2.0, 0.42)],
        "intake": 0.32,
        "intake_band": (200.0, 2600.0),
        "mech": 0.08,
        "mech_band": (1800.0, 5200.0),
        "idle_lump": 0.03,
        "extras": {},
    },
    "v6_na": {
        "pulses_per_720": 6,
        "events": _even_dual(6, [1.0, 0.94, 0.97], [0.95, 0.91, 0.96]),
        "bank_res": [
            [(168.0, 2.7, 1.05), (510.0, 3.2, 0.85), (1420.0, 3.8, 0.62), (2850.0, 4.2, 0.32)],
            [(182.0, 2.8, 0.98), (565.0, 3.4, 0.82), (1540.0, 4.0, 0.58), (3050.0, 4.4, 0.30)],
        ],
        "bank_echo_ms": [2.8, 3.3],
        "bank_delay_ms": [0.0, 1.1],
        "tau": 0.0045,
        "hp": 48.0,
        "lp": [2100.0, 2900.0, 4100.0, 5800.0, 8200.0],
        "rasp_hz": 2050.0,
        "sub_gain": 0.24,
        "harm_weights": [(1.0, 0.86), (1.5, 0.26), (2.0, 0.46), (3.0, 0.22)],
        "intake": 0.36,
        "intake_band": (260.0, 3200.0),
        "mech": 0.10,
        "mech_band": (2200.0, 6200.0),
        "idle_lump": 0.04,
        "extras": {},
    },
    "v6_turbo": {
        "pulses_per_720": 6,
        "events": _even_dual(6, [1.0, 0.92, 0.96], [0.94, 0.89, 0.93]),
        "bank_res": [
            [(112.0, 2.1, 1.32), (315.0, 2.6, 0.94), (840.0, 3.0, 0.52), (1720.0, 3.4, 0.22)],
            [(124.0, 2.2, 1.22), (348.0, 2.7, 0.88), (920.0, 3.1, 0.48), (1880.0, 3.5, 0.20)],
        ],
        "bank_echo_ms": [3.8, 4.4],
        "bank_delay_ms": [0.0, 1.4],
        "tau": 0.0062,
        "hp": 38.0,
        "lp": [1450.0, 2000.0, 2900.0, 4200.0, 6000.0],
        "rasp_hz": 1220.0,
        "sub_gain": 0.34,
        "harm_weights": [(0.5, 0.24), (1.0, 0.94), (1.5, 0.18), (2.0, 0.30)],
        "intake": 0.26,
        "intake_band": (160.0, 2100.0),
        "mech": 0.08,
        "mech_band": (1600.0, 4600.0),
        "idle_lump": 0.05,
        "extras": {},
    },
    "flat6": {
        "pulses_per_720": 6,
        "events": _even_dual(6, [1.0, 0.97, 0.99], [0.96, 0.98, 0.95]),
        "bank_res": [
            [(215.0, 3.6, 0.98), (740.0, 4.6, 0.96), (1920.0, 5.2, 0.78), (3700.0, 5.6, 0.42)],
            [(238.0, 3.8, 0.92), (810.0, 4.8, 0.92), (2080.0, 5.4, 0.72), (3950.0, 5.8, 0.38)],
        ],
        "bank_echo_ms": [2.2, 2.7],
        "bank_delay_ms": [0.0, 0.9],
        "tau": 0.0036,
        "hp": 58.0,
        "lp": [2800.0, 3900.0, 5400.0, 7600.0, 10400.0],
        "rasp_hz": 2650.0,
        "sub_gain": 0.18,
        "harm_weights": [(1.0, 0.80), (2.0, 0.58), (3.0, 0.36)],
        "intake": 0.48,
        "intake_band": (420.0, 4600.0),
        "mech": 0.24,
        "mech_band": (2200.0, 7400.0),
        "idle_lump": 0.05,
        "extras": {"flat6_clatter": 0.38},
    },
    "v8_classic": {
        "pulses_per_720": 8,
        "events": CROSSPLANE_V8_EVENTS,
        "bank_res": [
            [(78.0, 1.9, 1.15), (220.0, 2.3, 0.98), (580.0, 2.7, 0.82), (1250.0, 3.0, 0.40)],
            [(94.0, 2.0, 1.05), (260.0, 2.4, 0.90), (680.0, 2.8, 0.72), (1420.0, 3.2, 0.36)],
        ],
        "bank_echo_ms": [5.2, 4.1],
        "bank_delay_ms": [0.0, 2.2],
        "tau": 0.0078,
        "hp": 36.0,
        "lp": [1450.0, 1950.0, 2750.0, 3900.0, 5500.0],
        "rasp_hz": 1050.0,
        "sub_gain": 0.28,
        "harm_weights": [(0.5, 0.36), (0.75, 0.20), (1.0, 0.86), (2.0, 0.44)],
        "intake": 0.26,
        "intake_band": (240.0, 2000.0),
        "mech": 0.12,
        "mech_band": (1500.0, 4200.0),
        "idle_lump": 0.22,
        "extras": {},
    },
    "v8_modern": {
        "pulses_per_720": 8,
        "events": CROSSPLANE_V8_EVENTS,
        "bank_res": [
            [(96.0, 2.2, 1.25), (265.0, 2.7, 0.95), (740.0, 3.2, 0.62), (1680.0, 3.6, 0.30)],
            [(108.0, 2.3, 1.18), (295.0, 2.8, 0.88), (820.0, 3.3, 0.56), (1820.0, 3.7, 0.26)],
        ],
        "bank_echo_ms": [4.0, 3.4],
        "bank_delay_ms": [0.0, 1.3],
        "tau": 0.0062,
        "hp": 40.0,
        "lp": [1600.0, 2250.0, 3200.0, 4600.0, 6600.0],
        "rasp_hz": 1480.0,
        "sub_gain": 0.32,
        "harm_weights": [(0.5, 0.28), (1.0, 0.92), (2.0, 0.36)],
        "intake": 0.28,
        "intake_band": (200.0, 2400.0),
        "mech": 0.09,
        "mech_band": (1800.0, 5000.0),
        "idle_lump": 0.08,
        "extras": {},
    },
    "v8_supercharged": {
        "pulses_per_720": 8,
        "events": CROSSPLANE_V8_EVENTS,
        "bank_res": [
            [(88.0, 2.1, 1.05), (260.0, 2.6, 0.96), (720.0, 3.1, 0.80), (1540.0, 3.5, 0.42)],
            [(100.0, 2.2, 1.00), (290.0, 2.7, 0.90), (800.0, 3.2, 0.72), (1680.0, 3.6, 0.38)],
        ],
        "bank_echo_ms": [4.4, 3.6],
        "bank_delay_ms": [0.0, 1.5],
        "tau": 0.0066,
        "hp": 40.0,
        "lp": [2400.0, 3400.0, 4700.0, 6600.0, 9000.0],
        "rasp_hz": 1600.0,
        "sub_gain": 0.24,
        "harm_weights": [(0.5, 0.24), (1.0, 0.86), (2.0, 0.48)],
        "intake": 0.36,
        "intake_band": (280.0, 3000.0),
        "mech": 0.12,
        "mech_band": (2000.0, 6200.0),
        "idle_lump": 0.10,
        "extras": {"supercharger": {"ratio": 28.0, "gain": 0.42}},
    },
    "v8_highrev": {
        "pulses_per_720": 8,
        "events": CROSSPLANE_V8_EVENTS,
        "bank_res": [
            [(148.0, 2.8, 1.05), (460.0, 3.5, 0.92), (1320.0, 4.2, 0.72), (2850.0, 4.8, 0.38)],
            [(162.0, 2.9, 1.00), (505.0, 3.6, 0.88), (1440.0, 4.3, 0.66), (3050.0, 4.9, 0.34)],
        ],
        "bank_echo_ms": [2.8, 2.4],
        "bank_delay_ms": [0.0, 0.8],
        "tau": 0.0042,
        "hp": 50.0,
        "lp": [2500.0, 3500.0, 4900.0, 7000.0, 9600.0],
        "rasp_hz": 2350.0,
        "sub_gain": 0.24,
        "harm_weights": [(0.5, 0.16), (1.0, 0.88), (2.0, 0.50), (3.0, 0.26)],
        "intake": 0.50,
        "intake_band": (340.0, 4200.0),
        "mech": 0.14,
        "mech_band": (2400.0, 7000.0),
        "idle_lump": 0.05,
        "extras": {},
    },
    "v8_flatplane": {
        "pulses_per_720": 8,
        "events": _even_dual(8, [1.0, 0.98, 0.99, 0.98], [0.99, 0.97, 1.0, 0.98]),
        "bank_res": [
            [(210.0, 3.4, 1.00), (680.0, 4.2, 0.94), (1950.0, 5.0, 0.80), (4100.0, 5.4, 0.44)],
            [(224.0, 3.5, 0.96), (720.0, 4.3, 0.90), (2060.0, 5.1, 0.76), (4300.0, 5.5, 0.40)],
        ],
        "bank_echo_ms": [2.0, 2.2],
        "bank_delay_ms": [0.0, 0.5],
        "tau": 0.0032,
        "hp": 62.0,
        "lp": [3200.0, 4400.0, 6200.0, 8600.0, 11600.0],
        "rasp_hz": 3050.0,
        "sub_gain": 0.18,
        "harm_weights": [(1.0, 0.84), (2.0, 0.60), (3.0, 0.38), (4.0, 0.18)],
        "intake": 0.54,
        "intake_band": (460.0, 5000.0),
        "mech": 0.16,
        "mech_band": (2800.0, 8200.0),
        "idle_lump": 0.02,
        "extras": {},
    },
    "v10_exotic": {
        "pulses_per_720": 10,
        "events": EXOTIC_V10_EVENTS,
        "bank_res": [
            [(235.0, 3.8, 0.98), (790.0, 4.8, 0.96), (2250.0, 5.5, 0.82), (4500.0, 6.0, 0.46)],
            [(255.0, 3.9, 0.94), (845.0, 4.9, 0.92), (2400.0, 5.6, 0.78), (4750.0, 6.0, 0.42)],
        ],
        "bank_echo_ms": [1.8, 2.1],
        "bank_delay_ms": [0.0, 0.6],
        "tau": 0.0030,
        "hp": 66.0,
        "lp": [3400.0, 4700.0, 6500.0, 9000.0, 12000.0],
        "rasp_hz": 3250.0,
        "sub_gain": 0.20,
        "harm_weights": [(0.5, 0.20), (1.0, 0.86), (1.5, 0.28), (2.0, 0.60), (3.0, 0.34)],
        "intake": 0.52,
        "intake_band": (520.0, 5400.0),
        "mech": 0.15,
        "mech_band": (3000.0, 8600.0),
        "idle_lump": 0.04,
        "extras": {},
    },
    "v10_muscle": {
        "pulses_per_720": 10,
        "events": ODD_V10_EVENTS,
        "bank_res": [
            [(84.0, 2.0, 1.40), (225.0, 2.5, 1.00), (610.0, 2.9, 0.58), (1380.0, 3.2, 0.26)],
            [(102.0, 2.1, 1.28), (270.0, 2.6, 0.90), (720.0, 3.0, 0.52), (1560.0, 3.3, 0.22)],
        ],
        "bank_echo_ms": [4.8, 3.8],
        "bank_delay_ms": [0.0, 2.4],
        "tau": 0.0070,
        "hp": 36.0,
        "lp": [1350.0, 1900.0, 2800.0, 4100.0, 5800.0],
        "rasp_hz": 1200.0,
        "sub_gain": 0.36,
        "harm_weights": [(0.5, 0.42), (1.0, 0.92), (1.5, 0.24), (2.0, 0.30)],
        "intake": 0.24,
        "intake_band": (150.0, 2000.0),
        "mech": 0.10,
        "mech_band": (1600.0, 4400.0),
        "idle_lump": 0.14,
        "extras": {},
    },
    "v12_gt": {
        "pulses_per_720": 12,
        "events": _even_dual(12, [1.0, 0.98, 0.99, 0.98, 1.0, 0.99], [0.99, 0.98, 1.0, 0.98, 0.99, 0.97]),
        "bank_res": [
            [(138.0, 2.8, 1.18), (410.0, 3.5, 0.94), (1180.0, 4.0, 0.62), (2550.0, 4.4, 0.30)],
            [(148.0, 2.9, 1.14), (440.0, 3.6, 0.90), (1260.0, 4.1, 0.58), (2700.0, 4.5, 0.28)],
        ],
        "bank_echo_ms": [3.2, 3.6],
        "bank_delay_ms": [0.0, 0.9],
        "tau": 0.0048,
        "hp": 44.0,
        "lp": [2200.0, 3000.0, 4300.0, 6200.0, 8600.0],
        "rasp_hz": 1850.0,
        "sub_gain": 0.28,
        "harm_weights": [(0.5, 0.18), (1.0, 0.94), (2.0, 0.48), (3.0, 0.22)],
        "intake": 0.34,
        "intake_band": (240.0, 3200.0),
        "mech": 0.08,
        "mech_band": (2000.0, 5800.0),
        "idle_lump": 0.015,
        "extras": {},
    },
    "v12_exotic": {
        "pulses_per_720": 12,
        "events": _even_dual(12, [1.0, 0.99, 1.0, 0.99, 1.0, 0.99], [0.99, 1.0, 0.99, 1.0, 0.99, 0.99]),
        "bank_res": [
            [(270.0, 4.2, 0.95), (920.0, 5.2, 0.98), (2650.0, 6.0, 0.86), (5200.0, 6.4, 0.48)],
            [(286.0, 4.3, 0.92), (975.0, 5.3, 0.94), (2800.0, 6.1, 0.82), (5450.0, 6.5, 0.44)],
        ],
        "bank_echo_ms": [1.6, 1.9],
        "bank_delay_ms": [0.0, 0.4],
        "tau": 0.0026,
        "hp": 74.0,
        "lp": [3800.0, 5200.0, 7200.0, 9800.0, 12800.0],
        "rasp_hz": 3600.0,
        "sub_gain": 0.18,
        "harm_weights": [(1.0, 0.84), (2.0, 0.66), (3.0, 0.42), (4.0, 0.22)],
        "intake": 0.56,
        "intake_band": (600.0, 6200.0),
        "mech": 0.16,
        "mech_band": (3400.0, 9200.0),
        "idle_lump": 0.015,
        "extras": {},
    },
    "w16": {
        "pulses_per_720": 16,
        "events": _even_dual(16, [1.0, 0.96, 0.99, 0.95, 1.0, 0.97, 0.98, 0.95], [0.97, 0.95, 0.98, 0.94, 0.97, 0.96, 0.99, 0.94]),
        "bank_res": [
            [(95.0, 2.0, 1.40), (260.0, 2.5, 1.02), (720.0, 3.0, 0.62), (1650.0, 3.5, 0.30)],
            [(106.0, 2.1, 1.32), (290.0, 2.6, 0.96), (800.0, 3.1, 0.58), (1800.0, 3.6, 0.28)],
        ],
        "bank_echo_ms": [4.5, 5.1],
        "bank_delay_ms": [0.0, 1.2],
        "tau": 0.0068,
        "hp": 36.0,
        "lp": [2000.0, 2800.0, 4000.0, 5800.0, 8200.0],
        "rasp_hz": 1400.0,
        "sub_gain": 0.36,
        "harm_weights": [(0.5, 0.32), (1.0, 0.92), (2.0, 0.36)],
        "intake": 0.45,
        "intake_band": (220.0, 3800.0),
        "mech": 0.12,
        "mech_band": (1800.0, 5600.0),
        "idle_lump": 0.02,
        "extras": {"air_rush": 0.52},
    },
    "diesel_truck": {
        "pulses_per_720": 6,
        "events": _even_single(6, [1.0, 0.94, 0.98, 0.92, 0.99, 0.95]),
        "bank_res": [[(74.0, 1.9, 1.10), (210.0, 2.4, 0.90), (680.0, 3.0, 0.78), (1950.0, 3.8, 0.60)]],
        "bank_echo_ms": [5.6],
        "bank_delay_ms": [0.0],
        "tau": 0.0085,
        "hp": 36.0,
        "lp": [2600.0, 2600.0, 2600.0, 2600.0, 2600.0],
        "rasp_hz": 1850.0,
        "sub_gain": 0.24,
        "harm_weights": [(1.0, 0.85), (2.0, 0.44), (3.0, 0.30)],
        "intake": 0.22,
        "intake_band": (240.0, 1800.0),
        "mech": 0.34,
        "mech_band": (1400.0, 4400.0),
        "idle_lump": 0.08,
        "extras": {"diesel_knock": {"gain": 0.82, "fc_hz": 2250.0}},
    },
    "kart_single": {
        "pulses_per_720": 1,
        "events": _even_single(1, [1.0]),
        "bank_res": [[(245.0, 2.8, 1.05), (640.0, 3.4, 0.92), (1650.0, 4.0, 0.72), (3300.0, 4.4, 0.38)]],
        "bank_echo_ms": [1.6],
        "bank_delay_ms": [0.0],
        "tau": 0.0034,
        "hp": 70.0,
        "lp": [2900.0, 2900.0, 2900.0, 2900.0, 2900.0],
        "rasp_hz": 2150.0,
        "sub_gain": 0.22,
        "harm_weights": [(1.0, 0.85), (2.0, 0.55), (3.0, 0.40), (4.0, 0.28)],
        "intake": 0.36,
        "intake_band": (300.0, 3400.0),
        "mech": 0.22,
        "mech_band": (2200.0, 6400.0),
        "idle_lump": 0.12,
        "extras": {},
    },
}


def level_params(li: int) -> dict:
    return {
        "drive_db": [1.2, 3.6, 6.8, 10.8, 15.2][li],
        "lump":     [0.00, 0.02, 0.05, 0.10, 0.17][li],
        "noise":    [0.07, 0.10, 0.14, 0.19, 0.24][li],
        "gain_db":  [-2.4, -1.2, 0.0, 0.9, 1.8][li],
        "rasp_db":  [0.0, 1.4, 3.0, 5.2, 7.4][li],
        "mech":     [0.85, 1.00, 1.20, 1.45, 1.75][li],
    }


def _build_bank_kernel(
    res_list: list[tuple[float, float, float]],
    echo_ms: float,
    tau: float,
    layer_i: int,
    noise_amt: float,
    rng: np.random.Generator,
) -> np.ndarray:
    ker_len = int(0.068 * SR)
    tk = np.arange(ker_len, dtype=np.float64) / SR
    tau_eff = tau * (1.24 if layer_i == 0 else 0.90 if layer_i >= 2 else 1.0)
    ker = np.zeros(ker_len, dtype=np.float64)
    for f, q, g in res_list:
        f_eff = f * (1.0 + 0.07 * layer_i / 3.0)
        ker += g * np.exp(-tk * f_eff / max(q, 0.8) * 0.85) * np.sin(2.0 * math.pi * f_eff * tk)
    echo_i = int(echo_ms * 0.001 * SR)
    if 0 < echo_i < ker_len:
        ker[echo_i:] += 0.30 * ker[:-echo_i]
    ker += noise_amt * rng.standard_normal(ker_len) * np.exp(-tk / (tau_eff * 0.65))
    ker *= np.exp(-tk / (tau_eff * 5.6))
    return ker


def synth_combustion_profile(
    profile: str,
    rpm: float,
    layer_i: int,
    li: int,
    seed_key: str,
    target_s: float = 1.40,
    rival_mode: bool = False,
) -> np.ndarray:
    spec = COMBUSTION_SPECS[profile]
    p = level_params(li)
    rng = dsp.seed_for(seed_key)

    cyc = SR * 120.0 / rpm  # samples per 720-deg cycle
    n_cyc = max(5, round(target_s * SR / cyc))
    L = int(round(n_cyc * cyc))
    # Clamp duration to roughly 1.2 - 1.8 s while keeping exact whole cycles
    while L / SR < 1.20:
        n_cyc += 1
        L = int(round(n_cyc * cyc))
    while L / SR > 1.82 and n_cyc > 4:
        n_cyc -= 1
        L = int(round(n_cyc * cyc))

    fade = min(int(0.055 * SR), L // 4)
    ker_len = int(0.068 * SR)
    N = L + fade + ker_len

    is_idle = layer_i == 0
    lump = (p["lump"] + spec["idle_lump"]) * (2.2 if is_idle else 0.45)

    n_banks = len(spec["bank_res"])
    bank_imps = [np.zeros(N, dtype=np.float64) for _ in range(n_banks)]
    knock_imp = np.zeros(N, dtype=np.float64) if "diesel_knock" in spec["extras"] else None

    t_cyc = 0.0
    cyc_idx = 0
    rotary_braap = float(spec["extras"].get("rotary_braap", 0.0))
    while t_cyc < N - 2:
        lope = 1.0
        if is_idle and lump > 0.03:
            lope = 1.0 + 0.06 * lump * math.sin(2.0 * math.pi * cyc_idx / max(1.0, n_cyc / 2.0))
        if is_idle and rotary_braap > 0.0:
            # Periodic rotary port-overlap braap pulse at idle
            lope *= 0.72 + 0.42 * (1.0 if (cyc_idx % 2 == 0) else 0.45)
        for angle_deg, bank_idx, rel_amp in spec["events"]:
            delay_samp = spec["bank_delay_ms"][bank_idx] * 0.001 * SR
            pos = t_cyc + (angle_deg / 720.0) * cyc + delay_samp
            pos += rng.normal(0.0, cyc * (0.0022 if is_idle else 0.0011))
            if 0.0 <= pos < N - 2:
                amp = rel_amp * lope * (1.0 + rng.normal(0.0, 0.02 + lump * 0.35))
                if is_idle and lump > 0.14 and rng.random() < min(0.32, lump * 0.55):
                    amp *= 0.36
                i0 = int(pos)
                fr = pos - i0
                bank_imps[bank_idx][i0] += amp * (1.0 - fr)
                bank_imps[bank_idx][i0 + 1] += amp * fr
                if knock_imp is not None:
                    knock_imp[i0] += amp * (1.0 - fr)
                    knock_imp[i0 + 1] += amp * fr
        t_cyc += cyc
        cyc_idx += 1

    # Convolve each exhaust bank through its own pipe resonator
    sig = np.zeros(N, dtype=np.float64)
    for b_idx in range(n_banks):
        ker = _build_bank_kernel(
            spec["bank_res"][b_idx],
            spec["bank_echo_ms"][b_idx],
            spec["tau"],
            layer_i,
            p["noise"],
            rng,
        )
        sig += fftconvolve(bank_imps[b_idx], ker)[:N]

    sig_std = float(np.std(sig)) + 1e-6
    t = np.arange(N, dtype=np.float64) / SR
    ff = rpm / 60.0 * spec["pulses_per_720"] / 2.0  # exact firing frequency in Hz

    # Exact integer-cycle firing-order harmonic body
    body = np.zeros(N, dtype=np.float64)
    for mult, wt in spec["harm_weights"]:
        # Snap to exact loop-periodic frequency (n_cyc cycles in L samples)
        f_exact = mult * ff
        ph = rng.uniform(0.0, 2.0 * math.pi)
        body += wt * np.sin(2.0 * math.pi * f_exact * t + ph)
    body *= 1.0 + 0.18 * np.sin(2.0 * math.pi * (rpm / 120.0) * t)
    sig += body * spec["sub_gain"] * (sig_std * 1.9 + 0.05)

    # Intake induction noise modulated by firing frequency
    in_lo, in_hi = spec["intake_band"]
    hi_eff = min(SR * 0.44, in_lo + (in_hi - in_lo) * (0.35 + 0.65 * layer_i / 3.0))
    intake = dsp.butter_bp(rng.standard_normal(N), in_lo, max(in_lo + 80.0, hi_eff), order=2)
    mod = 0.62 + 0.38 * np.sin(2.0 * math.pi * ff * t)
    sig += intake * mod * spec["intake"] * (0.20 + 0.72 * layer_i / 3.0) * sig_std

    # Mechanical / valvetrain texture
    m_lo, m_hi = spec["mech_band"]
    mech_nz = dsp.butter_bp(rng.standard_normal(N), m_lo, m_hi, order=2)
    sig += mech_nz * spec["mech"] * p["mech"] * (0.22 + 0.40 * layer_i / 3.0) * sig_std

    # Special profile-specific physical mechanisms
    extras = spec["extras"]
    if "supercharger" in extras:
        sc = extras["supercharger"]
        # Roots/twin-screw whine: proportional to engine RPM, snapped to loop period
        sc_hz = (rpm / 60.0) * sc["ratio"]
        sc_hz = round(sc_hz * (L / SR)) / (L / SR)
        sc_lvl = sc["gain"] * (0.25 + 0.85 * layer_i / 3.0) * (1.0 + 0.18 * li)
        sc_sig = (
            0.78 * np.sin(2.0 * math.pi * sc_hz * t)
            + 0.26 * np.sin(2.0 * math.pi * 2.0 * sc_hz * t + 0.6)
        )
        sig += sc_sig * sc_lvl * sig_std * 1.4

    if "diesel_knock" in extras and knock_imp is not None:
        dk = extras["diesel_knock"]
        tk_k = np.arange(int(0.012 * SR), dtype=np.float64) / SR
        fc_k = dk["fc_hz"]
        knock_ker = (
            np.sin(2.0 * math.pi * fc_k * tk_k) * np.exp(-tk_k / 0.0018)
            + 0.55 * np.sin(2.0 * math.pi * (fc_k * 1.42) * tk_k) * np.exp(-tk_k / 0.0012)
        )
        knock = fftconvolve(knock_imp, knock_ker)[:N]
        knock_scale = dk["gain"] * (1.25 if is_idle else 0.85)
        sig += knock * knock_scale * (sig_std / (float(np.std(knock)) + 1e-6))

    if "flat6_clatter" in extras:
        # Distinctive hollow air-cooled / dry-sump flat-6 mechanical clatter
        cl_rate = round(ff * 2.0 * (L / SR)) / (L / SR)
        clatter = dsp.butter_bp(rng.standard_normal(N), 1800.0, 5200.0, order=2)
        clatter *= 0.5 + 0.5 * np.maximum(0.0, np.sin(2.0 * math.pi * cl_rate * t))
        sig += clatter * extras["flat6_clatter"] * (0.65 if is_idle else 0.45) * sig_std

    if "air_rush" in extras:
        # Massive W16 broadband intake/cooling air rush (no whistle!)
        rush = dsp.butter_bp(rng.standard_normal(N), 420.0, 3200.0 + 1800.0 * layer_i / 3.0, order=2)
        sig += rush * extras["air_rush"] * (0.28 + 0.82 * layer_i / 3.0) * sig_std

    # Filtering, saturation, phone-speaker clarity, compression
    sig = dsp.butter_hp(sig, spec["hp"], order=2)
    lp_cut = spec["lp"][li] * (1.0 + 0.34 * layer_i / 3.0)
    if rival_mode:
        lp_cut *= 0.72
    sig = dsp.butter_lp(sig, lp_cut, order=3)
    sig = sig / (float(np.max(np.abs(sig))) + 1e-9)
    sig = dsp.soft_saturate(sig, p["drive_db"] + 1.6 * layer_i)
    sig = dsp.peaking_eq(sig, spec["rasp_hz"], p["rasp_db"] + 1.2, q=1.35)
    # Gentle presence shelf/peak so even low V8/diesel profiles stay audible on phone speakers
    sig = dsp.peaking_eq(sig, 850.0, 1.8, q=0.9)
    sig = dsp.butter_lp(sig, min(lp_cut * 1.45, 16000.0), order=2)
    sig = dsp.compress(sig, threshold_db=-15.0, ratio=3.0, attack_ms=2.5, release_ms=65.0)

    out = dsp.crossfade_loop(sig, L, fade)
    # Circularly align loop boundary to a quiet zero-crossing so Vorbis framing has minimal seam
    idx = int(np.argmin(np.abs(out) + np.abs(np.roll(out, 1))))
    out = np.roll(out, -idx)
    # Consistent loudness target across all combustion profiles for same (layer, level)
    layer_gain = [-4.0, -1.4, 0.0, 1.0][layer_i]
    g_db = p["gain_db"] + layer_gain + (-2.4 if rival_mode else 0.0)
    return dsp.norm_rms(out, target_rms_db=-16.8 + g_db, ceiling_db=-1.2)


def synth_electric_profile(
    profile: str,
    rpm: float,
    layer_i: int,
    li: int,
    seed_key: str,
    target_s: float = 1.40,
    rival_mode: bool = False,
) -> np.ndarray:
    p = level_params(li)
    rng = dsp.seed_for(seed_key)
    hyper = profile == "electric_hyper"

    # Motor fundamental frequency
    base = (48.0 + rpm / 60.0 * 1.85) if hyper else (32.0 + rpm / 60.0 * 1.35)
    n_cyc = max(8, round(target_s * base))
    L = int(round(n_cyc / base * SR))
    while L / SR < 1.20:
        n_cyc += 1
        L = int(round(n_cyc / base * SR))
    while L / SR > 1.80 and n_cyc > 6:
        n_cyc -= 1
        L = int(round(n_cyc / base * SR))

    fade = min(int(0.05 * SR), L // 4)
    N = L + fade
    t = np.arange(N, dtype=np.float64) / SR
    dur = L / SR

    sig = np.zeros(N, dtype=np.float64)
    if not hyper:
        # Quiet, smooth single/dual-motor whine
        harmonics = [
            (1.0, 1.00),
            (2.0, 0.36),
            (3.0, 0.22 + 0.06 * li),
            (4.0, 0.10),
            (6.0, 0.05 + 0.03 * li),
        ]
        for h, g in harmonics:
            f_h = round(base * h * dur) / dur
            sig += g * np.sin(2.0 * math.pi * f_h * t + rng.uniform(0.0, 2.0 * math.pi))
        inv_hz = round((2600.0 + 420.0 * li - 260.0 * layer_i) * dur) / dur
        sig += (0.035 + 0.01 * li) * np.sin(2.0 * math.pi * inv_hz * t)
        air = dsp.butter_bp(rng.standard_normal(N), 220.0, 1000.0 + 1200.0 * layer_i, order=2)
        sig += air * (0.02 + 0.04 * layer_i / 3.0)
    else:
        # Multi-motor hyper EV: 3 slightly detuned motor fundamentals + hard gear whine
        for ratio_m, g_m in [(1.0, 0.80), (1.032, 0.55), (1.50, 0.42)]:
            f_m = round(base * ratio_m * dur) / dur
            sig += g_m * np.sin(2.0 * math.pi * f_m * t + rng.uniform(0.0, 2.0 * math.pi))
            sig += (g_m * 0.42) * np.sin(2.0 * math.pi * (2.0 * f_m) * t + rng.uniform(0.0, 2.0 * math.pi))
            sig += (g_m * 0.26) * np.sin(2.0 * math.pi * (3.0 * f_m) * t + rng.uniform(0.0, 2.0 * math.pi))
        # Prominent straight-cut / helical reduction gear whine
        gear1 = round(base * 6.5 * dur) / dur
        gear2 = round(base * 9.25 * dur) / dur
        sig += (0.28 + 0.045 * li) * np.sin(2.0 * math.pi * gear1 * t)
        sig += (0.14 + 0.03 * li) * np.sin(2.0 * math.pi * gear2 * t)
        inv_hz = round((3600.0 + 620.0 * li - 320.0 * layer_i) * dur) / dur
        sig += (0.09 + 0.02 * li) * np.sin(2.0 * math.pi * inv_hz * t) * (1.0 + 0.45 * np.sin(2.0 * math.pi * base * t))
        air = dsp.butter_bp(rng.standard_normal(N), 400.0, 2200.0 + 2000.0 * layer_i, order=2)
        sig += air * (0.04 + 0.08 * layer_i / 3.0)

    sig = dsp.butter_hp(sig, 55.0, order=2)
    lp = ((5800.0 + 2400.0 * li) if hyper else (3600.0 + 1800.0 * li)) * (0.75 if rival_mode else 1.0)
    sig = dsp.butter_lp(sig, lp, order=3)
    if hyper:
        sig = dsp.soft_saturate(sig, 2.5 + 1.8 * li)
    elif li >= 3:
        sig = dsp.soft_saturate(sig, 1.5 + 1.5 * (li - 3))
    sig = dsp.compress(sig, threshold_db=-14.0, ratio=2.2)

    out = dsp.crossfade_loop(sig, L, fade)
    # Circularly align loop boundary to a quiet zero-crossing so Vorbis framing has minimal seam
    idx = int(np.argmin(np.abs(out) + np.abs(np.roll(out, 1))))
    out = np.roll(out, -idx)
    layer_gain = [-5.0, -2.0, -0.4, 0.6][layer_i]
    base_offset = -1.8 if hyper else -4.2
    g_db = p["gain_db"] + base_offset + layer_gain + (-2.4 if rival_mode else 0.0)
    return dsp.norm_rms(out, target_rms_db=-16.8 + g_db, ceiling_db=-1.2)


# ---------------------------------------------------------------------------
# Encoding / Decoding Helpers (ffmpeg with soundfile fallback)
# ---------------------------------------------------------------------------

def _has_ffmpeg() -> bool:
    return shutil.which("ffmpeg") is not None


def encode_ogg(audio: np.ndarray, ogg_path: Path, quality: float = 1.5) -> None:
    ogg_path.parent.mkdir(parents=True, exist_ok=True)
    if _has_ffmpeg():
        with tempfile.NamedTemporaryFile(suffix=".wav", delete=False) as tf:
            tmp_wav = Path(tf.name)
        try:
            dsp.write_wav(audio, tmp_wav)
            subprocess.run(
                [
                    "ffmpeg", "-loglevel", "error", "-y",
                    "-i", str(tmp_wav),
                    "-ac", "1", "-ar", str(SR),
                    "-c:a", "libvorbis", "-q:a", f"{quality:.2f}",
                    str(ogg_path),
                ],
                check=True,
            )
        finally:
            tmp_wav.unlink(missing_ok=True)
    else:
        import soundfile as sf  # fallback when ffmpeg is absent
        sf.write(str(ogg_path), np.clip(audio, -1.0, 1.0).astype(np.float32), SR, format="OGG", subtype="VORBIS")


def decode_ogg(ogg_path: Path) -> np.ndarray:
    if _has_ffmpeg():
        proc = subprocess.run(
            [
                "ffmpeg", "-loglevel", "error",
                "-i", str(ogg_path),
                "-f", "f32le", "-ac", "1", "-ar", str(SR),
                "pipe:1",
            ],
            capture_output=True,
            check=True,
        )
        return np.frombuffer(proc.stdout, dtype=np.float32).astype(np.float64)
    import soundfile as sf
    data, _ = sf.read(str(ogg_path), dtype="float64")
    return data if data.ndim == 1 else data[:, 0]


# ---------------------------------------------------------------------------
# Generation Pipeline
# ---------------------------------------------------------------------------

def load_engine_config() -> dict:
    return json.loads(DATA_PATH.read_text(encoding="utf-8"))


def generate_profiles(cfg: dict, only: list[str] | None, quality: float) -> None:
    profiles = cfg["profiles"]
    names = only if only else list(profiles.keys())
    for name in names:
        if name not in profiles:
            raise ValueError(f"Unknown profile: {name}")
        pcfg = profiles[name]
        lr = pcfg["layer_rpm"]
        is_elec = bool(pcfg["electric"])
        levels = pcfg["levels"]
        print(f"Generating {name} ({len(levels)} levels)...")

        for lvl in levels:
            li = LEVELS.index(lvl)
            for layer_i, layer_name in enumerate(LAYERS):
                rpm = float(lr[layer_i])
                seed_key = f"eng_v2_{name}_{lvl}_{layer_name}"
                if is_elec:
                    y = synth_electric_profile(name, rpm, layer_i, li, seed_key, target_s=1.40, rival_mode=False)
                else:
                    y = synth_combustion_profile(name, rpm, layer_i, li, seed_key, target_s=1.40, rival_mode=False)
                out_path = OUT_ENGINES / name / lvl / f"{layer_name}.ogg"
                encode_ogg(y, out_path, quality=quality)

        # Rival loop: warmer mid-RPM loop (sport level if available, else stock)
        rival_li = 2 if "sport" in levels else 0
        rival_rpm = float(lr[2])
        rival_seed = f"eng_v2_rival_{name}"
        if is_elec:
            ry = synth_electric_profile(name, rival_rpm, 2, rival_li, rival_seed, target_s=1.40, rival_mode=True)
        else:
            ry = synth_combustion_profile(name, rival_rpm, 2, rival_li, rival_seed, target_s=1.40, rival_mode=True)
        encode_ogg(ry, OUT_ENGINES / "rival" / f"rival_{name}_loop.ogg", quality=quality)


def update_engine_layers_json(cfg: dict) -> None:
    out = {
        "sample_rate": SR,
        "format": "ogg",
        "layers": LAYERS,
        "levels": LEVELS,
        "profiles": {
            name: {
                "layer_rpm": p["layer_rpm"],
                "electric": p["electric"],
                "levels": p["levels"],
            }
            for name, p in cfg["profiles"].items()
        },
    }
    (OUT_ENGINES / "engine_layers.json").write_text(
        json.dumps(out, indent=2) + "\n", encoding="utf-8"
    )


# ---------------------------------------------------------------------------
# Measurement & Verification
# ---------------------------------------------------------------------------

def _expected_fundamental(profile: str, rpm: float, is_elec: bool) -> float:
    if is_elec:
        return (48.0 + rpm / 60.0 * 1.85) if profile == "electric_hyper" else (32.0 + rpm / 60.0 * 1.35)
    return rpm / 60.0 * COMBUSTION_SPECS[profile]["pulses_per_720"] / 2.0


def _band_spectrum(y: np.ndarray, n_bins: int = 48) -> np.ndarray:
    """Log-frequency spectral energy vector (50 Hz .. 8000 Hz) normalized to unit L2 norm."""
    win = np.hanning(len(y))
    spec = np.abs(np.fft.rfft(y * win)) ** 2
    freqs = np.fft.rfftfreq(len(y), 1.0 / SR)
    edges = np.geomspace(50.0, 8000.0, n_bins + 1)
    vec = np.zeros(n_bins, dtype=np.float64)
    for i in range(n_bins):
        mask = (freqs >= edges[i]) & (freqs < edges[i + 1])
        if np.any(mask):
            vec[i] = float(np.mean(spec[mask]))
    vec = np.log1p(vec / (np.mean(vec) + 1e-12) * 10.0)
    norm = float(np.linalg.norm(vec)) + 1e-12
    return vec / norm


def measure_all(cfg: dict) -> dict:
    profiles = cfg["profiles"]
    failures: list[str] = []
    rms_table: dict[tuple[str, str], dict[str, float]] = {}  # (lvl, layer) -> {profile: rms_db}
    seam_max_ratio: dict[str, float] = {}
    phone_ratio: dict[str, float] = {}
    firing_ok: dict[str, tuple[bool, float, float]] = {}
    mid_spectra: dict[str, np.ndarray] = {}
    high_spectra: dict[str, np.ndarray] = {}

    for name, pcfg in profiles.items():
        lr = pcfg["layer_rpm"]
        is_elec = bool(pcfg["electric"])
        levels = pcfg["levels"]
        worst_seam = 0.0
        min_phone = 1.0

        for lvl in levels:
            for layer_i, layer in enumerate(LAYERS):
                path = OUT_ENGINES / name / lvl / f"{layer}.ogg"
                y = decode_ogg(path)
                rms_db = 20.0 * math.log10(float(np.sqrt(np.mean(y ** 2))) + 1e-12)
                peak = float(np.max(np.abs(y)))
                rms_table.setdefault((lvl, layer), {})[name] = rms_db

                if peak >= 0.999:
                    failures.append(f"CLIP: {name}/{lvl}/{layer} peak={peak:.4f}")

                # Loop seam check: compare wrap jump against 99.5th percentile step
                diffs = np.abs(np.diff(y))
                ref_step = float(np.percentile(diffs, 99.5)) + 1e-6
                seam_jump = float(abs(y[0] - y[-1]))
                ratio = seam_jump / ref_step
                worst_seam = max(worst_seam, ratio)
                if ratio > 1.8:
                    failures.append(f"SEAM: {name}/{lvl}/{layer} jump/p99.5={ratio:.2f}")

                # Mid & high layer spectral & firing checks on stock (and sport if present)
                if lvl == "stock" and layer in ("mid", "high"):
                    win = np.hanning(len(y))
                    mag = np.abs(np.fft.rfft(y * win)) ** 2
                    freqs = np.fft.rfftfreq(len(y), 1.0 / SR)
                    if layer == "mid":
                        mid_spectra[name] = _band_spectrum(y)
                        # Firing frequency check (within 3% at 1x, 2x, or 3x fundamental)
                        ff = _expected_fundamental(name, float(lr[layer_i]), is_elec)
                        best_snr = 0.0
                        matched_hz = ff
                        for mult in (1.0, 2.0, 3.0):
                            target = ff * mult
                            if target > SR * 0.45:
                                continue
                            in_band = (freqs >= target * 0.97) & (freqs <= target * 1.03)
                            near_band = (freqs >= target * 0.80) & (freqs <= target * 1.20) & (~in_band)
                            if np.any(in_band) and np.any(near_band):
                                pk_e = float(np.max(mag[in_band]))
                                med_e = float(np.median(mag[near_band])) + 1e-12
                                snr = pk_e / med_e
                                if snr > best_snr:
                                    best_snr = snr
                                    matched_hz = float(freqs[in_band][int(np.argmax(mag[in_band]))])
                        ok = best_snr >= 4.0
                        firing_ok[name] = (ok, ff, best_snr)
                        if not ok:
                            failures.append(f"FIRING: {name} expected {ff:.1f}Hz (best harmonic SNR={best_snr:.1f} at {matched_hz:.1f}Hz)")
                    else:
                        high_spectra[name] = _band_spectrum(y)

                    if not is_elec:
                        total_e = float(np.sum(mag)) + 1e-12
                        phone_e = float(np.sum(mag[(freqs >= 300.0) & (freqs <= 3000.0)]))
                        pr = phone_e / total_e
                        min_phone = min(min_phone, pr)

        # Also check rival loop for seam and clipping
        rpath = OUT_ENGINES / "rival" / f"rival_{name}_loop.ogg"
        ry = decode_ogg(rpath)
        if float(np.max(np.abs(ry))) >= 0.999:
            failures.append(f"CLIP: rival_{name}_loop")
        rdiffs = np.abs(np.diff(ry))
        r_ratio = float(abs(ry[0] - ry[-1])) / (float(np.percentile(rdiffs, 99.5)) + 1e-6)
        worst_seam = max(worst_seam, r_ratio)
        if r_ratio > 1.8:
            failures.append(f"SEAM: rival_{name}_loop jump/p99.5={r_ratio:.2f}")

        seam_max_ratio[name] = worst_seam
        phone_ratio[name] = min_phone
        if not is_elec and min_phone < 0.25:
            failures.append(f"PHONE: {name} 300-3kHz energy ratio={min_phone:.2f} (<0.25)")

    # Loudness consistency check across combustion profiles for each (level, layer)
    loudness_spreads: dict[tuple[str, str], float] = {}
    for (lvl, layer), vals in rms_table.items():
        comb = {k: v for k, v in vals.items() if not profiles[k]["electric"]}
        if len(comb) >= 2:
            spread = max(comb.values()) - min(comb.values())
            loudness_spreads[(lvl, layer)] = spread
            if spread > 2.0:
                hi_k = max(comb, key=comb.get)
                lo_k = min(comb, key=comb.get)
                failures.append(f"LOUDNESS: {lvl}/{layer} spread={spread:.2f} dB ({hi_k}={comb[hi_k]:.1f}, {lo_k}={comb[lo_k]:.1f})")

    # Pairwise spectral similarity (average cosine similarity of mid & high layers)
    names = list(profiles.keys())
    pairs: list[tuple[float, str, str]] = []
    for i in range(len(names)):
        for j in range(i + 1, len(names)):
            a, b = names[i], names[j]
            sim_m = float(np.dot(mid_spectra[a], mid_spectra[b]))
            sim_h = float(np.dot(high_spectra[a], high_spectra[b]))
            sim = 0.5 * (sim_m + sim_h)
            pairs.append((sim, a, b))
    pairs.sort(reverse=True)
    for sim, a, b in pairs[:10]:
        if sim > 0.985:
            failures.append(f"SIMILAR: {a} vs {b} cosine={sim:.4f} (>0.985)")

    # Folder size check
    total_bytes = sum(p.stat().st_size for p in OUT_ENGINES.rglob("*") if p.is_file() and p.suffix != ".import")
    total_mb = total_bytes / (1024 * 1024)
    if total_mb > 8.0:
        failures.append(f"SIZE: engines folder is {total_mb:.2f} MB (>8.0 MB)")

    return {
        "failures": failures,
        "rms_table": rms_table,
        "loudness_spreads": loudness_spreads,
        "seam_max_ratio": seam_max_ratio,
        "phone_ratio": phone_ratio,
        "firing_ok": firing_ok,
        "closest_pairs": pairs[:10],
        "total_mb": total_mb,
    }


def write_report(cfg: dict, m: dict) -> None:
    REPORT_PATH.parent.mkdir(parents=True, exist_ok=True)
    lines = [
        "# Engine Sounds Measurement Report",
        "",
        f"- **Profiles**: {len(cfg['profiles'])}",
        f"- **Cars mapped**: {len(cfg['cars'])}",
        f"- **Engines folder size (excl. `.import`)**: {m['total_mb']:.2f} MB (limit: 8.00 MB)",
        f"- **Open failures**: {len(m['failures'])}",
        "",
    ]
    if m["failures"]:
        lines.append("## Open Failures")
        lines.append("")
        for f in m["failures"]:
            lines.append(f"- {f}")
        lines.append("")
    else:
        lines.append("## Status")
        lines.append("")
        lines.append("All measurement checks passed with zero open failures.")
        lines.append("")

    lines.append("## Per-Profile Measurements")
    lines.append("")
    lines.append("| Profile | Expected Mid Freq (Hz) | Harmonic SNR | Max Seam Ratio | 300–3kHz Ratio | Stock Mid RMS (dB) |")
    lines.append("|---|---:|---:|---:|---:|---:|")
    for name in cfg["profiles"]:
        ok, ff, snr = m["firing_ok"][name]
        seam = m["seam_max_ratio"][name]
        phone = m["phone_ratio"][name]
        rms = m["rms_table"][("stock", "mid")][name]
        phone_s = "N/A (EV)" if cfg["profiles"][name]["electric"] else f"{phone:.2f}"
        lines.append(f"| `{name}` | {ff:.1f} | {snr:.1f}x | {seam:.2f} | {phone_s} | {rms:.2f} |")
    lines.append("")

    lines.append("## Loudness Spread Across Combustion Profiles (limit: 2.0 dB)")
    lines.append("")
    lines.append("| Level | Layer | Spread (dB) |")
    lines.append("|---|---|---:|")
    for (lvl, layer), sp in sorted(m["loudness_spreads"].items()):
        lines.append(f"| `{lvl}` | `{layer}` | {sp:.2f} |")
    lines.append("")

    lines.append("## 10 Closest Profile Pairs (Mid+High Normalized Log-Spectrum Cosine)")
    lines.append("")
    lines.append("| Rank | Profile A | Profile B | Cosine Similarity |")
    lines.append("|---:|---|---|---:|")
    for idx, (sim, a, b) in enumerate(m["closest_pairs"], 1):
        lines.append(f"| {idx} | `{a}` | `{b}` | {sim:.4f} |")
    lines.append("")

    REPORT_PATH.write_text("\n".join(lines), encoding="utf-8")
    print(f"Wrote {REPORT_PATH} ({len(m['failures'])} open failures, {m['total_mb']:.2f} MB)")


# ---------------------------------------------------------------------------
# Audition WAVs + Offline index.html
# ---------------------------------------------------------------------------

def _render_sweep_segment(profile: str, lr: list[float], lvl: str) -> np.ndarray:
    """Render idle -> 3 upshift sweeps -> lift-off by crossfading the 4 OGG layers."""
    layers = [decode_ogg(OUT_ENGINES / profile / lvl / f"{l}.ogg") for l in LAYERS]
    dur_s = 7.4
    n_out = int(dur_s * SR)
    t = np.arange(n_out, dtype=np.float64) / SR

    r0, r3 = float(lr[0]), float(lr[3])
    rpm_env = np.empty(n_out, dtype=np.float64)
    thr_env = np.ones(n_out, dtype=np.float64)

    for i, ts in enumerate(t):
        if ts < 1.0:
            rpm_env[i] = r0
            thr_env[i] = 0.25
        elif ts < 2.6:
            f = (ts - 1.0) / 1.6
            rpm_env[i] = r0 + (r3 - r0) * (f ** 0.85)
        elif ts < 4.2:
            f = (ts - 2.6) / 1.6
            rpm_env[i] = (r0 + 0.42 * (r3 - r0)) + 0.58 * (r3 - r0) * (f ** 0.85)
        elif ts < 5.8:
            f = (ts - 4.2) / 1.6
            rpm_env[i] = (r0 + 0.50 * (r3 - r0)) + 0.50 * (r3 - r0) * (f ** 0.85)
        else:
            f = min(1.0, (ts - 5.8) / 1.6)
            rpm_env[i] = r3 - (r3 - r0) * (1.0 - (1.0 - f) ** 2)
            thr_env[i] = 0.15

    # Integrate pitch phase per layer and equal-power crossfade just like EngineAudio
    out = np.zeros(n_out, dtype=np.float64)
    for li_idx in range(4):
        src = layers[li_idx]
        slen = len(src)
        pitch = np.clip(rpm_env / float(lr[li_idx]), 0.5, 2.0)
        pos = np.cumsum(pitch) % slen
        i0 = pos.astype(np.int64)
        fr = pos - i0
        samp = src[i0] * (1.0 - fr) + src[(i0 + 1) % slen] * fr

        # Equal-power crossfade weights matching EngineAudio._weights()
        w = np.zeros(n_out, dtype=np.float64)
        if li_idx == 0:
            w[rpm_env <= lr[0]] = 1.0
            m = (rpm_env > lr[0]) & (rpm_env <= lr[1])
            w[m] = np.cos(((rpm_env[m] - lr[0]) / (lr[1] - lr[0])) * math.pi * 0.5)
        elif li_idx == 3:
            w[rpm_env >= lr[3]] = 1.0
            m = (rpm_env >= lr[2]) & (rpm_env < lr[3])
            w[m] = np.sin(((rpm_env[m] - lr[2]) / (lr[3] - lr[2])) * math.pi * 0.5)
        else:
            m1 = (rpm_env >= lr[li_idx - 1]) & (rpm_env <= lr[li_idx])
            w[m1] = np.sin(((rpm_env[m1] - lr[li_idx - 1]) / (lr[li_idx] - lr[li_idx - 1])) * math.pi * 0.5)
            m2 = (rpm_env > lr[li_idx]) & (rpm_env <= lr[li_idx + 1])
            w[m2] = np.cos(((rpm_env[m2] - lr[li_idx]) / (lr[li_idx + 1] - lr[li_idx])) * math.pi * 0.5)

        out += samp * w

    load_gain = 10.0 ** ((-5.0 * (1.0 - thr_env)) / 20.0)
    out *= load_gain * dsp.env_ar(n_out, 0.02, 0.08)
    return out


def build_audition(cfg: dict, only: list[str] | None = None) -> None:
    AUDITION_DIR.mkdir(parents=True, exist_ok=True)
    profiles = cfg["profiles"]
    names = only if only else list(profiles.keys())

    # Build in-game car names (never real car/brand names!)
    makers = {m["id"]: m["name"] for m in json.loads(MAKERS_PATH.read_text(encoding="utf-8")).get("makers", [])} if MAKERS_PATH.exists() else {}
    car_names: dict[int, str] = {}
    for c in json.loads(CARS_PATH.read_text(encoding="utf-8"))["cars"]:
        mk = makers.get(c.get("maker", ""), "")
        car_names[int(c["id"])] = f"{mk} {c['name']}".strip()
    for s in json.loads(SPECIALS_PATH.read_text(encoding="utf-8"))["vehicles"]:
        car_names[int(s["id"])] = str(s["name"])

    for name in names:
        pcfg = profiles[name]
        lr = pcfg["layer_rpm"]
        seg_stock = _render_sweep_segment(name, lr, "stock")
        if "pro" in pcfg["levels"]:
            gap = np.zeros(int(0.45 * SR), dtype=np.float64)
            seg_pro = _render_sweep_segment(name, lr, "pro")
            full = np.concatenate([seg_stock, gap, seg_pro])
        else:
            full = seg_stock
        dsp.write_wav(dsp.norm_peak(full, -1.5), AUDITION_DIR / f"{name}.wav")

    # Always write full index.html for all profiles
    by_prof: dict[str, list[str]] = {k: [] for k in profiles}
    for cid_str, info in sorted(cfg["cars"].items(), key=lambda kv: int(kv[0])):
        by_prof[info["profile"]].append(car_names.get(int(cid_str), f"Car #{cid_str}"))

    cards = []
    for name, pcfg in profiles.items():
        desc = PROFILE_DESC.get(name, "")
        cars_list = ", ".join(by_prof[name])
        lr = [int(x) for x in pcfg["layer_rpm"]]
        lvls = "Stock only" if len(pcfg["levels"]) == 1 else "Stock -> Pro"
        cards.append(
            f"""<div class="card">
  <div class="head">
    <h2>{html.escape(name)}</h2>
    <span class="badge">{lr[0]}–{lr[3]} RPM · {lvls}</span>
  </div>
  <p class="desc">{html.escape(desc)}</p>
  <audio controls preload="none" src="{html.escape(name)}.wav"></audio>
  <p class="cars"><strong>Vehicles ({len(by_prof[name])}):</strong> {html.escape(cars_list)}</p>
</div>"""
        )

    page = f"""<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<title>DriftLine Engine Sound Audition</title>
<style>
  body {{ font-family: system-ui, -apple-system, sans-serif; background: #11141a; color: #e8ecf2; margin: 0; padding: 24px; }}
  h1 {{ margin-top: 0; font-size: 24px; }}
  .sub {{ color: #9aa4b2; margin-bottom: 20px; }}
  .grid {{ display: grid; grid-template-columns: repeat(auto-fill, minmax(340px, 1fr)); gap: 16px; }}
  .card {{ background: #1b2029; border: 1px solid #2b3240; border-radius: 10px; padding: 14px 16px; }}
  .head {{ display: flex; justify-content: space-between; align-items: baseline; gap: 8px; }}
  .head h2 {{ margin: 0; font-size: 17px; color: #7dd3fc; }}
  .badge {{ font-size: 12px; color: #9aa4b2; }}
  .desc {{ margin: 6px 0 10px; font-size: 14px; color: #d5dce6; }}
  audio {{ width: 100%; height: 36px; }}
  .cars {{ margin: 10px 0 0; font-size: 12px; color: #9aa4b2; line-height: 1.45; }}
</style>
</head>
<body>
  <h1>DriftLine Engine Sound Audition (26 Profiles)</h1>
  <p class="sub">Each clip plays: idle, 3 upshift rev sweeps, and lift-off — first at <strong>Stock</strong>, then at <strong>Pro</strong> (Stock only for diesel_truck and kart_single).</p>
  <div class="grid">
    {''.join(cards)}
  </div>
</body>
</html>
"""
    (AUDITION_DIR / "index.html").write_text(page, encoding="utf-8")
    print(f"Wrote audition WAVs and {AUDITION_DIR / 'index.html'}")


def main() -> int:
    ap = argparse.ArgumentParser(description="Generate DriftLine procedural engine profiles.")
    ap.add_argument("--only", action="append", help="Generate only the specified profile(s).")
    ap.add_argument("--audition", action="store_true", help="Generate audition WAVs and index.html.")
    ap.add_argument("--check", action="store_true", help="Run acoustic measurements and write report.")
    ap.add_argument("--no-gen", action="store_true", help="Skip generating OGGs (useful with --check/--audition).")
    ap.add_argument("--ogg-quality", type=float, default=1.2, help="Vorbis quality (-q:a), default 1.2.")
    args = ap.parse_args()

    cfg = load_engine_config()
    if not args.no_gen:
        generate_profiles(cfg, args.only, args.ogg_quality)
        update_engine_layers_json(cfg)
    if args.check:
        m = measure_all(cfg)
        write_report(cfg, m)
    if args.audition:
        build_audition(cfg, args.only)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
