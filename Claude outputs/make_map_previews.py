"""DRIFTLINE map previews: redraws <map>_minimap.png of the six first maps in the style of the three newer ones.
Only reads the map data; the one thing it writes is the preview picture.

    python make_map_previews.py [--pack DIR] [--out DIR] [map ids]        needs numpy, scipy, Pillow
"""
import argparse, json, math, os
import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import gaussian_filter, zoom

ROAD, ROAD_EDGE, WATER, LOT = (240, 242, 244), (88, 92, 98), (111, 177, 214), (255, 176, 72)
ROAD_W = 0.0135          # road line as a share of the picture width, as on the newer maps
K = 3                    # drawn this many times larger, then scaled down
# ramp: ground colour by height (0 = lowest land, 1 = highest). relief: strength of the hill shading.
STYLE = {
    "city":           dict(ramp=[(0, "#CDC8C2"), (.5, "#D9D3CA"), (1, "#BDB8B4")], relief=.10, house=(158, 146, 140), areas=.45),
    "suburban":       dict(ramp=[(0, "#A5CFA6"), (.45, "#BEDDAE"), (1, "#E2E8BE")], relief=.15, house=(203, 128, 104), areas=.40),
    "mountain_pass":  dict(ramp=[(0, "#7FAE8E"), (.35, "#9DB8A0"), (.62, "#AEB6B6"), (.85, "#DCE3EA"), (1, "#F6F9FC")], relief=.17, house=(150, 140, 130), areas=0),
    "coastal":        dict(ramp=[(0, "#F2DFAE"), (.10, "#EBD9A0"), (.28, "#B9D08C"), (.7, "#93BE84"), (1, "#C9CE9C")], relief=.16, house=(214, 124, 96), areas=.45),
    "dirt_rally":     dict(ramp=[(0, "#D19A74"), (.45, "#E0B28A"), (1, "#EDD0A6")], relief=.15, house=(140, 100, 80), areas=.50),
    "closed_circuit": dict(ramp=[(0, "#84B796"), (.5, "#98C6A0"), (1, "#C0DCAE")], relief=.13, house=(150, 160, 170), areas=.45),
}
GROUND = {   # colour of the areas already in the map data (ground_px); a kind that is not listed is not drawn
    "city": {"park": "#A9CF9B", "plaza": "#E9E1D2", "field_a": "#C9CDB0", "field_b": "#BFC7AA"},
    "suburban": {"field_a": "#DCE3A6", "field_b": "#CBDDA0"},
    "coastal": {"park": "#93C68A", "sand": "#F6E6B8", "field_a": "#D5DB9A", "field_b": "#C3D28E"},
    "dirt_rally": {"field_a": "#E6C27C", "field_b": "#CFA05E", "dirt_path": "#B97B4E"},
    "closed_circuit": {"field_a": "#B4D6A2", "field_b": "#A6CE9A", "plaza": "#D5DAD8", "paddock": "#C6CDD0"},
}


def rgb(h):
    return np.array([int(h[i:i + 2], 16) for i in (1, 3, 5)], float)


def heights(d, pack):
    a = np.asarray(Image.open(os.path.join(pack, d["files"]["heightmap"])).convert("RGB")).astype(float)
    lo, hi = d["height_range_m"]
    return lo + (a[..., 0] * 256 + a[..., 1]) / 65535 * (hi - lo)


