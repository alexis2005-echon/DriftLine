"""Generates DRIFTLINE's placeholder sounds into assets/audio/*.wav (numpy + wave only, no other dependencies).
Everything is synthesised here: no third-party or copyrighted audio. The game looks sounds up by file name
(ogg first, then wav), so final audio can be dropped in under the same names without code changes.

Run:  python tools/gen_audio.py
"""
import os
import wave

import numpy as np

SR = 22050
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "audio")
RNG = np.random.default_rng(20261220)


def t(seconds):
    return np.arange(int(SR * seconds)) / SR


def save(name, x, peak=0.8):
    x = np.asarray(x, dtype=np.float64)
    m = np.max(np.abs(x))
    if m > 0:
        x = x / m * peak
    pcm = (np.clip(x, -1, 1) * 32767).astype(np.int16)
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(pcm.tobytes())
    print("wrote %-16s %5.2f s  %4d KB" % (name + ".wav", len(x) / SR, len(pcm) * 2 // 1024))


def env(n, attack=0.005, release=0.05):
    e = np.ones(n)
    a = max(1, int(SR * attack))
    r = max(1, int(SR * release))
    e[:a] = np.linspace(0, 1, a)
    e[-r:] = np.minimum(e[-r:], np.linspace(1, 0, r))
    return e


def tone(freq, dur, decay=8.0, kind="sine"):
    x = t(dur)
    ph = 2 * np.pi * freq * x
    w = np.sin(ph) if kind == "sine" else (2 * ((freq * x) % 1.0) - 1)
    return w * np.exp(-decay * x) * env(len(x), 0.002, 0.01)


def lowpass_noise(n, cutoff_start, cutoff_end):
    noise = RNG.standard_normal(n)
    spec = np.fft.rfft(noise)
    freqs = np.fft.rfftfreq(n, 1 / SR)
    cut = np.linspace(cutoff_start, cutoff_end, len(freqs))
    spec *= 1.0 / (1.0 + (freqs / np.maximum(cut, 1.0)) ** 4)
    return np.fft.irfft(spec, n)


def bandpass_noise(n, lo, hi):
    noise = RNG.standard_normal(n)
    spec = np.fft.rfft(noise)
    freqs = np.fft.rfftfreq(n, 1 / SR)
    spec[(freqs < lo) | (freqs > hi)] = 0
    return np.fft.irfft(spec, n)


# --- loops -------------------------------------------------------------------------

def engine_loop():
    # 1.0 s, 70 Hz fundamental = exactly 70 cycles, so the loop is seamless. Pitch is changed at run time.
    x = t(1.0)
    f0 = 70.0
    y = np.zeros_like(x)
    for k in range(1, 10):
        y += np.sin(2 * np.pi * f0 * k * x + 0.3 * k) / k ** 1.1
    y *= 0.75 + 0.25 * np.sin(2 * np.pi * 35.0 * x)       # firing pulses (35 whole cycles)
    y += 0.05 * np.sin(2 * np.pi * 140.0 * x * 1.5)
    save("engine_loop", y, 0.7)


def skid_loop():
    n = SR
    base = bandpass_noise(n + SR // 4, 1500, 5200)
    fade = SR // 4
    # crossfade the tail into the head so the loop has no click
    out = base[:n].copy()
    out[:fade] = out[:fade] * np.linspace(0, 1, fade) + base[n:n + fade] * np.linspace(1, 0, fade)
    out *= 0.8 + 0.2 * np.sin(2 * np.pi * 11.0 * t(1.0))
    save("skid_loop", out, 0.6)


# --- one-shots -----------------------------------------------------------------------

def boost():
    n = int(SR * 0.9)
    x = t(0.9)
    wind = lowpass_noise(n, 300, 6000) * np.linspace(0.2, 1.0, n) ** 1.5
    sweep = np.sin(2 * np.pi * np.cumsum(np.linspace(180, 900, n)) / SR) * 0.4
    save("boost", (wind + sweep) * np.exp(-1.8 * x) * env(n, 0.03, 0.2), 0.8)


def ui_click():
    save("ui_click", tone(1900, 0.06, 55) + 0.4 * tone(950, 0.06, 55), 0.6)


def ui_confirm():
    save("ui_confirm", np.concatenate([tone(660, 0.09, 12), tone(990, 0.14, 10)]), 0.65)


def ui_back():
    save("ui_back", np.concatenate([tone(880, 0.07, 14), tone(587, 0.12, 11)]), 0.6)


def coin():
    a = tone(1320, 0.07, 6, "sine")
    b = tone(1760, 0.3, 7, "sine")
    save("coin", np.concatenate([a, b]), 0.65)


def finish():
    notes = [523.25, 659.25, 783.99, 1046.5]
    x = np.concatenate([tone(f, 0.16, 5) for f in notes] + [tone(1046.5, 0.5, 3.5) + 0.5 * tone(1318.5, 0.5, 3.5)])
    save("finish", x, 0.7)


def wall_hit():
    n = int(SR * 0.35)
    x = t(0.35)
    thud = np.sin(2 * np.pi * np.cumsum(np.linspace(140, 45, n)) / SR) * np.exp(-14 * x)
    crunch = lowpass_noise(n, 5000, 400) * np.exp(-18 * x) * 0.7
    save("wall_hit", (thud + crunch) * env(n, 0.002, 0.08), 0.85)


def respawn():
    n = int(SR * 0.4)
    x = t(0.4)
    sweep = np.sin(2 * np.pi * np.cumsum(np.linspace(300, 1200, n)) / SR) * np.exp(-5 * x) * 0.6
    save("respawn", sweep * env(n, 0.01, 0.12), 0.6)


def roulette_tick():
    save("roulette_tick", tone(1100, 0.035, 90, "saw") * 0.5 + tone(550, 0.035, 90), 0.6)


def roulette_win():
    notes = [392.0, 493.88, 587.33, 783.99, 987.77, 1174.66]
    x = np.concatenate([tone(f, 0.11, 6) for f in notes])
    shimmer = tone(2349, 0.7, 4) * 0.35
    tail = np.zeros(len(x) + len(shimmer))
    tail[: len(x)] += x
    tail[len(x) - SR // 10 : len(x) - SR // 10 + len(shimmer)] += shimmer
    save("roulette_win", tail, 0.7)


# --- music loops: 16 s each at 120 BPM (8 bars) so the loop point is on a bar line ----------

def chord_pad(freqs, dur, vol):
    x = t(dur)
    y = sum(np.sin(2 * np.pi * f * x) + 0.4 * np.sin(2 * np.pi * 2 * f * x + 0.7) for f in freqs) / len(freqs)
    return y * vol * env(len(x), 0.4, 0.5)


def menu_track(name, chords, bar=2.0, arp_gain=0.35, arp_octave=2):
    seq = []
    for i in range(8):
        c = chords[i % 4]
        pad = chord_pad(c, bar, 0.5)
        bass = tone(c[0] / 2, bar, 1.5) * 0.6
        arp = np.zeros_like(pad)
        step = bar / 8.0
        for q in range(8):   # eighth-note arpeggio
            seg = tone(c[q % 3] * arp_octave, step, 6) * arp_gain
            a = int(q * step * SR)
            arp[a : a + len(seg)] += seg[: len(arp) - a]
        seq.append(pad + bass + arp)
    save(name, np.concatenate(seq), 0.45)


def music_menu():
    menu_track("music_menu", [(220.0, 261.63, 329.63), (174.61, 220.0, 261.63), (261.63, 329.63, 392.0), (196.0, 246.94, 293.66)])


def music_garage():   # slow, warm, few notes
    menu_track("music_garage", [(196.0, 246.94, 293.66), (164.81, 207.65, 246.94), (220.0, 261.63, 329.63), (146.83, 185.0, 220.0)], bar=2.8, arp_gain=0.22)


def music_shop():   # bright and bouncy
    menu_track("music_shop", [(261.63, 329.63, 392.0), (293.66, 369.99, 440.0), (349.23, 440.0, 523.25), (392.0, 493.88, 587.33)], bar=1.6, arp_gain=0.4, arp_octave=3)


def music_quests():   # darker, tense
    menu_track("music_quests", [(185.0, 220.0, 277.18), (164.81, 196.0, 246.94), (174.61, 207.65, 261.63), (155.56, 185.0, 233.08)], bar=2.2, arp_gain=0.3)


def music_race():
    beat = 0.5
    bars = 8
    n = int(SR * beat * 4 * bars)
    y = np.zeros(n)
    kick_t = t(0.22)
    kick = np.sin(2 * np.pi * (45 + 120 * np.exp(-30 * kick_t)) * kick_t) * np.exp(-12 * kick_t)
    hat = bandpass_noise(int(SR * 0.05), 6000, 9500) * np.exp(-60 * t(0.05)[: int(SR * 0.05)]) * 0.25
    roots = [110.0, 110.0, 130.81, 98.0]
    for b in range(bars * 4):
        s = int(b * beat * SR)
        y[s : s + len(kick)] += kick * 0.9
        h = s + int(beat * SR / 2)
        y[h : h + len(hat)] += hat
    for bar in range(bars):
        root = roots[bar % 4]
        for e in range(8):   # driving bass eighths
            s = int((bar * 2.0 + e * 0.25) * SR)
            seg = tone(root, 0.24, 7, "saw") * 0.28
            y[s : s + len(seg)] += seg[: n - s]
        for q in range(4):   # lead stabs on the off-beats
            s = int((bar * 2.0 + q * 0.5 + 0.25) * SR)
            f = root * 4 * (1.0 if q % 2 == 0 else 1.5)
            seg = tone(f, 0.18, 9) * 0.22
            y[s : s + len(seg)] += seg[: n - s]
    save("music_race", y, 0.5)


def crowd_cheer():
    """ENV-07: a short crowd cheer for a big combo on the Closed Circuit: band-passed noise with a swell, plus clapping."""
    dur = 1.4
    n = int(SR * dur)
    x = t(dur)
    swell = np.minimum(1.0, x / 0.25) * np.exp(-1.6 * np.maximum(x - 0.35, 0))
    roar = bandpass_noise(n, 500, 3200) * swell
    claps = np.zeros(n)
    for _ in range(26):
        s0 = int(RNG.uniform(0.1, 1.1) * SR)
        burst = bandpass_noise(int(SR * 0.03), 1500, 5000) * np.exp(-90 * t(0.03))
        claps[s0 : s0 + len(burst)] += burst[: n - s0] * RNG.uniform(0.3, 0.8)
    save("crowd_cheer", (roar + 0.5 * claps) * env(n, 0.02, 0.4), 0.7)


# --- gearbox, turbo, nitrous (Controls and Parts page 4). Own seed: drive_sounds() alone writes the same files. ------

def seamless(y, n):
    """Cross-fade the tail of a longer take into its head so a loop of n samples has no click."""
    fade = len(y) - n
    out = y[:n].copy()
    out[:fade] = out[:fade] * np.linspace(0, 1, fade) + y[n:] * np.linspace(1, 0, fade)
    return out


def clunk(name, thump, click_hz, dur):
    x = t(dur)
    body = np.sin(2 * np.pi * thump * x) * np.exp(-30 * x)
    knock = bandpass_noise(len(x), click_hz * 0.6, click_hz * 1.6) * np.exp(-90 * x)
    save(name, (body + knock * 0.35) * env(len(x), 0.001, 0.02), 0.75)


def train_sounds():
    """The freight train of the prairie: a two-note air horn and the bell of the level crossing."""
    x = t(2.2)
    horn = sum(np.sin(2 * np.pi * f * x) * 0.6 + (2 * ((f * x) % 1.0) - 1) * 0.25 for f in (233.0, 294.0, 370.0))
    gap = 1.0 - 0.9 * ((x > 0.9) & (x < 1.1))
    save("train_horn", horn * gap * env(len(x), 0.08, 0.25), 0.7)
    y = t(0.5)
    bell = sum(np.sin(2 * np.pi * f * y) * g for f, g in ((880.0, 1.0), (1760.0, 0.45), (2637.0, 0.25)))
    save("crossing_bell", bell * np.exp(-7 * y) * env(len(y), 0.002, 0.03), 0.6)


def drive_sounds():
    global RNG
    RNG = np.random.default_rng(20261226)
    clunk("shift_1", 90.0, 900.0, 0.22)    # none and Budget: a heavy clunk
    clunk("shift_2", 130.0, 1800.0, 0.16)  # Sport and Pro
    clunk("shift_3", 190.0, 3400.0, 0.10)  # Drift Wizard: a short snap
    n = SR
    x = t(1.25)
    whistle = np.sin(2 * np.pi * 1760.0 * x) * 0.6 + np.sin(2 * np.pi * 2640.0 * x) * 0.2
    air = bandpass_noise(len(x), 3000, 7000)
    save("turbo_loop", whistle[:n] + seamless(air / np.max(np.abs(air)) * 0.35, n), 0.4)
    y = t(0.38)
    save("blowoff", bandpass_noise(len(y), 1800, 7500) * np.exp(-9 * y) * env(len(y), 0.004, 0.05), 0.6)
    hiss = bandpass_noise(n + SR // 4, 2500, 9000) + 0.6 * lowpass_noise(n + SR // 4, 500, 500)
    save("nitro_loop", seamless(hiss, n), 0.55)
    tick = tone(1500, 0.04, 90) + 0.4 * tone(420, 0.04, 60)
    save("nitro_empty", np.concatenate([tick, np.zeros(int(SR * 0.05)), tick * 0.7]), 0.5)


def smack_sounds():
    """Smackables (ENV-17): what the roadside things sound like when a car hits them."""
    global RNG
    RNG = np.random.default_rng(20261227)
    x = t(0.28)
    swell = np.sin(np.pi * np.minimum(x / 0.28, 1.0))
    save("rustle", bandpass_noise(len(x), 2500, 8000) * swell * (1.0 + 0.6 * np.sin(2 * np.pi * 31 * x)), 0.45)
    y = t(0.18)
    save("knock", tone(190, 0.18, 22) + 0.6 * tone(320, 0.18, 30) + lowpass_noise(len(y), 3000, 600) * np.exp(-40 * y), 0.6)
    z = t(0.3)
    cracks = np.zeros(len(z))
    for at, amp in ((0.0, 1.0), (0.05, 0.6), (0.11, 0.45)):
        i = int(at * SR)
        cracks[i:] += amp * bandpass_noise(len(z) - i, 700, 5000) * np.exp(-45 * z[: len(z) - i])
    save("wood_crack", cracks + 0.5 * tone(140, 0.3, 14), 0.75)
    save("metal_clang", sum(tone(f, 0.55, d) * a for f, d, a in ((412, 7, 1.0), (1033, 9, 0.7), (1700, 12, 0.5), (2650, 18, 0.3))), 0.75)
    w = t(0.9)
    save("water", (bandpass_noise(len(w), 900, 6000) + 0.5 * lowpass_noise(len(w), 900, 900)) * env(len(w), 0.05, 0.3), 0.5)


def gutter_sound():
    """Gutter runs (ENV-18): the wheels dropping in and scraping along the channel."""
    global RNG
    RNG = np.random.default_rng(20261228)
    x = t(0.5)
    drop = tone(120, 0.5, 26)
    scrape = bandpass_noise(len(x), 1800, 7000) * env(len(x), 0.03, 0.25) * (1.0 + 0.5 * np.sin(2 * np.pi * 47 * x))
    save("gutter", 0.8 * drop + scrape, 0.6)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    engine_loop()
    skid_loop()
    boost()
    wall_hit()
    crowd_cheer()
    respawn()
    ui_click()
    ui_confirm()
    ui_back()
    coin()
    finish()
    roulette_tick()
    roulette_win()
    music_menu()
    music_garage()
    music_shop()
    music_quests()
    music_race()
    drive_sounds()
    smack_sounds()
    gutter_sound()
    train_sounds()
