"""MAP-07: puts the river back under the bridges of data/bridges.json.

gen_map_pack.py cut a causeway through the water mask and the height map along every road. This lowers the height to the
river bed and marks water again inside each bridge span only, joining the water found on both sides. Banks are sloped.
It only lowers and only adds water, so running it twice changes nothing. Do not rerun gen_map_pack.py afterwards.

Run:  python tools/carve_bridges.py
"""
import json
import os

import numpy as np
from PIL import Image

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
PACK = os.environ.get("MAP_PACK_OUT") or os.path.join(ROOT, "data", "maps", "driftline_map_pack")


def water_interval(water, cell, a, u, n, length, off):
    """First and last distance along the span with water, on the line `off` metres beside it (outside the carved area)."""
    hits = []
    for s in np.arange(0.0, length + 0.5, 1.0):
        x, z = a + u * s + n * off
        if water[int(z / cell), int(x / cell)]:
            hits.append(s)
    low, high = (min(hits), max(hits)) if hits else (0.0, length)
    return max(low, 2.0), min(high, length - 2.0)


def carve(cfg, bridge, defn, raw, water):
    cell = defn["grid"]["cell_px"] * defn["metres_per_pixel"]
    lo, hi = defn["height_range_m"]
    ex = defn["vertical_exaggeration"]
    a = np.array(bridge["from"], float)
    b = np.array(bridge["to"], float)
    length = float(np.linalg.norm(b - a))
    u = (b - a) / length
    n = np.array([-u[1], u[0]])
    half = bridge["carve_half_m"]
    left = water_interval(water, cell, a, u, n, length, -(half + 3.0))
    right = water_interval(water, cell, a, u, n, length, half + 3.0)
    rows, cols = raw.shape
    zz, xx = np.mgrid[0:rows, 0:cols]
    px = (xx + 0.5) * cell - a[0]
    pz = (zz + 0.5) * cell - a[1]
    s = px * u[0] + pz * u[1]
    o = px * n[0] + pz * n[1]
    region = (s >= 0.0) & (s <= length) & (np.abs(o) <= half)
    f = np.clip((o + half) / (2.0 * half), 0.0, 1.0)
    start = left[0] + (right[0] - left[0]) * f
    end = left[1] + (right[1] - left[1]) * f
    outside = np.maximum(np.maximum(start - s, s - end), 0.0)
    target = cfg["bed_raw_m"] + outside * cfg["bank_slope"]
    target16 = np.clip((target - lo) / (hi - lo) * 65535.0 + 0.5, 0, 65535).astype(np.int64)
    new = np.where(region, np.minimum(raw, target16), raw)
    height = (lo + new / 65535.0 * (hi - lo)) * ex
    wet = region & (height < defn["water_level_m"] * ex)
    return new, water | wet, int((new != raw).sum()), int((wet & ~water).sum())


def main():
    with open(os.path.join(ROOT, "data", "bridges.json")) as f:
        cfg = json.load(f)
    for map_id in sorted({b["map"] for b in cfg["bridges"]}):
        with open(os.path.join(PACK, map_id + ".json")) as f:
            defn = json.load(f)
        height_path = os.path.join(PACK, defn["files"]["heightmap"])
        water_path = os.path.join(PACK, defn["files"]["water"])
        rgb = np.array(Image.open(height_path).convert("RGB")).astype(np.int64)
        raw = rgb[..., 0] * 256 + rgb[..., 1]   # R = high byte, G = low byte
        water = np.array(Image.open(water_path).convert("L")) > 127
        total = 0
        for bridge in cfg["bridges"]:
            if bridge["map"] != map_id:
                continue
            raw, water, lowered, flooded = carve(cfg, bridge, defn, raw, water)
            total += lowered + flooded
            print("%s %s: %d cells lowered, %d new water cells" % (map_id, bridge["id"], lowered, flooded))
        if total == 0:
            print(map_id + ": already carved, files untouched")
            continue
        out = np.zeros(rgb.shape, np.uint8)
        out[..., 0] = raw >> 8
        out[..., 1] = raw & 255
        out[..., 2] = rgb[..., 2]
        Image.fromarray(out, "RGB").save(height_path)
        Image.fromarray((water * 255).astype(np.uint8), "L").save(water_path)


if __name__ == "__main__":
    main()
