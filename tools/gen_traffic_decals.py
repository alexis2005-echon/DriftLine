"""Generate per-kind damage decal atlases (512x512 RGBA) in assets/textures/traffic/
and decal slot metadata in data/traffic_decals.json for all 16 traf_ traffic vehicles.

Atlas layout (4x2 grid of 128x256 or 4x4 grid of 128x128 tiles in 512x512):
  Row 0: scratches | scuffs | dent_paint_crack | crushed_bumper
  Row 1: broken_headlamp | broken_taillamp | cracked_windscreen | rust (truckA/truckB) or deep_scrape
All procedural, plain, unbranded, zero text/logos.
"""

import json
import math
import os
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

REPO_ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
META_PATH = os.path.join(REPO_ROOT, "tools", "blender", "vehicles", "_traffic_build_meta.json")
TEX_DIR = os.path.join(REPO_ROOT, "assets", "textures", "traffic")
JSON_OUT = os.path.join(REPO_ROOT, "data", "traffic_decals.json")

ATLAS_SIZE = 512
TILE = 128


def make_atlas(kind: str, seed: int, include_rust: bool) -> Image.Image:
    rng = np.random.default_rng(seed)
    img = Image.new("RGBA", (ATLAS_SIZE, ATLAS_SIZE), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)

    # Tile (0, 0): Scratches (long sharp metallic/primer streaks)
    x0, y0 = 0, 0
    for _ in range(28):
        sx = x0 + int(rng.uniform(10, 42))
        sy = y0 + int(rng.uniform(14, TILE - 14))
        length = rng.uniform(45, 95)
        ang = rng.normal(0.0, 0.16)
        ex = int(np.clip(sx + math.cos(ang) * length, x0 + 4, x0 + TILE - 4))
        ey = int(np.clip(sy + math.sin(ang) * length, y0 + 4, y0 + TILE - 4))
        w = int(rng.choice([1, 1, 2]))
        c = int(rng.uniform(175, 225))
        draw.line((sx, sy, ex, ey), fill=(c, c, c + 6, int(rng.uniform(150, 235))), width=w)
        draw.line((sx, sy + 1, ex, ey + 1), fill=(35, 38, 44, 110), width=1)

    # Tile (1, 0): Scuffs (soft dark rubber/paint transfer smears)
    x0, y0 = TILE, 0
    scuff = Image.new("RGBA", (TILE, TILE), (0, 0, 0, 0))
    sd = ImageDraw.Draw(scuff)
    for _ in range(36):
        cx = int(rng.uniform(18, TILE - 18))
        cy = int(rng.uniform(24, TILE - 24))
        rx = int(rng.uniform(10, 28))
        ry = int(rng.uniform(4, 12))
        tone = int(rng.uniform(22, 55))
        sd.ellipse((cx - rx, cy - ry, cx + rx, cy + ry), fill=(tone, tone, tone + 4, int(rng.uniform(40, 105))))
    scuff = scuff.filter(ImageFilter.GaussianBlur(radius=3))
    img.alpha_composite(scuff, (x0, y0))

    # Tile (2, 0): Dent with paint cracks (radial dark crease + bright chipped primer edges)
    x0, y0 = TILE * 2, 0
    dent = Image.new("RGBA", (TILE, TILE), (0, 0, 0, 0))
    dd = ImageDraw.Draw(dent)
    cx, cy = TILE // 2, TILE // 2
    for r, a in ((46, 75), (34, 115), (22, 155), (12, 195)):
        dd.ellipse((cx - r, cy - r * 0.78, cx + r, cy + r * 0.78), fill=(26, 28, 34, a))
    dent = dent.filter(ImageFilter.GaussianBlur(radius=2.5))
    dd = ImageDraw.Draw(dent)
    for _ in range(14):
        ang = rng.uniform(0, math.tau)
        r1 = rng.uniform(6, 18)
        r2 = rng.uniform(26, 52)
        p1 = (cx + math.cos(ang) * r1, cy + math.sin(ang) * r1 * 0.8)
        p2 = (cx + math.cos(ang + rng.normal(0, 0.18)) * r2, cy + math.sin(ang + rng.normal(0, 0.18)) * r2 * 0.8)
        dd.line((p1, p2), fill=(210, 214, 220, 210), width=1)
        dd.line(((p1[0] + 1, p1[1] + 1), (p2[0] + 1, p2[1] + 1)), fill=(22, 24, 28, 220), width=1)
    img.alpha_composite(dent, (x0, y0))

    # Tile (3, 0): Crushed bumper (heavy dark crumpled bars & deep scrapes)
    x0, y0 = TILE * 3, 0
    bump = Image.new("RGBA", (TILE, TILE), (0, 0, 0, 0))
    bd = ImageDraw.Draw(bump)
    bd.rounded_rectangle((10, 26, TILE - 10, TILE - 26), radius=10, fill=(28, 30, 34, 200))
    for _ in range(18):
        px = int(rng.uniform(14, TILE - 34))
        py = int(rng.uniform(30, TILE - 34))
        bd.line((px, py, px + int(rng.uniform(16, 40)), py + int(rng.uniform(-10, 10))),
                fill=(185, 190, 198, 210), width=2)
        bd.line((px, py + 2, px + int(rng.uniform(14, 34)), py + int(rng.uniform(-8, 12))),
                fill=(15, 16, 20, 230), width=2)
    img.alpha_composite(bump, (x0, y0))

    # Tile (0, 1): Broken headlamp (shattered reflector + dark cavity + white glass shards)
    x0, y0 = 0, TILE
    hl = Image.new("RGBA", (TILE, TILE), (0, 0, 0, 0))
    hd = ImageDraw.Draw(hl)
    hd.rounded_rectangle((14, 24, TILE - 14, TILE - 24), radius=12, fill=(18, 20, 24, 230))
    cx, cy = TILE // 2, TILE // 2
    for _ in range(16):
        ang = rng.uniform(0, math.tau)
        l = rng.uniform(20, 48)
        hd.line((cx, cy, cx + math.cos(ang) * l, cy + math.sin(ang) * l * 0.72), fill=(235, 240, 246, 220), width=1)
    hd.ellipse((cx - 14, cy - 12, cx + 14, cy + 12), fill=(10, 12, 16, 245))
    img.alpha_composite(hl, (x0, y0))

    # Tile (1, 1): Broken taillamp (shattered red lens + dark housing)
    x0, y0 = TILE, TILE
    tl = Image.new("RGBA", (TILE, TILE), (0, 0, 0, 0))
    td = ImageDraw.Draw(tl)
    td.rounded_rectangle((14, 24, TILE - 14, TILE - 24), radius=12, fill=(125, 18, 16, 220))
    cx, cy = TILE // 2, TILE // 2
    td.ellipse((cx - 22, cy - 16, cx + 22, cy + 16), fill=(22, 14, 16, 240))
    for _ in range(14):
        ang = rng.uniform(0, math.tau)
        l = rng.uniform(18, 46)
        td.line((cx, cy, cx + math.cos(ang) * l, cy + math.sin(ang) * l * 0.75), fill=(250, 120, 110, 215), width=1)
    img.alpha_composite(tl, (x0, y0))

    # Tile (2, 1): Cracked windscreen (spiderweb impact fractures)
    x0, y0 = TILE * 2, TILE
    ws = Image.new("RGBA", (TILE, TILE), (0, 0, 0, 0))
    wd = ImageDraw.Draw(ws)
    cx, cy = int(TILE * 0.48), int(TILE * 0.52)
    rings = [10, 20, 32, 46]
    rays = 14
    ray_angles = sorted(rng.uniform(0, math.tau, rays))
    for ang in ray_angles:
        l = rng.uniform(36, 56)
        wd.line((cx, cy, cx + math.cos(ang) * l, cy + math.sin(ang) * l), fill=(235, 244, 252, 225), width=1)
    for r in rings:
        for i in range(rays):
            a0, a1 = ray_angles[i], ray_angles[(i + 1) % rays]
            r0 = r * rng.uniform(0.88, 1.12)
            r1 = r * rng.uniform(0.88, 1.12)
            wd.line((cx + math.cos(a0) * r0, cy + math.sin(a0) * r0,
                     cx + math.cos(a1) * r1, cy + math.sin(a1) * r1), fill=(220, 234, 245, 195), width=1)
    img.alpha_composite(ws, (x0, y0))

    # Tile (3, 1): Rust patches (for traf_truckA and traf_truckB) or heavy panel scrape
    x0, y0 = TILE * 3, TILE
    patch = Image.new("RGBA", (TILE, TILE), (0, 0, 0, 0))
    pd = ImageDraw.Draw(patch)
    if include_rust:
        rust_cols = [(126, 58, 28), (154, 74, 32), (96, 42, 22), (172, 92, 38)]
        for _ in range(55):
            px = int(rng.uniform(12, TILE - 12))
            py = int(rng.uniform(12, TILE - 12))
            rx = int(rng.uniform(5, 18))
            ry = int(rng.uniform(4, 15))
            c = rust_cols[int(rng.integers(0, len(rust_cols)))]
            pd.ellipse((px - rx, py - ry, px + rx, py + ry), fill=(c[0], c[1], c[2], int(rng.uniform(95, 200))))
        patch = patch.filter(ImageFilter.GaussianBlur(radius=1.5))
    else:
        for _ in range(22):
            px = int(rng.uniform(12, TILE - 40))
            py = int(rng.uniform(18, TILE - 18))
            pd.line((px, py, px + int(rng.uniform(22, 50)), py + int(rng.uniform(-6, 6))),
                    fill=(72, 76, 84, 175), width=2)
    img.alpha_composite(patch, (x0, y0))

    # Rows 2-3: subtle variation duplicates of scratches/scuffs/dents so tiling & UV picks stay rich
    img.alpha_composite(scuff.transpose(Image.FLIP_LEFT_RIGHT), (0, TILE * 2))
    img.alpha_composite(dent.transpose(Image.FLIP_TOP_BOTTOM), (TILE, TILE * 2))
    img.alpha_composite(bump.transpose(Image.FLIP_LEFT_RIGHT), (TILE * 2, TILE * 2))
    img.alpha_composite(patch.transpose(Image.FLIP_LEFT_RIGHT), (TILE * 3, TILE * 2))
    img.alpha_composite(ws.transpose(Image.FLIP_LEFT_RIGHT), (0, TILE * 3))
    img.alpha_composite(hl.transpose(Image.FLIP_LEFT_RIGHT), (TILE, TILE * 3))
    img.alpha_composite(tl.transpose(Image.FLIP_LEFT_RIGHT), (TILE * 2, TILE * 3))
    img.alpha_composite(dent, (TILE * 3, TILE * 3))
    return img


