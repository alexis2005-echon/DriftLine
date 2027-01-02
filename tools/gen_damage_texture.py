"""Bakes assets/textures/car_damage.png, the marks of car_dents.gdshaderinc. Tileable, 256 px:
R scratches along u, G paint chips (a threshold field), B creased metal (a height), A cracked glass.
  python3 tools/gen_damage_texture.py"""
import os
import numpy as np
from PIL import Image

N = 256
rng = np.random.default_rng(7)


def noise(scale, falloff=1.6):
    """Smooth noise that tiles: white noise, filtered in frequency space."""
    f = np.hypot(*np.meshgrid(np.fft.fftfreq(N) * N, np.fft.fftfreq(N) * N))
    keep = np.exp(-((f / scale) ** falloff)) * (f > 0)
    out = np.fft.ifft2(np.fft.fft2(rng.standard_normal((N, N))) * keep).real
    return out / np.abs(out).max()


yy, xx = np.mgrid[0:N, 0:N].astype(float)
scratch = np.zeros((N, N))
for k in range(95):
    y0, slope, x0 = rng.uniform(0, N), rng.normal(0, 0.10), rng.uniform(0, N)
    length, width, power = rng.uniform(30, 190), rng.choice([0.5, 0.7, 1.3], p=[0.5, 0.35, 0.15]), rng.uniform(0.45, 1.0)
    along = (xx - x0) % N
    off = np.abs((yy - y0 - slope * along + N / 2) % N - N / 2)
    ends = np.clip(along / 8, 0, 1) * np.clip((length - along) / 25, 0, 1)
    scratch = np.maximum(scratch, power * np.exp(-((off / width) ** 2)) * ends)
scratch *= 0.65 + 0.35 * np.clip(noise(40) * 2 + 0.5, 0, 1)

chips = noise(11) * 0.65 + noise(34) * 0.35
chips = (chips - chips.min()) / (chips.max() - chips.min())
crease = 1.0 - np.abs(noise(5.5)) ** 0.6 * 0.75 - np.abs(noise(13)) ** 0.7 * 0.25
crease = (crease - crease.min()) / (crease.max() - crease.min())

pts = rng.uniform(0, N, (46, 2))
near = np.full((N, N, 2), 1e9)
for px, py in pts:
    d = np.hypot((xx - px + N / 2) % N - N / 2, (yy - py + N / 2) % N - N / 2)
    near = np.sort(np.concatenate([near, d[..., None]], axis=2), axis=2)[..., :2]
crack = np.exp(-(((near[..., 1] - near[..., 0]) / 1.5) ** 2))

img = np.stack([scratch, chips, crease, crack], axis=2)
out = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "textures", "car_damage.png")
Image.fromarray((np.clip(img, 0, 1) * 255).astype(np.uint8), "RGBA").save(out)