def preview(mid, pack):
    d, st = json.load(open(os.path.join(pack, mid + ".json"), encoding="utf-8")), STYLE[mid]
    sc = float(d["minimap_scale"])
    W, H = (int(v * sc) for v in d["image_px"])           # same size as the old picture, so every overlay still fits
    BW, BH, f = W * K, H * K, sc * K                      # f: map image px -> large picture px
    cell = d["grid"]["cell_px"] * d["metres_per_pixel"]
    h = heights(d, pack)
    wet = np.asarray(Image.open(os.path.join(pack, d["files"]["water"])).convert("L")) > 127
    wet = np.pad(wet[2:-2, 2:-2], 2, mode="edge")         # the mask stops one cell before the border
    up = lambda a, o=1: zoom(a, (BH / a.shape[0], BW / a.shape[1]), order=o, grid_mode=True, mode="nearest")
    # ground colour by height, water left out of the range
    land = h[~wet]
    lo, hi = np.percentile(land, 1), np.percentile(land, 99.5)
    t = np.clip((gaussian_filter(h, 1.5) - lo) / max(hi - lo, 1), 0, 1)
    ks = [k for k, _ in st["ramp"]]
    cs = np.array([rgb(c) for _, c in st["ramp"]])
    base = np.stack([np.interp(t, ks, cs[:, i]) for i in range(3)], -1)
    base = np.stack([up(base[..., i]) for i in range(3)], -1)
    # areas of the map data, soft at the edge
    if st["areas"]:
        for g in d.get("ground_px", []):
            c = GROUND.get(mid, {}).get(g["type"])
            if c:
                m = Image.new("L", (BW // 3, BH // 3))
                ImageDraw.Draw(m).polygon([(x * f / 3, y * f / 3) for x, y in g["px"]], fill=255)
                m = gaussian_filter(np.asarray(m, float) / 255, 1.2)
                m = np.asarray(Image.fromarray((m * 255).astype(np.uint8)).resize((BW, BH), Image.BILINEAR), float)[..., None] / 255 * st["areas"]
                base = base * (1 - m) + rgb(c) * m
    # hill shading, light from the top left; its strength is evened out so flat maps read too
    dry = h.copy()
    dry[wet] = np.maximum(dry[wet], d.get("water_level_m", lo))
    z = gaussian_filter(dry, 1.0) * .55 + gaussian_filter(dry, 5) * .9
    gy, gx = np.gradient(z, cell)
    s = gx * .7071 + gy * .7071
    ok = gaussian_filter(wet.astype(float), 2) < .02
    s = np.tanh(s / max(np.std(s[ok]), 1e-4) * .62)
    base *= (1 + st["relief"] * up(s))[..., None]
    # water with a pale shore line
    if wet.any():
        w = gaussian_filter(up(wet.astype(float)), K * .9)
        shore = np.clip(1 - np.abs(w - .40) / .32, 0, 1)[..., None] * .55
        base = base * (1 - shore) + np.array([236, 243, 246]) * shore
        a = np.clip((w - .42) / .14, 0, 1)[..., None]
        base = base * (1 - a) + np.array(WATER, float) * a
    im = Image.fromarray(np.clip(base, 0, 255).astype(np.uint8))
    dr = ImageDraw.Draw(im)
    # buildings, turned along their street
    yaw = d.get("building_yaw") or []
    for i, b in enumerate(d.get("buildings_px", [])):
        x, y, w, q = b[:4]
        a = math.radians(yaw[i]) if i < len(yaw) and yaw[i] is not None else (0 if w >= q else math.pi / 2)
        L, D = max(w, q) / 2, min(w, q) / 2
        cx, cy, ux, uy = x + w / 2, y + q / 2, math.cos(a), math.sin(a)
        dr.polygon([((cx + ux * L * p - uy * D * r) * f, (cy + uy * L * p + ux * D * r) * f) for p, r in ((-1, -1), (1, -1), (1, 1), (-1, 1))], fill=st["house"])
    # roads: one slim line with a soft dark edge
    lines = [r for r in d["roads_px"]] + [e["px"] for e in d.get("exit_roads", [])]
    for extra, col, alpha in ((K * 1.6, ROAD_EDGE, 95), (0, ROAD, 255)):
        m = Image.new("L", (BW, BH))
        q, wd = ImageDraw.Draw(m), ROAD_W * BW + extra
        for r in lines:
            p = [(x * f, y * f) for x, y in r]
            q.line(p, fill=alpha, width=round(wd), joint="curve")
            for x, y in p:
                q.ellipse([x - wd / 2, y - wd / 2, x + wd / 2, y + wd / 2], fill=alpha)
        im.paste(col, (0, 0), m)
    dr = ImageDraw.Draw(im)
    for l in d.get("parking_lots", []):                   # parking: a small orange block beside the road
        p = np.array(l["px"], float)
        p = (p - p.mean(0)) * .72 + p.mean(0)
        dr.polygon([tuple(v) for v in (p * f)], fill=LOT)
    return im.resize((W, H), Image.LANCZOS)


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    here = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    ap.add_argument("--pack", default=os.path.join(here, "data/maps/driftline_map_pack"))
    ap.add_argument("--out")
    ap.add_argument("maps", nargs="*")
    a = ap.parse_args()
    for mid in a.maps or STYLE:
        im = preview(mid, a.pack)
        im.save(os.path.join(a.out or a.pack, mid + "_minimap.png"))
        print(mid, im.size)