def slots_for(kind: str, meta: dict) -> list:
    """Export decal slot data in Godot coordinates (-Z forward, +Y up, -X left, +X right)."""
    L = float(meta["length"])
    W = float(meta["width"])
    H = float(meta["height"])
    hw = W * 0.5
    # Blender +Y -> Godot -Z, Blender -Y -> Godot +Z
    z_front = -float(meta["y_max"])
    z_rear = -float(meta["y_min"])
    z_mid = 0.5 * (z_front + z_rear)

    def r3(v):
        return [round(float(v[0]), 3), round(float(v[1]), 3), round(float(v[2]), 3)]

    slots = [
        {"name": "front_bumper", "position": r3((0.0, H * 0.28, z_front - 0.01)), "normal": [0.0, 0.0, -1.0], "size": r3((W * 0.72, H * 0.22, 0.12))},
        {"name": "rear_bumper",  "position": r3((0.0, H * 0.30, z_rear + 0.01)),  "normal": [0.0, 0.0, 1.0],  "size": r3((W * 0.72, H * 0.22, 0.12))},
        {"name": "left_panel",   "position": r3((-hw - 0.01, H * 0.45, z_mid)),   "normal": [-1.0, 0.0, 0.0], "size": r3((L * 0.42, H * 0.36, 0.12))},
        {"name": "right_panel",  "position": r3((hw + 0.01, H * 0.45, z_mid)),    "normal": [1.0, 0.0, 0.0],  "size": r3((L * 0.42, H * 0.36, 0.12))},
        {"name": "hood_front",   "position": r3((0.0, H * 0.62, z_front + L * 0.14)), "normal": [0.0, 0.96, -0.28], "size": r3((W * 0.64, L * 0.22, 0.12))},
        {"name": "roof",         "position": r3((0.0, H + 0.01, z_mid)),          "normal": [0.0, 1.0, 0.0],  "size": r3((W * 0.66, L * 0.30, 0.12))},
        {"name": "headlamp_l",   "position": r3((-hw * 0.68, H * 0.44, z_front - 0.01)), "normal": [0.0, 0.0, -1.0], "size": r3((0.34, 0.18, 0.10))},
        {"name": "headlamp_r",   "position": r3((hw * 0.68, H * 0.44, z_front - 0.01)),  "normal": [0.0, 0.0, -1.0], "size": r3((0.34, 0.18, 0.10))},
        {"name": "taillamp_l",   "position": r3((-hw * 0.68, H * 0.48, z_rear + 0.01)),  "normal": [0.0, 0.0, 1.0],  "size": r3((0.34, 0.20, 0.10))},
        {"name": "taillamp_r",   "position": r3((hw * 0.68, H * 0.48, z_rear + 0.01)),   "normal": [0.0, 0.0, 1.0],  "size": r3((0.34, 0.20, 0.10))},
    ]
    if kind != "traf_forklift":
        slots.append({
            "name": "windscreen",
            "position": r3((0.0, H * 0.78, z_front + L * 0.26)),
            "normal": [0.0, 0.52, -0.85],
            "size": r3((W * 0.72, H * 0.32, 0.10)),
        })
    if kind in ("traf_truckA", "traf_truckB"):
        slots.append({
            "name": "rust_left",
            "position": r3((-hw - 0.01, H * 0.38, z_mid + L * 0.12)),
            "normal": [-1.0, 0.0, 0.0],
            "size": r3((L * 0.28, H * 0.26, 0.10)),
        })
        slots.append({
            "name": "rust_right",
            "position": r3((hw + 0.01, H * 0.38, z_mid + L * 0.12)),
            "normal": [1.0, 0.0, 0.0],
            "size": r3((L * 0.28, H * 0.26, 0.10)),
        })
    return slots


def main():
    os.makedirs(TEX_DIR, exist_ok=True)
    with open(META_PATH, "r", encoding="utf-8") as f:
        meta_all = json.load(f)

    out_json = {
        "_comment": "Per-kind damage decal atlases and surface slots for traf_ traffic vehicles. Coordinates in metres, -Z forward, +Y up.",
        "atlas_size": ATLAS_SIZE,
        "tile_size": TILE,
        "kinds": {},
    }
    for idx, (kind, meta) in enumerate(meta_all.items()):
        include_rust = kind in ("traf_truckA", "traf_truckB")
        atlas = make_atlas(kind, seed=101 + idx * 17, include_rust=include_rust)
        tex_name = f"{kind}_decals.png"
        atlas.save(os.path.join(TEX_DIR, tex_name))
        out_json["kinds"][kind] = {
            "atlas": f"res://assets/textures/traffic/{tex_name}",
            "has_rust": include_rust,
            "slots": slots_for(kind, meta),
        }

    with open(JSON_OUT, "w", encoding="utf-8") as f:
        json.dump(out_json, f, indent=2)
    print(f"GENERATED {len(meta_all)} DECAL ATLASES -> {TEX_DIR}")
    print(f"WROTE SLOT DATA -> {JSON_OUT}")


if __name__ == "__main__":
    main()
